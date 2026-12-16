import 'dart:math';

import '../data/row.dart';

/// Supabase yapısı (supabase/migrations):
///
/// families (id, created_by)
/// family_members (family_id, user_id, role, display_name, joined_at)
/// invites (code, family_id, expires_at) — ailenin tek geçerli kodu
/// babies (family_id, ...) ve bebeğe bağlı kayıt tabloları;
///   her kayıtta created_by + created_by_role (sunucuda yazılır)
///
/// Aile kurma, davet, katılma ve çıkarma RPC fonksiyonlarıyla yapılır.

/// Ailedeki rol. Kayıtlarda "kim girdi" etiketi olarak gösterilir.
enum ParentRole { anne, baba }

extension ParentRoleX on ParentRole {
  String get label => this == ParentRole.anne ? 'Anne' : 'Baba';
}

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((v) => v.name == name, orElse: () => fallback);

class FamilyMember {
  final String uid;
  final ParentRole role;
  final String displayName;
  final DateTime? joinedAt;

  const FamilyMember({
    required this.uid,
    required this.role,
    required this.displayName,
    this.joinedAt,
  });

  /// Tablo: family_members
  factory FamilyMember.fromMap(Row map) => FamilyMember(
        uid: map['user_id'] as String,
        role: _enumByName(ParentRole.values, map['role'], ParentRole.anne),
        displayName: (map['display_name'] as String?) ?? '',
        joinedAt: ts(map['joined_at']),
      );
}

class Family {
  final String id;
  final Map<String, FamilyMember> members;
  final String createdBy;

  const Family({
    required this.id,
    required this.members,
    required this.createdBy,
  });

  /// families satırı + family_members satırları.
  factory Family.fromRows(Row family, List<Row> memberRows) {
    final list = [for (final r in memberRows) FamilyMember.fromMap(r)]
      ..sort((a, b) => (a.joinedAt ?? DateTime(0)).compareTo(b.joinedAt ?? DateTime(0)));
    return Family(
      id: family['id'] as String,
      members: {for (final m in list) m.uid: m},
      createdBy: (family['created_by'] as String?) ?? '',
    );
  }

  List<String> get memberIds => members.keys.toList();

  FamilyMember? member(String uid) => members[uid];

  /// Kurucunun dışında biri katıldı mı? (Davet ekranında "Eşin katıldı")
  bool get hasPartner => memberIds.length > 1;
}

class FamilyInvite {
  final String code;
  final String familyId;
  final DateTime expiresAt;

  const FamilyInvite({
    required this.code,
    required this.familyId,
    required this.expiresAt,
  });

  bool isExpired([DateTime? now]) =>
      !(now ?? DateTime.now()).isBefore(expiresAt);

  factory FamilyInvite.fromMap(Row map) => FamilyInvite(
        code: map['code'] as String,
        familyId: (map['family_id'] as String?) ?? '',
        expiresAt: tsReq(map['expires_at']),
      );
}

/// Davet kodları: karışan karakterler (0/O, 1/I/L) yok, 6 hane.
/// 30^6 ≈ 729 milyon olasılık; kod 7 gün geçerli ve tek tek okunabilir
/// (listelenemez), tahminle bulunması pratikte mümkün değil.
class InviteCode {
  static const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ2345679';
  static const length = 6;
  static const validFor = Duration(days: 7);

  static String generate([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(length, (_) => alphabet[r.nextInt(alphabet.length)])
        .join();
  }

  /// Kullanıcı girişini sadeleştirir: boşluk/tire atılır, büyük harfe çevrilir.
  static String normalize(String input) =>
      input.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');

  static bool isValid(String code) =>
      code.length == length && code.split('').every(alphabet.contains);

  /// Gösterim: "ABC 123" (okunması ve sesli söylenmesi kolay).
  static String pretty(String code) => code.length == length
      ? '${code.substring(0, 3)} ${code.substring(3)}'
      : code;
}
