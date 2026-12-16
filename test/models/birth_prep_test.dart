import 'package:bebek360/models/birth_prep.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kilo: kg ya da gram, virgül ya da nokta', () {
    expect(parseWeightKg('3,25'), 3.25);
    expect(parseWeightKg('3.25'), 3.25);
    expect(parseWeightKg('3250'), 3.25);
    expect(parseWeightKg(''), isNull);
    expect(parseWeightKg('abc'), isNull);
    expect(parseWeightKg('25'), isNull); // 25 kg yenidoğan olamaz
  });

  test('cm makul aralıkta', () {
    expect(parseCm('50'), 50);
    expect(parseCm('34,5', min: 20, max: 45), 34.5);
    expect(parseCm('500'), isNull);
    expect(parseCm(''), isNull);
  });

  test('çanta: kategori, sonra sıra', () {
    final sorted = sortBagItems(const [
      BagItem(id: 'a', title: 'A', category: BagCategory.bebek, order: 1),
      BagItem(id: 'b', title: 'B', category: BagCategory.belgeler, order: 5),
      BagItem(id: 'c', title: 'C', category: BagCategory.bebek, order: 0),
    ]);
    expect(sorted.map((i) => i.id), ['b', 'c', 'a']);
  });

  test('önerilen listede her kategori var', () {
    final cats = kSuggestedBagItems.map((e) => e.$1).toSet();
    expect(cats, BagCategory.values.toSet());
  });

  test('doğum planı boşluk kontrolü', () {
    expect(const BirthPlan().isEmpty, isTrue);
    expect(const BirthPlan(skinToSkin: true).isEmpty, isFalse);
    expect(BirthPlan.fromMap({'hospital': ' X '}).toMap()['hospital'], 'X');
  });
}
