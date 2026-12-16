import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'row.dart';

enum OpKind { upsert, update, delete }

/// Sunucuya henüz gitmemiş bir yazma.
class PendingOp {
  final String id;
  final String table;
  final OpKind kind;

  /// Birincil anahtar sütunları (ör. {id: ...} ya da {baby_id, dose_id}).
  final Row match;

  /// upsert: satırın tamamı; update: değişen alanlar; delete: boş.
  final Row values;
  final DateTime at;

  PendingOp({
    required this.id,
    required this.table,
    required this.kind,
    required this.match,
    this.values = const {},
    DateTime? at,
  }) : at = at ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        't': table,
        'k': kind.name,
        'm': match,
        'v': values,
        'at': at.toIso8601String(),
      };

  factory PendingOp.fromJson(Map<String, dynamic> j) => PendingOp(
        id: j['id'] as String,
        table: j['t'] as String,
        kind: enumByName(OpKind.values, j['k'], OpKind.update),
        match: (j['m'] as Map).cast<String, dynamic>(),
        values: (j['v'] as Map).cast<String, dynamic>(),
        at: DateTime.tryParse(j['at'] as String? ?? ''),
      );

  bool matchesRow(Row row) => match.entries.every((e) => row[e.key] == e.value);
}

/// Çevrimdışı kuyruk: yazmalar önce cihaza kaydedilir, bağlantı varken sırayla
/// sunucuya gönderilir. Ekranlar bekleyen yazmaları [LiveQuery] üzerinden hemen
/// görür (Firestore'un yerel önbelleğinin yerine).
///
/// - Ağ hatası: kuyruk durur, sonra yeniden denenir (bağlantı değişince ya da 20 sn'de bir).
/// - Sunucu reddi (yetki, kısıt): yazma atılır, [lastError]'a yazılır; kuyruk tıkanmaz.
class Outbox extends ChangeNotifier {
  Outbox(this._prefs, this._client) {
    _connSub = Connectivity().onConnectivityChanged.listen((r) {
      if (!r.contains(ConnectivityResult.none)) flush();
    });
  }

  final SharedPreferences _prefs;
  final SupabaseClient _client;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _retry;
  bool _flushing = false;
  int _seq = 0;

  String? _uid;
  List<PendingOp> _ops = [];

  // sync: dinleyiciler yazmayı kuyruktan düşmeden önce kendi sunucu
  // kopyalarına işler; aradaki anda kayıt ekrandan kaybolmaz.
  final _synced = StreamController<PendingOp>.broadcast(sync: true);

  /// Sunucuya ulaşan yazma (sorgular kendi kopyasına işler ve tazelenir).
  Stream<PendingOp> get synced => _synced.stream;

  List<PendingOp> get pending => List.unmodifiable(_ops);
  bool get isEmpty => _ops.isEmpty;

  Object? lastError;

  String get _key => 'outbox.v1.$_uid';

  /// Oturum açan kullanıcının kuyruğu yüklenir; çıkışta yalnızca bellekten
  /// atılır (aynı kullanıcı dönünce gönderilir).
  void bindUser(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _ops = [];
    if (uid != null) {
      final raw = _prefs.getString(_key);
      if (raw != null) {
        try {
          _ops = [
            for (final j in jsonDecode(raw) as List)
              PendingOp.fromJson((j as Map).cast<String, dynamic>())
          ];
        } catch (e) {
          debugPrint('Kuyruk okunamadı: $e');
        }
      }
    }
    notifyListeners();
    flush();
  }

  String newOpId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  Future<void> add(PendingOp op) async {
    if (_uid == null) throw StateError('Oturum yok');
    _ops.add(op);
    await _persist();
    notifyListeners();
    unawaited(flush());
  }

  Future<void> _persist() async {
    if (_uid == null) return;
    if (_ops.isEmpty) {
      await _prefs.remove(_key);
    } else {
      await _prefs.setString(_key, jsonEncode([for (final o in _ops) o.toJson()]));
    }
  }

  Future<void> flush() async {
    if (_flushing || _ops.isEmpty || _uid == null) return;
    if (_client.auth.currentSession == null) return;
    _flushing = true;
    _retry?.cancel();
    try {
      while (_ops.isNotEmpty) {
        final op = _ops.first;
        try {
          await _send(op).timeout(const Duration(seconds: 15));
        } on PostgrestException catch (e) {
          if (_isTransient(e)) rethrow;
          // Sunucu reddetti: tekrar denemek işe yaramaz.
          debugPrint('Yazma reddedildi (${op.table}): ${e.code} ${e.message}');
          lastError = e;
        }
        _synced.add(op);
        _ops.removeAt(0);
        await _persist();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Kuyruk bekliyor (${_ops.length}): $e');
      _retry = Timer(const Duration(seconds: 20), flush);
    } finally {
      _flushing = false;
    }
  }

  bool _isTransient(PostgrestException e) {
    final code = e.code ?? '';
    // JWT süresi doldu / sunucu geçici hatası / bağlantı.
    return code == 'PGRST301' || code == 'PGRST000' || code == 'PGRST001' ||
        code == '57014' || code.startsWith('08') || code.startsWith('5');
  }

  Future<void> _send(PendingOp op) async {
    final t = _client.from(op.table);
    switch (op.kind) {
      case OpKind.upsert:
        await t.upsert({...op.values, ...op.match},
            onConflict: op.match.keys.join(','));
      case OpKind.update:
        await t.update(op.values).match(_match(op));
      case OpKind.delete:
        await t.delete().match(_match(op));
    }
  }

  static Map<String, Object> _match(PendingOp op) =>
      {for (final e in op.match.entries) e.key: e.value as Object};

  /// Ağ hatası mı (kuyrukta bekletilecek) yoksa kalıcı hata mı?
  static bool isNetworkError(Object e) =>
      e is SocketException ||
      e is TimeoutException ||
      e is HttpException ||
      e.toString().contains('ClientException');

  @override
  void dispose() {
    _connSub?.cancel();
    _retry?.cancel();
    _synced.close();
    super.dispose();
  }
}
