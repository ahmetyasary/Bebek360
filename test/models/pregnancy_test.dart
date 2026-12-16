import 'package:bebek360/models/pregnancy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Naegele (SAT + 280 gün)', () {
    test('SAT -> TDT', () {
      expect(
          dueDateFromLastPeriod(DateTime(2026, 1, 1)), DateTime(2026, 10, 8));
    });

    test('TDT -> SAT geri hesap', () {
      expect(
          lastPeriodFromDueDate(DateTime(2026, 10, 8)), DateTime(2026, 1, 1));
    });

    test('yaz saati geçişi gün sayısını bozmaz', () {
      // Türkiye'de DST yok ama başka saat dilimlerinde 23 saatlik gün olur.
      expect(
          daysBetween(DateTime(2026, 3, 28, 23), DateTime(2026, 3, 30, 1)), 2);
    });
  });

  group('GestationalAge', () {
    final due = DateTime(2026, 10, 8); // SAT 1 Ocak 2026

    test('24+3', () {
      final ga = GestationalAge.fromDueDate(due, on: DateTime(2026, 6, 21));
      expect(ga.short, '24+3');
      expect(ga.trimester, 2);
      expect(ga.isTerm, isFalse);
    });

    test('trimester sınırları', () {
      expect(const GestationalAge(13 * 7 + 6).trimester, 1);
      expect(const GestationalAge(14 * 7).trimester, 2);
      expect(const GestationalAge(27 * 7 + 6).trimester, 2);
      expect(const GestationalAge(28 * 7).trimester, 3);
    });

    test('miad: 37+0 – 41+6', () {
      expect(const GestationalAge(36 * 7 + 6).isTerm, isFalse);
      expect(const GestationalAge(37 * 7).isTerm, isTrue);
      expect(const GestationalAge(41 * 7 + 6).isTerm, isTrue);
      expect(const GestationalAge(42 * 7).isPostTerm, isTrue);
    });

    test('TDT gününde 40+0 ve ilerleme 1.0', () {
      final ga = GestationalAge.fromDueDate(due, on: due);
      expect(ga.short, '40+0');
      expect(ga.progress, 1.0);
    });
  });
}
