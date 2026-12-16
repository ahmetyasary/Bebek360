import 'package:bebek360/models/prenatal_schedule.dart';
import 'package:bebek360/models/pregnancy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const due = '2027-03-28'; // SAT 21 Haziran 2026
  final dueDate = DateTime.parse(due);

  test('rehberdeki 4 izlem var', () {
    final visits =
        kPrenatalSchedule.where((i) => i.kind == PrenatalItemKind.visit);
    expect(visits.map((v) => v.weekLabel).toList(),
        ['İlk 14 hafta', '18–24. hafta', '24–28. hafta', '36–38. hafta']);
  });

  test('25+3 haftada: 3. kontrol ve OGTT aktif', () {
    final ga = GestationalAge.fromDueDate(dueDate, on: DateTime(2026, 12, 16));
    expect(ga.short, '25+3');
    final up = upcomingPrenatal(ga);
    expect(up.map((i) => i.id), ['visit3', 'ogtt']);
    expect(up.every((i) => i.isActive(ga)), isTrue);
  });

  test('29. haftada sıradaki 4. kontrol', () {
    const ga = GestationalAge(29 * 7);
    final up = upcomingPrenatal(ga, limit: 1);
    expect(up.single.id, 'visit4');
    expect(up.single.isActive(ga), isFalse);
  });

  test('bitiş haftası dahil: 24+6 hâlâ 2. kontrol dönemi', () {
    final v2 = kPrenatalSchedule.firstWhere((i) => i.id == 'visit2');
    expect(v2.isActive(const GestationalAge(24 * 7 + 6)), isTrue);
    expect(v2.isPast(const GestationalAge(25 * 7)), isTrue);
  });

  test('tarih aralığı SAT\'tan hesaplanır', () {
    final v4 = kPrenatalSchedule.firstWhere((i) => i.id == 'visit4');
    // SAT 21.06.2026 + 36*7 = 252 gün → 28.02.2027
    expect(v4.startDate(dueDate), DateTime(2027, 2, 28));
    expect(v4.endDate(dueDate), DateTime(2027, 3, 20));
  });

  test('38. haftadan sonra hatırlatılacak bir şey kalmaz', () {
    expect(upcomingPrenatal(const GestationalAge(39 * 7)), isEmpty);
  });
}
