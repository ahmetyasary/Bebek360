import '../data/row.dart';

import 'family.dart';
import 'pregnancy.dart';

/// Gebelikte anne kilo takibi: `families/{f}/babies/{b}/motherWeights/{id}`.
///
/// Gebelikte alınması gereken kilo kişiye (gebelik öncesi kilo/boy, ikizlik
/// vb.) göre değişir; uygulama hedef ya da norm göstermez, yalnızca gebelik
/// öncesine göre değişimi ve haftalara göre seyri gösterir. Hedef için hekim.
class MotherWeight {
  final String id;
  final DateTime date;
  final double kg;

  /// Gebelik öncesi kilo (başlangıç noktası). En fazla bir tane olması
  /// beklenir; birden çoksa en sonuncusu geçerlidir.
  final bool beforePregnancy;
  final ParentRole? createdByRole;

  const MotherWeight({
    required this.id,
    required this.date,
    required this.kg,
    this.beforePregnancy = false,
    this.createdByRole,
  });

  /// Tablo: mother_weights
  factory MotherWeight.fromMap(String id, Row d) => MotherWeight(
        id: id,
        date: tsReq(d['date']),
        kg: dbl(d['kg']) ?? 0,
        beforePregnancy: d['before_pregnancy'] as bool? ?? false,
        createdByRole: enumOrNull(ParentRole.values, d['created_by_role']),
      );

  Row toMap() => {
        'date': iso(date),
        'kg': kg,
        'before_pregnancy': beforePregnancy,
      };
}

/// "68,4" / "68.4" → 68.4; yetişkin için makul aralık 30–250 kg.
double? parseMotherKg(String s) {
  final v = double.tryParse(s.trim().replaceAll(',', '.'));
  if (v == null || v < 30 || v > 250) return null;
  return v;
}

String formatKg(double kg, {bool signed = false}) {
  final s = kg.abs().toStringAsFixed(1).replaceAll('.', ',');
  if (!signed) return '$s kg';
  return '${kg < 0 ? '−' : '+'}$s kg';
}

class WeightSummary {
  final MotherWeight? before;
  final MotherWeight? latest; // gebelik içi en son tartı

  const WeightSummary({this.before, this.latest});

  /// Gebelik öncesine göre değişim; ikisi de yoksa null.
  double? get change =>
      before == null || latest == null ? null : latest!.kg - before!.kg;
}

/// [entries] sırasız olabilir.
WeightSummary summarizeWeights(List<MotherWeight> entries) {
  MotherWeight? before;
  MotherWeight? latest;
  for (final e in entries) {
    if (e.beforePregnancy) {
      if (before == null || !e.date.isBefore(before.date)) before = e;
    } else if (latest == null || !e.date.isBefore(latest.date)) {
      latest = e;
    }
  }
  return WeightSummary(before: before, latest: latest);
}

/// Tartının gebelik haftası (kesirli, grafik için); öncesi için null.
double? pregnancyWeekAt(DateTime dueDate, DateTime on) {
  final days = GestationalAge.fromDueDate(dueDate, on: on).totalDays;
  if (days < 0) return null;
  return days / 7;
}
