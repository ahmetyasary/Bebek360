import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore yapısı (kurallar: firestore.rules)
///
/// families/{familyId}
///   memberIds: [uid, ...]               ← sorgu + güvenlik kuralı için
///   members:   { uid: {role, displayName, joinedAt} }
///   createdBy, createdAt, activeInviteCode
///   babies/{babyId}/feedings|diapers|sleeps|growth|moments|vaccines/{id}
///     her kayıtta createdBy (uid) + createdByRole (anne/baba)
///
/// invites/{code}
///   familyId, createdBy, createdAt, expiresAt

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

  factory FamilyMember.fromMap(String uid, Map<String, dynamic> map) =>
      FamilyMember(
        uid: uid,
        role: _enumByName(ParentRole.values, map['role'], ParentRole.anne),
        displayName: (map['displayName'] as String?) ?? '',
        joinedAt: (map['joinedAt'] as Timestamp?)?.toDate(),
      );

  /// joinedAt sunucu saatiyle yazılır.
  Map<String, dynamic> toMap() => {
        'role': role.name,
        'displayName': displayName,
        'joinedAt': FieldValue.serverTimestamp(),
      };
}

class Family {
  final String id;
  final List<String> memberIds;
  final Map<String, FamilyMember> members;
  final String createdBy;
  final String? activeInviteCode;

  const Family({
    required this.id,
    required this.memberIds,
    required this.members,
    required this.createdBy,
    this.activeInviteCode,
  });

  factory Family.fromMap(String id, Map<String, dynamic> map) {
    final raw = (map['members'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Family(
      id: id,
      memberIds: List<String>.from(map['memberIds'] ?? const []),
      members: {
        for (final e in raw.entries)
          e.key: FamilyMember.fromMap(
              e.key, (e.value as Map).cast<String, dynamic>()),
      },
      createdBy: (map['createdBy'] as String?) ?? '',
      activeInviteCode: map['activeInviteCode'] as String?,
    );
  }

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

  factory FamilyInvite.fromMap(String code, Map<String, dynamic> map) =>
      FamilyInvite(
        code: code,
        familyId: map['familyId'] as String,
        expiresAt: (map['expiresAt'] as Timestamp).toDate(),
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
