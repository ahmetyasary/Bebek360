import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'outbox.dart';
import 'row.dart';

/// Bir tablonun canlı görünümü: sunucu verisi + bekleyen yerel yazmalar.
///
/// - Açılışta son bilinen sonuç cihazdan gelir (çevrimdışı açılış).
/// - Sunucudan çekilir; tabloda değişiklik olunca (Realtime) yeniden çekilir.
///   Eşin girdiği kayıt böylece anında görünür.
/// - Kuyruktaki yazmalar sonucun üstüne uygulanır; kayıt ağ olmadan da görünür.
///
/// Realtime filtresi silmeleri iletmediği için tablo süzgeçsiz dinlenir ve
/// her olayda sorgu yeniden çalıştırılır (aile uygulamasında olay sayısı azdır).
class LiveQuery {
  LiveQuery({
    required this.client,
    required this.outbox,
    required this.prefs,
    required this.table,
    required this.eq,
    this.orderBy,
    this.descending = false,
    this.limit,
    this.since,
  });

  final SupabaseClient client;
  final Outbox outbox;
  final SharedPreferences prefs;
  final String table;

  /// Eşitlik süzgeçleri (ör. {baby_id: x}); bekleyen yazmalara da uygulanır.
  final Map<String, Object> eq;
  final String? orderBy;
  final bool descending;
  final int? limit;

  /// (sütun, an): yalnızca bu andan sonraki satırlar.
  final (String, DateTime)? since;

  static int _channelSeq = 0;

  String get _cacheKey =>
      'lq.$table.${jsonEncode(eq)}.$orderBy.$descending.$limit.${since?.$1}';

  Stream<List<Row>> watch() {
    late StreamController<List<Row>> controller;
    List<Row>? server;
    RealtimeChannel? channel;
    StreamSubscription<PendingOp>? syncedSub;
    Timer? debounce;
    Timer? retry;
    var closed = false;

    void emit() {
      if (closed || server == null) return;
      controller.add(_merge(server!));
    }

    Future<void> fetch() async {
      if (closed) return;
      try {
        var q = client.from(table).select();
        for (final e in eq.entries) {
          q = q.eq(e.key, e.value);
        }
        if (since != null) q = q.gte(since!.$1, iso(since!.$2));
        PostgrestTransformBuilder<List<Row>> t = q;
        if (orderBy != null) t = t.order(orderBy!, ascending: !descending);
        if (limit != null) t = t.limit(limit!);
        final rows = await t.timeout(const Duration(seconds: 15));
        if (closed) return;
        server = rows;
        emit();
        unawaited(prefs.setString(_cacheKey, jsonEncode(rows)));
      } catch (e) {
        if (closed) return;
        debugPrint('Sorgu başarısız ($table): $e');
        if (server == null) {
          // Hiç veri yoksa boş liste: ekran "yükleniyor"da takılmasın.
          server = const [];
          emit();
        }
        retry?.cancel();
        retry = Timer(const Duration(seconds: 15), fetch);
      }
    }

    void refetchSoon() {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 300), fetch);
    }

    void onOutbox() => emit();

    controller = StreamController<List<Row>>(
      onListen: () {
        final cached = prefs.getString(_cacheKey);
        if (cached != null) {
          try {
            server = [
              for (final r in jsonDecode(cached) as List)
                (r as Map).cast<String, dynamic>()
            ];
            emit();
          } catch (_) {}
        }
        outbox.addListener(onOutbox);
        syncedSub = outbox.synced.where((op) => op.table == table).listen((op) {
          // Sunucu kabul etti: tazeleme gelene kadar kendi kopyamıza işle.
          final rows = server;
          if (rows != null) server = _apply(rows, op);
          refetchSoon();
        });
        channel = client
            .channel('lq-$table-${_channelSeq++}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: table,
              callback: (_) => refetchSoon(),
            )
            .subscribe((status, [err]) {
          // Bağlantı yeniden kurulunca arada kaçan değişiklikler için.
          if (status == RealtimeSubscribeStatus.subscribed) refetchSoon();
        });
        fetch();
      },
      onCancel: () async {
        closed = true;
        debounce?.cancel();
        retry?.cancel();
        outbox.removeListener(onOutbox);
        await syncedSub?.cancel();
        final ch = channel;
        if (ch != null) await client.removeChannel(ch);
      },
    );
    return controller.stream;
  }

  bool _inScope(Row row) {
    for (final e in eq.entries) {
      if (row[e.key] != e.value) return false;
    }
    final s = since;
    if (s != null) {
      final t = ts(row[s.$1]);
      if (t == null || t.isBefore(s.$2)) return false;
    }
    return true;
  }

  /// Bir yazmayı satır listesine uygular (yeni liste döner).
  List<Row> _apply(List<Row> source, PendingOp op) {
    final rows = [for (final r in source) Map<String, dynamic>.of(r)];
    final i = rows.indexWhere(op.matchesRow);
    switch (op.kind) {
      case OpKind.upsert:
        final row = {...op.values, ...op.match};
        if (i >= 0) {
          rows[i] = {...rows[i], ...row};
        } else if (_inScope(row)) {
          rows.add(row);
        }
      case OpKind.update:
        if (i >= 0) rows[i] = {...rows[i], ...op.values};
      case OpKind.delete:
        if (i >= 0) rows.removeAt(i);
    }
    return rows;
  }

  /// Sunucu satırlarına bekleyen yazmaları uygular, sıralar ve sınırlar.
  List<Row> _merge(List<Row> serverRows) {
    var rows = serverRows;
    for (final op in outbox.pending) {
      if (op.table == table) rows = _apply(rows, op);
    }
    rows = [for (final r in rows) Map<String, dynamic>.of(r)];
    final col = orderBy;
    if (col != null) {
      int cmp(Object? a, Object? b) {
        if (a == null && b == null) return 0;
        if (a == null) return -1;
        if (b == null) return 1;
        final ta = ts(a), tb = ts(b);
        if (ta != null && tb != null) return ta.compareTo(tb);
        if (a is num && b is num) return a.compareTo(b);
        return a.toString().compareTo(b.toString());
      }

      rows.sort((x, y) => descending ? cmp(y[col], x[col]) : cmp(x[col], y[col]));
    }
    final l = limit;
    return l != null && rows.length > l ? rows.sublist(0, l) : rows;
  }
}
