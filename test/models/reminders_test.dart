import 'package:bebek360/models/baby.dart';
import 'package:bebek360/models/reminders.dart';
import 'package:bebek360/models/vaccine_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final born = Baby(
    id: 'b1',
    name: 'Deneme',
    status: BabyStatus.born,
    birthDate: DateTime(2026, 12, 5),
  );

  test('aşı: işaretsiz dozlar için 3 gün önce ve aşı günü, 10:00', () {
    final now = DateTime(2026, 12, 16, 12);
    final r = remindersForBaby(born, const {}, now);
    // Hep-B (doğumda) geçmişte: hatırlatma yok.
    expect(r.where((x) => x.body.startsWith('Hep-B')), isEmpty);
    final bcg = r.where((x) => x.body.startsWith('BCG I')).toList();
    expect(bcg.map((x) => x.when),
        [DateTime(2027, 2, 2, 10), DateTime(2027, 2, 5, 10)]);
    expect(bcg.last.title, 'Bugün aşı günü: Deneme');
  });

  test('yapılan doz için hatırlatma kurulmaz', () {
    final now = DateTime(2026, 12, 16);
    final done = {
      'bcg-1': DoseRecord(doseId: 'bcg-1', doneDate: DateTime(2027, 2, 5)),
    };
    final r = remindersForBaby(born, done, now);
    expect(r.where((x) => x.body.startsWith('BCG')), isEmpty);
    expect(r.where((x) => x.body.startsWith('KPA I ')), hasLength(2));
  });

  test('kimlikler kararlı ve benzersiz', () {
    final now = DateTime(2026, 12, 16);
    final a = remindersForBaby(born, const {}, now);
    final b = remindersForBaby(born, const {}, now);
    expect(a.map((x) => x.id), b.map((x) => x.id));
    expect(a.map((x) => x.id).toSet(), hasLength(a.length));
    expect(a.every((x) => x.id > 0), isTrue);
  });

  test('gebelik: kontrol dönemlerinin ilk günü', () {
    final expected = Baby(
      id: 'b2',
      name: 'Nil',
      status: BabyStatus.expected,
      dueDate: DateTime(2027, 6, 1),
    );
    final now = DateTime(2026, 12, 16);
    final r = remindersForBaby(expected, const {}, now);
    expect(r, isNotEmpty);
    expect(r.every((x) => x.when.isAfter(now) && x.when.hour == 10), isTrue);
    expect(r.every((x) => x.title.startsWith('Gebelik takvimi')), isTrue);
  });

  test('plan: en yakından uzağa ve iOS sınırı', () {
    final now = DateTime(2026, 12, 16);
    final p = planReminders([(born, const {})], now);
    expect(p.length, lessThanOrEqualTo(kMaxReminders));
    for (var i = 1; i < p.length; i++) {
      expect(p[i].when.isBefore(p[i - 1].when), isFalse);
    }
  });
}
