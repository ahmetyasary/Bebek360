import 'baby.dart';
import 'prenatal_schedule.dart';
import 'vaccine_schedule.dart';

/// Cihazda kurulacak yerel bildirim (sunucu yok; Spark planı).
class PlannedReminder {
  /// Kararlı kimlik: aynı hatırlatma yeniden planlanınca aynı sayı.
  final int id;
  final DateTime when;
  final String title;
  final String body;

  const PlannedReminder(this.id, this.when, this.title, this.body);

  @override
  String toString() => 'PlannedReminder($id, $when, $title)';
}

/// Bildirimlerin gönderildiği saat (yerel).
const kReminderHour = 10;

/// iOS bir uygulama için en fazla 64 bekleyen bildirim tutar; pay bırak.
const kMaxReminders = 48;

DateTime _at(DateTime day) =>
    DateTime(day.year, day.month, day.day, kReminderHour);

int _stableId(String key) {
  // FNV-1a, 31 bit: platformlar arası pozitif int.
  var h = 0x811c9dc5;
  for (final c in key.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0x7fffffff;
  }
  return h;
}

/// Bir bebek için hatırlatmalar:
/// - Doğduysa: işaretlenmemiş her aşı dozu için önerilen tarihten 3 gün önce
///   ve o gün, saat 10:00.
/// - Bekleniyorsa: her gebelik kontrolü/testi aralığının ilk günü, 10:00.
/// Geçmişte kalanlar atlanır.
List<PlannedReminder> remindersForBaby(
  Baby baby,
  Map<String, DoseRecord> done,
  DateTime now,
) {
  final name = baby.name.trim().isEmpty ? 'Bebek' : baby.name.trim();
  final out = <PlannedReminder>[];

  void add(String key, DateTime when, String title, String body) {
    if (when.isAfter(now)) {
      out.add(PlannedReminder(_stableId('${baby.id}/$key'), when, title, body));
    }
  }

  final birth = baby.birthDate;
  if (baby.status == BabyStatus.born && birth != null) {
    for (final dose in kVaccineSchedule) {
      if (done.containsKey(dose.id)) continue;
      final due = dose.dueDate(birth);
      final label = '${dose.vaccine.code} ${dose.dose}';
      add('${dose.id}/-3', _at(due.subtract(const Duration(days: 3))),
          'Aşı yaklaşıyor: $name', '$label 3 gün sonra (${dose.ageLabel}).');
      add('${dose.id}/0', _at(due), 'Bugün aşı günü: $name',
          '$label takvime göre bugün. Yapıldığında uygulamada işaretleyin.');
    }
  } else if (baby.dueDate != null) {
    for (final item in kPrenatalSchedule) {
      add('prenatal/${item.id}', _at(item.startDate(baby.dueDate!)),
          'Gebelik takvimi: ${item.title}', '${item.weekLabel}. ${item.note}');
    }
  }
  return out;
}

/// Tüm bebeklerin hatırlatmaları, en yakından uzağa, iOS sınırı içinde.
List<PlannedReminder> planReminders(
  List<(Baby, Map<String, DoseRecord>)> babies,
  DateTime now,
) {
  final all = [
    for (final (b, done) in babies) ...remindersForBaby(b, done, now),
  ]..sort((a, b) => a.when.compareTo(b.when));
  return all.take(kMaxReminders).toList();
}
