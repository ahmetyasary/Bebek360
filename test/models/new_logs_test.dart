import 'package:bebek360/models/food_trial.dart';
import 'package:bebek360/models/health_log.dart';
import 'package:bebek360/models/mother_weight.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ek gıda', () {
    test('foodKey yazım farklarını birleştirir', () {
      expect(foodKey('Tatlı Patates '), 'tatli-patates');
      expect(foodKey('tatlı  patates'), 'tatli-patates');
      expect(foodKey('YOĞURT'), 'yogurt');
      expect(foodKey('İncir'), foodKey('incir'));
      expect(foodDisplayName('  elma '), 'Elma');
      expect(foodDisplayName('incir'), 'İncir');
    });

    test('özet: durum, gün sayısı, sıralama, alerji', () {
      final trials = [
        FoodTrial(id: '1', food: 'Elma', time: DateTime(2026, 12, 10, 9)),
        FoodTrial(id: '2', food: 'elma', time: DateTime(2026, 12, 10, 18)),
        FoodTrial(id: '3', food: 'Elma', time: DateTime(2026, 12, 11, 9)),
        FoodTrial(
            id: '4',
            food: 'Yumurta',
            time: DateTime(2026, 12, 12),
            skin: {SkinSign.rash}),
        FoodTrial(
            id: '5',
            food: 'Havuç',
            time: DateTime(2026, 12, 9),
            mood: MoodSign.fussy),
      ];
      final s = summarizeFoods(trials, {'balik': 'Balık', 'havuc': 'Havuç'});
      expect(s.map((f) => f.key),
          ['yumurta', 'elma', 'havuc', 'balik']); // son denenen önce
      final elma = s[1];
      expect(elma.trials.length, 3);
      expect(elma.days, 2);
      expect(elma.status, FoodStatus.ok);
      expect(s[0].status, FoodStatus.reaction);
      expect(s[2].status, FoodStatus.allergy); // işaret tepkiden önce gelir
      expect(s[3].trials, isEmpty);
      expect(s[3].lastAt, isNull);
      // Yalnız duygu durumu tepki sayılmaz.
      expect(trials[4].hasReaction, isFalse);

      final p = commonFoodProgress(s);
      expect(p.tried, 3); // elma, yumurta, havuç; balık denenmedi
      expect(p.total, kCommonFoodList.length);
    });

    test('kayıt gidiş-dönüş', () {
      final t = FoodTrial(
        id: 'x',
        food: 'Armut',
        time: DateTime(2026, 12, 1, 12),
        stool: {StoolSign.green, StoolSign.mucus},
        skin: {SkinSign.itch},
        mood: MoodSign.happy,
        note: '  az yedi ',
      );
      final back = FoodTrial.fromMap('x', t.toMap());
      expect(back.stool, t.stool);
      expect(back.skin, t.skin);
      expect(back.mood, MoodSign.happy);
      expect(back.note, 'az yedi');
      expect(back.signsLine, 'Yeşil kaka · Mukuslu kaka · Kaşıntı · Neşeli');
    });
  });

  group('sağlık günlüğü', () {
    test('ateş ayrıştırma ve biçim', () {
      expect(parseTemp('37,8'), 37.8);
      expect(parseTemp('378'), isNull); // yazım hatası
      expect(parseTemp('33'), isNull);
      expect(formatTemp(38), '38,0 °C');
    });

    test('kayıt gidiş-dönüş, boş alanlar null', () {
      final e = HealthEntry(
        id: 'a',
        kind: HealthKind.medicine,
        time: DateTime(2026, 12, 2, 8),
        medicine: 'Parasetamol şurup',
        dose: ' 2,5 ml ',
        note: '',
      );
      final map = e.toMap();
      expect(map['note'], isNull); // boş alan null yazılır (düzeltmede eskisi silinsin)
      expect(map['dose'], '2,5 ml');
      final back = HealthEntry.fromMap('a', map);
      expect(back.title, 'Parasetamol şurup');
      expect(back.detail, '2,5 ml');
    });
  });

  group('anne kilo', () {
    test('özet: gebelik öncesi ve son tartı', () {
      final s = summarizeWeights([
        MotherWeight(id: '2', date: DateTime(2026, 9, 1), kg: 64),
        MotherWeight(
            id: '1', date: DateTime(2026, 5, 1), kg: 60, beforePregnancy: true),
        MotherWeight(id: '3', date: DateTime(2026, 12, 1), kg: 68.5),
      ]);
      expect(s.before!.kg, 60);
      expect(s.latest!.kg, 68.5);
      expect(s.change, closeTo(8.5, 1e-9));
      expect(formatKg(s.change!, signed: true), '+8,5 kg');
      expect(formatKg(-1.25, signed: true), '−1,3 kg');
      expect(summarizeWeights([]).change, isNull);
    });

    test('ayrıştırma ve gebelik haftası', () {
      expect(parseMotherKg('68,4'), 68.4);
      expect(parseMotherKg('684'), isNull);
      final due = DateTime(2027, 2, 5); // SAT 1 Mayıs 2026
      expect(pregnancyWeekAt(due, DateTime(2026, 5, 15)), 2);
      expect(pregnancyWeekAt(due, DateTime(2026, 4, 1)), isNull);
    });
  });

  test('ek gıda takvimi: güne göre gruplar, besinin kaçıncı günü', () {
    FoodTrial t(String food, DateTime at) =>
        FoodTrial(id: '$food$at', food: food, time: at);
    final cal = foodCalendar([
      t('Elma', DateTime(2027, 6, 1, 9)),
      t('Elma', DateTime(2027, 6, 1, 17)),
      t('Havuç', DateTime(2027, 6, 2, 10)),
      t('elma', DateTime(2027, 6, 3, 9)),
    ]);
    expect(cal.map((d) => d.day.day), [3, 2, 1]);
    expect(cal.first.items.single.dayNo, 2); // elma, 2. farklı gün
    expect(cal.last.items.map((i) => i.dayNo), [1, 1]);
    expect(cal[1].items.single.dayNo, 1);
  });
}
