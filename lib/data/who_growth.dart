import 'dart:math' as math;

part 'who_growth_tables.dart';

/// WHO Child Growth Standards (2006), 0–24 ay: kilo-yaş, boy-yaş (yatarak),
/// baş çevresi-yaş. LMS yöntemi; aylar arasında doğrusal ara değer.
const kWhoGrowthSource = 'WHO Çocuk Büyüme Standartları (2006)';

enum GrowthMeasure { weight, length, head }

enum GrowthSex { boy, girl }

extension GrowthMeasureX on GrowthMeasure {
  String get label => switch (this) {
        GrowthMeasure.weight => 'Kilo',
        GrowthMeasure.length => 'Boy',
        GrowthMeasure.head => 'Baş çevresi',
      };
  String get unit => this == GrowthMeasure.weight ? 'kg' : 'cm';
}

/// WHO eğrilerinde gösterilen persentiller ve z karşılıkları.
const kWhoPercentiles = <(int, double)>[
  (3, -1.8808),
  (15, -1.0364),
  (50, 0),
  (85, 1.0364),
  (97, 1.8808),
];

/// Tablonun kapsadığı en büyük yaş (ay).
const kWhoMaxMonth = 24;

/// Ortalama ay uzunluğu (WHO: 365.25 / 12 gün).
const kDaysPerMonth = 30.4375;

double ageInMonths(DateTime birth, DateTime on) =>
    on.difference(DateTime(birth.year, birth.month, birth.day)).inHours /
    24 /
    kDaysPerMonth;

class Lms {
  final double l, m, s;
  const Lms(this.l, this.m, this.s);

  /// z puanına karşılık gelen ölçü.
  double valueAt(double z) => l == 0
      ? m * math.exp(s * z)
      : m * math.pow(1 + l * s * z, 1 / l).toDouble();

  double rawZ(double x) =>
      l == 0 ? math.log(x / m) / s : (math.pow(x / m, l) - 1) / (l * s);

  /// WHO'nun kilo için önerdiği sınırlandırılmış z (|z| > 3 bölgesinde
  /// SD2–SD3 aralığı kullanılır). Boy ve baş çevresinde L = 1, z doğrusal.
  double zScore(double x) {
    final z = rawZ(x);
    if (l == 1 || z.abs() <= 3) return z;
    if (z > 3) {
      final sd3 = valueAt(3), sd2 = valueAt(2);
      return 3 + (x - sd3) / (sd3 - sd2);
    }
    final sd3 = valueAt(-3), sd2 = valueAt(-2);
    return -3 + (x - sd3) / (sd2 - sd3);
  }
}

List<List<double>> _table(GrowthMeasure m, GrowthSex s) => switch ((m, s)) {
      (GrowthMeasure.weight, GrowthSex.boy) => _weightBoy,
      (GrowthMeasure.weight, GrowthSex.girl) => _weightGirl,
      (GrowthMeasure.length, GrowthSex.boy) => _lengthBoy,
      (GrowthMeasure.length, GrowthSex.girl) => _lengthGirl,
      (GrowthMeasure.head, GrowthSex.boy) => _headBoy,
      (GrowthMeasure.head, GrowthSex.girl) => _headGirl,
    };

/// [months] yaşındaki LMS; tablo dışında null (0–24 ay).
Lms? whoLms(GrowthMeasure measure, GrowthSex sex, double months) {
  if (months < 0 || months > kWhoMaxMonth) return null;
  final t = _table(measure, sex);
  final i = months.floor().clamp(0, kWhoMaxMonth - 1);
  final f = months - i;
  final a = t[i], b = t[i + 1];
  double lerp(int k) => a[k] + (b[k] - a[k]) * f;
  return Lms(lerp(1), lerp(2), lerp(3));
}

/// Standart normal dağılımın birikimli olasılığı (Abramowitz–Stegun 7.1.26).
double normalCdf(double z) {
  final x = z.abs() / math.sqrt2;
  final t = 1 / (1 + 0.3275911 * x);
  final y = 1 -
      (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t -
                      0.284496736) *
                  t +
              0.254829592) *
          t *
          math.exp(-x * x);
  return z >= 0 ? (1 + y) / 2 : (1 - y) / 2;
}

class GrowthAssessment {
  final double z;
  final double percentile;
  const GrowthAssessment(this.z, this.percentile);
}

GrowthAssessment? assess(GrowthMeasure measure, GrowthSex sex, DateTime birth,
    DateTime on, double value) {
  final lms = whoLms(measure, sex, ageInMonths(birth, on));
  if (lms == null || value <= 0) return null;
  final z = lms.zScore(value);
  return GrowthAssessment(z, normalCdf(z) * 100);
}
