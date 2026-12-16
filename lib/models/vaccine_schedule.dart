import 'package:cloud_firestore/cloud_firestore.dart';

import 'daily_log.dart';
import 'family.dart';

/// Kaynak: T.C. Sağlık Bakanlığı, Ulusal Çocukluk Dönemi Aşılama Takvimi
/// (2026; 1 Eylül 2026 itibarıyla güncellenmiş aşı kartı),
/// https://hsgm.saglik.gov.tr/depo/birimler/asi-ile-onlenebilir-hastaliklar-db/dokumanlar/asi_karti_2026.pdf
const kVaccineScheduleSource =
    'Sağlık Bakanlığı Ulusal Çocukluk Dönemi Aşılama Takvimi (2026)';

class VaccineInfo {
  final String code;
  final String name;
  const VaccineInfo(this.code, this.name);
}

/// Takvimdeki aşılar; adlar aşı kartındaki açıklamalardan.
const kVaccines = <String, VaccineInfo>{
  'hepb': VaccineInfo('Hep-B', 'Hepatit B aşısı'),
  'bcg': VaccineInfo('BCG', 'Verem aşısı'),
  'kpa': VaccineInfo('KPA', 'Konjuge pnömokok aşısı'),
  'dabt6': VaccineInfo('DaBT-İPA-Hib-HepB',
      'Difteri, asellüler boğmaca, tetanos, inaktif polio, Hemofilus influenza tip b, hepatit B aşısı'),
  'opa': VaccineInfo('OPA', 'Oral polio aşısı'),
  'vzv': VaccineInfo('Suçiçeği', 'Suçiçeği aşısı'),
  'kkk': VaccineInfo('KKK', 'Kızamık, kızamıkçık, kabakulak aşısı'),
  'hepa': VaccineInfo('Hep-A', 'Hepatit A aşısı'),
  'dabt4': VaccineInfo(
      'DaBT-İPA', 'Difteri, asellüler boğmaca, tetanos, inaktif polio aşısı'),
  'td': VaccineInfo('Td', 'Erişkin tetanos difteri aşısı'),
};

/// Takvimdeki tek doz. [ageMonths]: doğumdan sonra kaçıncı ayın sonu
/// (doğum = 0, 13 yaş = 156).
class ScheduledDose {
  final String id;
  final String vaccineKey;
  final String dose; // I, II, III, Rapel, Ek doz
  final int ageMonths;

  const ScheduledDose(this.id, this.vaccineKey, this.dose, this.ageMonths);

  VaccineInfo get vaccine => kVaccines[vaccineKey]!;

  String get ageLabel => switch (ageMonths) {
        0 => 'Doğumda',
        48 => '48. ay',
        156 => '13 yaş',
        _ => '$ageMonths. ay sonu',
      };

  /// Önerilen tarih: doğum tarihine [ageMonths] takvim ayı eklenir
  /// (ay sonunda gün taşarsa o ayın son gününe çekilir).
  DateTime dueDate(DateTime birth) {
    if (ageMonths == 0) return DateTime(birth.year, birth.month, birth.day);
    final m = birth.month - 1 + ageMonths;
    final y = birth.year + m ~/ 12;
    final month = m % 12 + 1;
    final lastDay = DateTime(y, month + 1, 0).day;
    return DateTime(y, month, birth.day > lastDay ? lastDay : birth.day);
  }
}

/// 2026 takvimi (aşı kartındaki tablo, satır satır).
const kVaccineSchedule = <ScheduledDose>[
  ScheduledDose('hepb-1', 'hepb', 'I', 0),
  ScheduledDose('bcg-1', 'bcg', 'I', 2),
  ScheduledDose('kpa-1', 'kpa', 'I', 2),
  ScheduledDose('kpa-2', 'kpa', 'II', 4),
  ScheduledDose('kpa-r', 'kpa', 'Rapel', 12),
  ScheduledDose('dabt6-1', 'dabt6', 'I', 2),
  ScheduledDose('dabt6-2', 'dabt6', 'II', 4),
  ScheduledDose('dabt6-3', 'dabt6', 'III', 6),
  ScheduledDose('dabt6-r', 'dabt6', 'Rapel', 18),
  ScheduledDose('opa-1', 'opa', 'I', 6),
  ScheduledDose('opa-2', 'opa', 'II', 18),
  ScheduledDose('vzv-1', 'vzv', 'I', 12),
  ScheduledDose('vzv-2', 'vzv', 'II', 48),
  ScheduledDose('kkk-e', 'kkk', 'Ek doz', 9),
  ScheduledDose('kkk-1', 'kkk', 'I', 12),
  ScheduledDose('kkk-2', 'kkk', 'II', 48),
  ScheduledDose('hepa-1', 'hepa', 'I', 18),
  ScheduledDose('hepa-2', 'hepa', 'II', 24),
  ScheduledDose('dabt4-r', 'dabt4', 'Rapel', 48),
  ScheduledDose('td-r', 'td', 'Rapel', 156),
];

/// Yapılan doz kaydı: babies/{id}/vaccineDoses/{doseId}.
/// Aşıdan sonra ailenin gördüğü durum; yalnızca kayıt içindir, uygulama
/// değerlendirmez.
enum VaccineReaction { fever, site, fussy, sleepy, appetite, rash }

extension VaccineReactionX on VaccineReaction {
  String get label => switch (this) {
        VaccineReaction.fever => 'Ateş',
        VaccineReaction.site => 'Aşı yerinde kızarıklık/şişlik',
        VaccineReaction.fussy => 'Huzursuzluk',
        VaccineReaction.sleepy => 'Uyku hali',
        VaccineReaction.appetite => 'İştahsızlık',
        VaccineReaction.rash => 'Döküntü',
      };
}

class DoseRecord {
  final String doseId;
  final DateTime doneDate;
  final String? note;
  final Set<VaccineReaction> reactions;
  final ParentRole? by;

  const DoseRecord({
    required this.doseId,
    required this.doneDate,
    this.note,
    this.reactions = const {},
    this.by,
  });

  factory DoseRecord.fromFirestore(
          DocumentSnapshot<Map<String, dynamic>> doc) =>
      DoseRecord.fromMap(doc.id, doc.data()!);

  factory DoseRecord.fromMap(String id, Map<String, dynamic> d) => DoseRecord(
        doseId: id,
        doneDate: (d['doneDate'] as Timestamp).toDate(),
        note: d['note'] as String?,
        reactions: {
          for (final r in (d['reactions'] as List?) ?? const [])
            for (final v in VaccineReaction.values)
              if (v.name == r) v,
        },
        by: roleFrom(d['createdByRole']),
      );

  Map<String, dynamic> toMap() => {
        'doneDate': Timestamp.fromDate(doneDate),
        if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
        if (reactions.isNotEmpty)
          'reactions': [
            for (final v in VaccineReaction.values)
              if (reactions.contains(v)) v.name
          ],
      };

  /// "Ateş, Huzursuzluk" ya da boş.
  String get reactionsLine => [
        for (final v in VaccineReaction.values)
          if (reactions.contains(v)) v.label
      ].join(', ');
}

enum DoseStatus { done, overdue, due, upcoming }

/// Bir dozun bugünkü durumu. "due": önerilen tarihe 14 gün ya da daha az
/// kaldı ya da tarih bugün. "overdue": önerilen tarih geçti, yapılmadı.
DoseStatus doseStatus(
    ScheduledDose dose, DateTime birth, DoseRecord? record, DateTime today) {
  if (record != null) return DoseStatus.done;
  final day = DateTime(today.year, today.month, today.day);
  final due = dose.dueDate(birth);
  if (due.isBefore(day)) return DoseStatus.overdue;
  if (due.difference(day).inDays <= 14) return DoseStatus.due;
  return DoseStatus.upcoming;
}

/// Takvimi önerilen tarihe göre gruplar (aynı ayın dozları bir arada).
List<(int ageMonths, List<ScheduledDose>)> groupedSchedule() {
  final map = <int, List<ScheduledDose>>{};
  for (final d in kVaccineSchedule) {
    map.putIfAbsent(d.ageMonths, () => []).add(d);
  }
  final keys = map.keys.toList()..sort();
  return [for (final k in keys) (k, map[k]!)];
}
