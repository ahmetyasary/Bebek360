import '../data/row.dart';

import 'family.dart';

/// Sağlık günlüğü: ateş ölçümü, verilen ilaç, doktor ziyareti.
/// `families/{f}/babies/{b}/healthLogs/{id}`.
///
/// Uygulama ateşi ya da ilacı değerlendirmez (eşik, doz önerisi yok);
/// yalnızca ebeveynin girdiğini kaydeder ve eşiyle paylaşır.
enum HealthKind { fever, medicine, doctor }

/// Ölçüm yeri: aynı ateş farklı yerlerde farklı okunur, kayıtta durmalı.
enum TempSite { armpit, ear, forehead, rectal, mouth }

extension HealthKindX on HealthKind {
  String get label => switch (this) {
        HealthKind.fever => 'Ateş',
        HealthKind.medicine => 'İlaç',
        HealthKind.doctor => 'Doktor',
      };
}

extension TempSiteX on TempSite {
  String get label => switch (this) {
        TempSite.armpit => 'Koltuk altı',
        TempSite.ear => 'Kulak',
        TempSite.forehead => 'Alın',
        TempSite.rectal => 'Makat',
        TempSite.mouth => 'Ağız',
      };
}

T? _byName<T extends Enum>(List<T> values, Object? name) =>
    values.where((v) => v.name == name).firstOrNull;

String? _text(Object? v) {
  final s = (v as String?)?.trim();
  return s == null || s.isEmpty ? null : s;
}

/// "37,8" / "37.8" → 37.8. Termometre aralığı dışı (34–43 °C) yazım hatasıdır.
double? parseTemp(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', '.'));
  if (v == null || v < 34 || v > 43) return null;
  return v;
}

String formatTemp(double t) =>
    '${t.toStringAsFixed(1).replaceAll('.', ',')} °C';

class HealthEntry {
  final String id;
  final HealthKind kind;
  final DateTime time;
  // Ateş
  final double? temp;
  final TempSite? site;
  // İlaç
  final String? medicine;
  final String? dose;
  // Doktor ziyareti (kurulum.md: tarih ve görüşülen kişi)
  final String? doctor;
  final String? reason;
  final String? note;
  final ParentRole? createdByRole;

  const HealthEntry({
    required this.id,
    required this.kind,
    required this.time,
    this.temp,
    this.site,
    this.medicine,
    this.dose,
    this.doctor,
    this.reason,
    this.note,
    this.createdByRole,
  });

  String get title => switch (kind) {
        HealthKind.fever =>
          temp == null ? 'Ateş' : 'Ateş · ${formatTemp(temp!)}',
        HealthKind.medicine => medicine ?? 'İlaç',
        HealthKind.doctor => doctor == null ? 'Doktor ziyareti' : doctor!,
      };

  /// Başlığın altındaki ayrıntı (boş olabilir).
  String get detail => [
        if (kind == HealthKind.fever && site != null) site!.label,
        if (kind == HealthKind.medicine && dose != null) dose!,
        if (kind == HealthKind.doctor && reason != null) reason!,
        if (note != null) note!,
      ].join(' · ');

  factory HealthEntry.fromMap(String id, Map<String, dynamic> d) => HealthEntry(
        id: id,
        kind: _byName(HealthKind.values, d['kind']) ?? HealthKind.doctor,
        time: tsReq(d['time']),
        temp: dbl(d['temp']),
        site: _byName(TempSite.values, d['site']),
        medicine: _text(d['medicine']),
        dose: _text(d['dose']),
        doctor: _text(d['doctor']),
        reason: _text(d['reason']),
        note: _text(d['note']),
        createdByRole: _byName(ParentRole.values, d['created_by_role']),
      );

  Map<String, dynamic> toMap() => {
        'kind': kind.name,
        'time': iso(time),
        'temp': temp,
        'site': site?.name,
        'medicine': _text(medicine),
        'dose': _text(dose),
        'doctor': _text(doctor),
        'reason': _text(reason),
        'note': _text(note),
      };
}
