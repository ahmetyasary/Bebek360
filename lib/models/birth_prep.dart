import 'package:cloud_firestore/cloud_firestore.dart';

import 'family.dart';

// Doğuma hazırlık: hastane çantası, doğum planı, doğum bilgileri.
//
// Hastane çantası tıbbi değil, pratik bir hazırlık listesidir; önerilen
// liste yalnızca başlangıçtır, aile düzenler. Hastanelerin istediği belgeler
// farklı olabilir: listede "hastaneye sor" notu var.

enum BagCategory { belgeler, anne, bebek, refakatci }

extension BagCategoryX on BagCategory {
  String get label => switch (this) {
        BagCategory.belgeler => 'Belgeler',
        BagCategory.anne => 'Anne için',
        BagCategory.bebek => 'Bebek için',
        BagCategory.refakatci => 'Refakatçi için',
      };
}

/// `families/{f}/babies/{b}/bagItems/{id}` — her madde ayrı belge, böylece
/// anne ve baba aynı anda işaretlese de birbirinin değişikliğini ezmez.
class BagItem {
  final String id;
  final String title;
  final BagCategory category;
  final bool checked;
  final ParentRole? checkedByRole;
  final int order;

  const BagItem({
    required this.id,
    required this.title,
    required this.category,
    this.checked = false,
    this.checkedByRole,
    this.order = 0,
  });

  factory BagItem.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return BagItem(
      id: doc.id,
      title: (d['title'] as String?) ?? '',
      category: BagCategory.values.firstWhere((c) => c.name == d['category'],
          orElse: () => BagCategory.anne),
      checked: (d['checked'] as bool?) ?? false,
      checkedByRole: ParentRole.values
          .where((r) => r.name == d['checkedByRole'])
          .firstOrNull,
      order: (d['order'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'title': title,
        'category': category.name,
        'checked': checked,
        'order': order,
      };
}

/// Önerilen başlangıç listesi (pratik öneri; tıbbi içerik değil).
const List<(BagCategory, String)> kSuggestedBagItems = [
  (BagCategory.belgeler, 'Kimlik kartları (anne ve eş)'),
  (BagCategory.belgeler, 'Gebelik takip kartı ve tahlil/ultrason sonuçları'),
  (BagCategory.belgeler, 'Hastanenin istediği diğer belgeler (önceden sor)'),
  (BagCategory.anne, 'Önden açılan gecelik veya pijama'),
  (BagCategory.anne, 'Emzirme sütyeni'),
  (BagCategory.anne, 'Lohusa pedi'),
  (BagCategory.anne, 'Rahat iç çamaşırı'),
  (BagCategory.anne, 'Terlik ve çorap'),
  (BagCategory.anne, 'Diş fırçası, şampuan, havlu'),
  (BagCategory.anne, 'Çıkışta giymek için rahat kıyafet'),
  (BagCategory.bebek, 'Zıbın ve body (birkaç takım)'),
  (BagCategory.bebek, 'Tulum veya çıkış kıyafeti'),
  (BagCategory.bebek, 'Şapka, patik, eldiven'),
  (BagCategory.bebek, 'Battaniye'),
  (BagCategory.bebek, 'Yenidoğan bezi ve ıslak mendil'),
  (BagCategory.bebek, 'Eve dönüş için araç koltuğu (ana kucağı)'),
  (BagCategory.refakatci, 'Telefon şarj aleti'),
  (BagCategory.refakatci, 'Atıştırmalık ve su'),
  (BagCategory.refakatci, 'Yedek kıyafet'),
];

/// Kategori sırasına, sonra eklenme sırasına göre.
List<BagItem> sortBagItems(Iterable<BagItem> items) => items.toList()
  ..sort((a, b) {
    final c = a.category.index.compareTo(b.category.index);
    return c != 0 ? c : a.order.compareTo(b.order);
  });

/// Doğum planı — `families/{f}/babies/{b}/plans/birth`.
/// Tercih notudur; tıbbi gerekliliğe göre hekim/ebe kararı önce gelir.
class BirthPlan {
  final String hospital;
  final String companion;
  final bool skinToSkin;
  final bool breastfeedEarly;
  final bool partnerCutsCord;
  final String notes;

  const BirthPlan({
    this.hospital = '',
    this.companion = '',
    this.skinToSkin = false,
    this.breastfeedEarly = false,
    this.partnerCutsCord = false,
    this.notes = '',
  });

  factory BirthPlan.fromMap(Map<String, dynamic>? d) => d == null
      ? const BirthPlan()
      : BirthPlan(
          hospital: (d['hospital'] as String?) ?? '',
          companion: (d['companion'] as String?) ?? '',
          skinToSkin: (d['skinToSkin'] as bool?) ?? false,
          breastfeedEarly: (d['breastfeedEarly'] as bool?) ?? false,
          partnerCutsCord: (d['partnerCutsCord'] as bool?) ?? false,
          notes: (d['notes'] as String?) ?? '',
        );

  Map<String, dynamic> toMap() => {
        'hospital': hospital.trim(),
        'companion': companion.trim(),
        'skinToSkin': skinToSkin,
        'breastfeedEarly': breastfeedEarly,
        'partnerCutsCord': partnerCutsCord,
        'notes': notes.trim(),
      };

  bool get isEmpty =>
      hospital.trim().isEmpty &&
      companion.trim().isEmpty &&
      !skinToSkin &&
      !breastfeedEarly &&
      !partnerCutsCord &&
      notes.trim().isEmpty;
}

enum DeliveryType { vajinal, sezaryen }

extension DeliveryTypeX on DeliveryType {
  String get label => this == DeliveryType.vajinal ? 'Normal' : 'Sezaryen';
}

/// Bebek belgesindeki `birth` alanı. Kilo/boy/baş çevresi ayrıca ilk
/// büyüme ölçümü olarak `growth` koleksiyonuna da yazılır.
class BirthInfo {
  final DeliveryType? deliveryType;
  final String place;
  final double? weightKg;
  final double? lengthCm;
  final double? headCm;

  const BirthInfo({
    this.deliveryType,
    this.place = '',
    this.weightKg,
    this.lengthCm,
    this.headCm,
  });

  Map<String, dynamic> toMap() => {
        'deliveryType': deliveryType?.name,
        'place': place.trim(),
        'weightKg': weightKg,
        'lengthCm': lengthCm,
        'headCm': headCm,
      };

  bool get hasMeasurements =>
      weightKg != null || lengthCm != null || headCm != null;
}

/// "3,250" / "3.25" / "3250" (gram) → kg. Boş ya da geçersizse null.
/// 100'den büyük değer gram kabul edilir.
double? parseWeightKg(String raw) {
  final v = double.tryParse(raw.trim().replaceAll(',', '.'));
  if (v == null || v <= 0) return null;
  final kg = v > 100 ? v / 1000 : v;
  return (kg >= 0.3 && kg <= 7) ? kg : null;
}

/// cm alanı: virgül ya da nokta; makul aralık dışındaysa null.
double? parseCm(String raw, {double min = 20, double max = 70}) {
  final v = double.tryParse(raw.trim().replaceAll(',', '.'));
  if (v == null || v < min || v > max) return null;
  return v;
}
