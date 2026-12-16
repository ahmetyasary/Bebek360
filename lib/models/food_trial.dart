import 'package:cloud_firestore/cloud_firestore.dart';

import 'family.dart';

/// Ek gıda denemeleri ve alerji işaretleri.
///
/// Sağlık Bakanlığı ve DSÖ: ilk 6 ay yalnızca anne sütü, 6. aydan itibaren
/// anne sütüyle birlikte ek besinler. Uygulama tepkileri yorumlamaz; yalnızca
/// ebeveynin gördüğünü kaydeder (kaka, cilt, duygu durumu — docs/kurulum.md).
/// Alerji işareti ebeveynin girdiği bilgidir (ör. doktor tanısı), tanı değildir.
const String kFoodSource =
    'Sağlık Bakanlığı; DSÖ (WHO) bebek beslenmesi önerisi';
const int kComplementaryStartMonths = 6;

/// Kaka: kurulum.md'deki seçenekler.
enum StoolSign { green, mucus, hard, blood }

/// Cilt: kurulum.md'deki seçenekler.
enum SkinSign { bumps, itch, rash }

/// Duygu durumu.
enum MoodSign { fussy, neutral, happy }

extension StoolSignX on StoolSign {
  String get label => switch (this) {
        StoolSign.green => 'Yeşil',
        StoolSign.mucus => 'Mukuslu',
        StoolSign.hard => 'Katı',
        StoolSign.blood => 'Kanlı',
      };
}

extension SkinSignX on SkinSign {
  String get label => switch (this) {
        SkinSign.bumps => 'Kabarıklık',
        SkinSign.itch => 'Kaşıntı',
        SkinSign.rash => 'Döküntü',
      };
}

extension MoodSignX on MoodSign {
  String get label => switch (this) {
        MoodSign.fussy => 'Huzursuz',
        MoodSign.neutral => 'Nötr',
        MoodSign.happy => 'Neşeli',
      };
}

/// Sık denenen ilk besinler (yalnızca ad listesi; öneri ya da sıra değildir).
/// Kullanıcı listede olmayan besini de yazabilir.
const Map<String, List<String>> kCommonFoods = {
  'Meyve': ['Elma', 'Armut', 'Muz', 'Şeftali', 'Kayısı', 'Erik', 'Avokado'],
  'Sebze': [
    'Havuç',
    'Kabak',
    'Patates',
    'Tatlı patates',
    'Brokoli',
    'Ispanak',
    'Bezelye'
  ],
  'Tahıl': ['Pirinç', 'Yulaf', 'Bulgur', 'Buğday', 'Şehriye'],
  'Protein': [
    'Yumurta',
    'Yoğurt',
    'Peynir',
    'Tavuk',
    'Kırmızı et',
    'Balık',
    'Mercimek',
    'Nohut',
  ],
};

List<String> get kCommonFoodList => [for (final g in kCommonFoods.values) ...g];

/// Aynı besinin farklı yazımlarını birleştiren anahtar ("Tatlı Patates " →
/// "tatli patates"). Belge kimliği olarak da kullanılır.
String foodKey(String name) {
  const map = {
    'ç': 'c', 'ğ': 'g', 'ı': 'i', 'i̇': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', //
    'â': 'a', 'î': 'i', 'û': 'u',
  };
  var s = name.trim().replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  map.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  return s.replaceAll(' ', '-');
}

/// Ad baş harfi büyük, gerisi olduğu gibi ("elma" → "Elma").
String foodDisplayName(String name) {
  final t = name.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (t.isEmpty) return t;
  final first = t[0] == 'i' ? 'İ' : (t[0] == 'ı' ? 'I' : t[0].toUpperCase());
  return first + t.substring(1);
}

T? _byName<T extends Enum>(List<T> values, Object? name) =>
    values.where((v) => v.name == name).firstOrNull;

/// Bir deneme: `families/{f}/babies/{b}/foodTrials/{id}`.
class FoodTrial {
  final String id;
  final String food; // görünen ad
  final DateTime time;
  final Set<StoolSign> stool;
  final Set<SkinSign> skin;
  final MoodSign? mood;
  final String? note;
  final ParentRole? createdByRole;

  const FoodTrial({
    required this.id,
    required this.food,
    required this.time,
    this.stool = const {},
    this.skin = const {},
    this.mood,
    this.note,
    this.createdByRole,
  });

  String get key => foodKey(food);

  /// Kaka ya da cilt işareti girildiyse "tepki görüldü" sayılır.
  bool get hasReaction => stool.isNotEmpty || skin.isNotEmpty;

  /// "Yeşil kaka · Döküntü · Huzursuz" gibi kısa özet.
  String get signsLine => [
        for (final s in stool) '${s.label} kaka',
        for (final s in skin) s.label,
        if (mood != null) mood!.label,
      ].join(' · ');

  factory FoodTrial.fromMap(String id, Map<String, dynamic> d) => FoodTrial(
        id: id,
        food: d['food'] as String? ?? '',
        time: (d['time'] as Timestamp).toDate(),
        stool: {
          for (final s in (d['stool'] as List? ?? const []))
            if (_byName(StoolSign.values, s) case final v?) v,
        },
        skin: {
          for (final s in (d['skin'] as List? ?? const []))
            if (_byName(SkinSign.values, s) case final v?) v,
        },
        mood: _byName(MoodSign.values, d['mood']),
        note: d['note'] as String?,
        createdByRole: _byName(ParentRole.values, d['createdByRole']),
      );

  Map<String, dynamic> toMap() => {
        'food': food,
        'foodKey': key,
        'time': Timestamp.fromDate(time),
        'stool': [for (final s in stool) s.name],
        'skin': [for (final s in skin) s.name],
        'mood': mood?.name,
        if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
      };
}

enum FoodStatus { ok, reaction, allergy }

extension FoodStatusX on FoodStatus {
  String get label => switch (this) {
        FoodStatus.ok => 'Tepki yok',
        FoodStatus.reaction => 'Tepki görüldü',
        FoodStatus.allergy => 'Alerji',
      };
}

/// Bir besinin tüm denemelerinin özeti.
class FoodSummary {
  final String key;
  final String name;
  final List<FoodTrial> trials; // yeniden eskiye
  final FoodStatus status;

  const FoodSummary({
    required this.key,
    required this.name,
    required this.trials,
    required this.status,
  });

  /// Alerji işaretli ama hiç denenmemiş besinde null.
  DateTime? get lastAt => trials.isEmpty ? null : trials.first.time;

  /// Kaç ayrı günde denendi ("elmanın 2. günü").
  int get days => {
        for (final t in trials) DateTime(t.time.year, t.time.month, t.time.day),
      }.length;
}

/// Denemeleri besine göre toplar; en son denenen başta.
/// [allergies]: alerji işaretli besin anahtarları (deneme olmasa da listelenir).
List<FoodSummary> summarizeFoods(
    List<FoodTrial> trials, Map<String, String> allergies) {
  final byKey = <String, List<FoodTrial>>{};
  for (final t in trials) {
    (byKey[t.key] ??= []).add(t);
  }
  final out = <FoodSummary>[];
  byKey.forEach((key, list) {
    list.sort((a, b) => b.time.compareTo(a.time));
    out.add(FoodSummary(
      key: key,
      name: list.first.food,
      trials: list,
      status: allergies.containsKey(key)
          ? FoodStatus.allergy
          : list.any((t) => t.hasReaction)
              ? FoodStatus.reaction
              : FoodStatus.ok,
    ));
  });
  out.sort((a, b) => b.lastAt!.compareTo(a.lastAt!));
  // Hiç denenmemiş ama alerji işaretli besinler sonda.
  allergies.forEach((key, name) {
    if (!byKey.containsKey(key)) {
      out.add(FoodSummary(
          key: key, name: name, trials: const [], status: FoodStatus.allergy));
    }
  });
  return out;
}

/// Temel listedeki besinlerden kaçı denendi (kurulum.md: "% ilerleme").
({int tried, int total}) commonFoodProgress(List<FoodSummary> foods) {
  final keys = {
    for (final f in foods)
      if (f.trials.isNotEmpty) f.key
  };
  final common = kCommonFoodList.map(foodKey).toSet();
  return (tried: common.intersection(keys).length, total: common.length);
}

/// Takvimde bir günün ek gıda denemeleri. [dayNo]: o besinin kaçıncı
/// farklı günü (kurulum.md: "elma tadımında 2. gün").
class FoodDayItem {
  final FoodTrial trial;
  final int dayNo;
  const FoodDayItem(this.trial, this.dayNo);
}

class FoodDay {
  final DateTime day;
  final List<FoodDayItem> items;
  const FoodDay(this.day, this.items);
}

/// Denemeleri güne göre gruplar; yeni gün önce, gün içinde saat sırası.
List<FoodDay> foodCalendar(List<FoodTrial> trials) {
  DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
  final sorted = [...trials]..sort((a, b) => a.time.compareTo(b.time));
  final seenDays = <String, Set<DateTime>>{};
  final byDay = <DateTime, List<FoodDayItem>>{};
  for (final t in sorted) {
    final d = dayOf(t.time);
    final days = seenDays.putIfAbsent(foodKey(t.food), () => {})..add(d);
    byDay.putIfAbsent(d, () => []).add(FoodDayItem(t, days.length));
  }
  final keys = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final k in keys) FoodDay(k, byDay[k]!)];
}
