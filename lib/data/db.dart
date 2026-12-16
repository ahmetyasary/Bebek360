import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'live_query.dart';
import 'outbox.dart';
import 'row.dart';

/// Uygulamanın tek veri kapısı: okumalar [watch], yazmalar çevrimdışı kuyruk.
///
/// Yazma metotları kayıt cihaza alınınca biter (sunucuyu beklemez); ekran
/// kaydı [watch] akışında hemen görür. "Kim girdi" bilgisi sunucuda
/// tetikleyiciyle yazılır; burada da yerel gösterim için eklenir.
class Db {
  Db(this.client, this.prefs) : outbox = Outbox(prefs, client);

  static late Db instance;

  final SupabaseClient client;
  final SharedPreferences prefs;
  final Outbox outbox;

  String? uid;
  String? role; // 'anne' | 'baba'

  static final _rnd = Random.secure();

  /// İstemcide üretilen UUID v4 (kuyruk tekrar gönderse de aynı kayıt).
  static String newId() {
    final b = List<int>.generate(16, (_) => _rnd.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  Stream<List<Row>> watch(
    String table, {
    required Map<String, Object> eq,
    String? orderBy,
    bool descending = false,
    int? limit,
    (String, DateTime)? since,
  }) =>
      LiveQuery(
        client: client,
        outbox: outbox,
        prefs: prefs,
        table: table,
        eq: eq,
        orderBy: orderBy,
        descending: descending,
        limit: limit,
        since: since,
      ).watch();

  /// Yeni kayıt (ya da anahtarı aynı olanın üzerine yazma). [pk]: birincil
  /// anahtar sütunları; değerleri [values] içinde olmalı.
  Future<void> insert(String table, Row values, {List<String> pk = const ['id']}) {
    final match = {for (final k in pk) k: values[k]};
    final rest = Map<String, dynamic>.of(values)..removeWhere((k, _) => pk.contains(k));
    return outbox.add(PendingOp(
      id: outbox.newOpId(),
      table: table,
      kind: OpKind.upsert,
      match: match,
      values: {
        ...rest,
        'created_by': uid,
        'created_by_role': role,
        'created_at': iso(DateTime.now()),
      },
    ));
  }

  Future<void> update(String table, Row match, Row values) => outbox.add(PendingOp(
        id: outbox.newOpId(),
        table: table,
        kind: OpKind.update,
        match: match,
        values: {...values, 'updated_at': iso(DateTime.now())},
      ));

  Future<void> delete(String table, Row match) => outbox.add(PendingOp(
        id: outbox.newOpId(),
        table: table,
        kind: OpKind.delete,
        match: match,
      ));
}
