import 'dart:math';

import 'package:bebek360/models/family.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InviteCode', () {
    test('6 karakter, yalnızca alfabeden', () {
      final r = Random(42);
      for (var i = 0; i < 500; i++) {
        final c = InviteCode.generate(r);
        expect(InviteCode.isValid(c), isTrue, reason: c);
      }
    });

    test('karışan karakterler alfabede yok', () {
      for (final ch in ['0', 'O', '1', 'I', 'L']) {
        expect(InviteCode.alphabet.contains(ch), isFalse, reason: ch);
      }
    });

    test('normalize: boşluk, tire, küçük harf', () {
      expect(InviteCode.normalize(' abc-23 4 '), 'ABC234');
      expect(InviteCode.isValid(InviteCode.normalize('abc 234')), isTrue);
      expect(InviteCode.isValid('ABC10O'), isFalse);
      expect(InviteCode.isValid('ABC23'), isFalse);
    });

    test('pretty', () => expect(InviteCode.pretty('ABC234'), 'ABC 234'));
  });

  test('Family.fromRows', () {
    final f = Family.fromRows({'id': 'f1', 'created_by': 'u1'}, [
      {'user_id': 'u2', 'role': 'baba', 'display_name': 'Ahmet', 'joined_at': '2026-12-01T09:00:00Z'},
      {'user_id': 'u1', 'role': 'anne', 'display_name': 'Ayşe', 'joined_at': '2026-11-01T09:00:00Z'},
    ]);
    expect(f.hasPartner, isTrue);
    expect(f.memberIds, ['u1', 'u2']); // katılma sırasıyla
    expect(f.member('u2')!.role, ParentRole.baba);
    expect(f.member('u2')!.joinedAt, DateTime.utc(2026, 12, 1, 9).toLocal());
    expect(f.member('u1')!.role.label, 'Anne');
  });

  test('FamilyInvite.fromMap', () {
    final inv = FamilyInvite.fromMap({'code': 'ABC234', 'expires_at': '2026-12-20T00:00:00Z'});
    expect(inv.code, 'ABC234');
    expect(inv.expiresAt, DateTime.utc(2026, 12, 20).toLocal());
  });

  test('FamilyInvite.isExpired', () {
    final inv = FamilyInvite(
        code: 'ABC234', familyId: 'f1', expiresAt: DateTime(2026, 12, 20));
    expect(inv.isExpired(DateTime(2026, 12, 19)), isFalse);
    expect(inv.isExpired(DateTime(2026, 12, 20)), isTrue);
  });
}
