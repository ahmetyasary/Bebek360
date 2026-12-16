import 'package:bebek360/models/vaccine_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ScheduledDose dose(String id) =>
      kVaccineSchedule.firstWhere((d) => d.id == id);

  test('2026 takvimi: 20 doz, kimlikler benzersiz', () {
    expect(kVaccineSchedule, hasLength(20));
    expect(kVaccineSchedule.map((d) => d.id).toSet(), hasLength(20));
    expect(groupedSchedule().map((g) => g.$1),
        [0, 2, 4, 6, 9, 12, 18, 24, 48, 156]);
  });

  test('aşı kartındaki satırlar', () {
    expect(dose('hepb-1').ageLabel, 'Doğumda');
    expect(dose('bcg-1').ageLabel, '2. ay sonu');
    expect(dose('dabt6-3').ageMonths, 6);
    expect(dose('dabt6-r').ageMonths, 18);
    expect(dose('kkk-e').dose, 'Ek doz');
    expect(dose('kkk-e').ageMonths, 9);
    expect(dose('vzv-2').ageLabel, '48. ay');
    expect(dose('td-r').ageLabel, '13 yaş');
  });

  test('önerilen tarih: ay ekleme ve ay sonu taşması', () {
    final birth = DateTime(2026, 12, 31);
    expect(dose('hepb-1').dueDate(birth), DateTime(2026, 12, 31));
    expect(dose('bcg-1').dueDate(birth), DateTime(2027, 2, 28));
    expect(dose('kpa-2').dueDate(birth), DateTime(2027, 4, 30));
    expect(dose('kkk-1').dueDate(birth), DateTime(2027, 12, 31));
    expect(dose('td-r').dueDate(birth), DateTime(2039, 12, 31));
  });

  test('durum: yapıldı, gecikti, yaklaşıyor, ileride', () {
    final birth = DateTime(2026, 12, 5);
    final today = DateTime(2027, 2, 1, 15);
    final rec = DoseRecord(doseId: 'hepb-1', doneDate: DateTime(2026, 12, 5));
    expect(doseStatus(dose('hepb-1'), birth, rec, today), DoseStatus.done);
    // 2. ay sonu = 5 Şubat: 4 gün kaldı.
    expect(doseStatus(dose('bcg-1'), birth, null, today), DoseStatus.due);
    expect(doseStatus(dose('kpa-2'), birth, null, today), DoseStatus.upcoming);
    expect(doseStatus(dose('hepb-1'), birth, null, today), DoseStatus.overdue);
  });

  test('aşı sonrası belirtiler kaydedilir ve geri okunur', () {
    final rec = DoseRecord(
      doseId: 'hepb-1',
      doneDate: DateTime(2026, 12, 5),
      reactions: {VaccineReaction.fussy, VaccineReaction.fever},
    );
    final map = rec.toMap();
    expect(map['reactions'], ['fever', 'fussy']);
    final back = DoseRecord.fromMap('hepb-1', map);
    expect(back.reactions, rec.reactions);
    expect(back.reactionsLine, 'Ateş, Huzursuzluk');
    // Belirtisiz kayıtta boş liste yazılır: düzeltmede eski belirtiler silinir.
    expect(DoseRecord(doseId: 'x', doneDate: DateTime(2026)).toMap()['reactions'],
        isEmpty);
  });
}
