import 'dart:math';

import 'package:bebek360/models/family.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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

  test('Family.fromMap', () {
    final f = Family.fromMap('f1', {
      'createdBy': 'u1',
      'memberIds': ['u1', 'u2'],
      'members': {
        'u1': {'role': 'anne', 'displayName': 'Ayşe'},
        'u2': {
          'role': 'baba',
          'displayName': 'Ahmet',
          'joinedAt': Timestamp.fromDate(DateTime(2026, 12, 1)),
        },
      },
      'activeInviteCode': 'ABC234',
    });
    expect(f.hasPartner, isTrue);
    expect(f.member('u2')!.role, ParentRole.baba);
    expect(f.member('u2')!.joinedAt, DateTime(2026, 12, 1));
    expect(f.member('u1')!.role.label, 'Anne');
  });

  test('FamilyInvite.isExpired', () {
    final inv = FamilyInvite(
        code: 'ABC234', familyId: 'f1', expiresAt: DateTime(2026, 12, 20));
    expect(inv.isExpired(DateTime(2026, 12, 19)), isFalse);
    expect(inv.isExpired(DateTime(2026, 12, 20)), isTrue);
  });
}
