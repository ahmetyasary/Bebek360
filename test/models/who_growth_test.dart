import 'package:bebek360/data/who_growth.dart';
import 'package:flutter_test/flutter_test.dart';

import '../data/who_fixture.dart';

void main() {
  test('LMS ile hesaplanan persentiller WHO dosyasındakilerle aynı', () {
    for (final (m, g, month, p2, p50, p98) in whoPercentileFixture) {
      final measure = GrowthMeasure.values.byName(m);
      final sex = g == 'boy' ? GrowthSex.boy : GrowthSex.girl;
      final lms = whoLms(measure, sex, month.toDouble())!;
      // Dosyalarda P2.3 = -2 SD, P97.7 = +2 SD.
      expect(lms.valueAt(-2), closeTo(p2, 0.001), reason: '$m $g $month');
      expect(lms.valueAt(0), closeTo(p50, 0.0001), reason: '$m $g $month');
      expect(lms.valueAt(2), closeTo(p98, 0.001), reason: '$m $g $month');
    }
  });

  test('medyan ölçü %50, z=0', () {
    final birth = DateTime(2027, 1, 1);
    final a =
        assess(GrowthMeasure.weight, GrowthSex.boy, birth, birth, 3.3464)!;
    expect(a.z, closeTo(0, 1e-9));
    expect(a.percentile, closeTo(50, 0.01));
  });

  test('aylar arası doğrusal ara değer', () {
    final l = whoLms(GrowthMeasure.length, GrowthSex.girl, 0.5)!;
    expect(l.m, closeTo((49.1477 + 53.6872) / 2, 1e-9));
  });

  test('normal dağılım ve sınırlar', () {
    expect(normalCdf(0), closeTo(0.5, 1e-7));
    expect(normalCdf(1.8808), closeTo(0.97, 0.0005));
    expect(normalCdf(-1.0364), closeTo(0.15, 0.0005));
    expect(whoLms(GrowthMeasure.head, GrowthSex.boy, 25), isNull);
  });

  test('kiloda |z| > 3 için WHO sınırlandırması', () {
    final lms = whoLms(GrowthMeasure.weight, GrowthSex.boy, 6)!;
    final sd3 = lms.valueAt(3), sd2 = lms.valueAt(2);
    expect(lms.zScore(sd3 + (sd3 - sd2)), closeTo(4, 1e-9));
  });
}
