import 'package:cloud_firestore/cloud_firestore.dart';
import 'feeding.dart';
import 'diaper.dart';
import 'sleep.dart';
import 'growth.dart';
import 'moment.dart';
import 'vaccine.dart';
import 'allergy.dart';
import 'pregnancy.dart';
import '../theme/baby_palette.dart';

/// Bebeğin cinsiyeti. [unknown]: henüz bilinmiyor ya da aile sürpriz istiyor.
enum BabyGender { unknown, girl, boy }

extension BabyGenderX on BabyGender {
  String get label {
    switch (this) {
      case BabyGender.unknown:
        return 'Sürpriz / Bilinmiyor';
      case BabyGender.girl:
        return 'Kız';
      case BabyGender.boy:
        return 'Erkek';
    }
  }

  /// Cinsiyete karşılık gelen renk teması (CLAUDE.md > Tasarım dili).
  BabyTheme get theme {
    switch (this) {
      case BabyGender.unknown:
        return BabyTheme.notr;
      case BabyGender.girl:
        return BabyTheme.kiz;
      case BabyGender.boy:
        return BabyTheme.erkek;
    }
  }
}

/// [expected]: gebelik sürüyor; [born]: doğum sonrası mod.
enum BabyStatus { expected, born }

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((v) => v.name == name, orElse: () => fallback);

DateTime? _toDate(Object? v) => v is Timestamp ? v.toDate() : null;

class Baby {
  final String id;

  /// Beklenen bebekte boş olabilir (isim henüz seçilmemiş).
  final String name;
  final BabyGender gender;
  final BabyStatus status;

  /// Son adet tarihi (SAT). İsteğe bağlı; [dueDate] varsa ondan türetilir.
  final DateTime? lastPeriodDate;

  /// Tahmini doğum tarihi (TDT). Gebelik hesaplarının kaynağı.
  final DateTime? dueDate;

  /// Gerçek doğum tarihi; yalnızca [BabyStatus.born] iken dolu.
  final DateTime? birthDate;
  final String? photoUrl;
  final List<Feeding> feedings;
  final List<Diaper> diapers;
  final List<Sleep> sleeps;
  final List<Growth> growthMeasurements;
  final List<Moment> moments;
  final List<Vaccine> vaccines;
  final List<Allergy> allergies;

  Baby({
    required this.id,
    required this.name,
    this.gender = BabyGender.unknown,
    this.status = BabyStatus.born,
    this.lastPeriodDate,
    this.dueDate,
    this.birthDate,
    this.photoUrl,
    this.feedings = const [],
    this.diapers = const [],
    this.sleeps = const [],
    this.growthMeasurements = const [],
    this.moments = const [],
    this.vaccines = const [],
    this.allergies = const [],
  })  : assert(status == BabyStatus.expected || birthDate != null,
            'Doğmuş bebeğin doğum tarihi olmalı'),
        assert(status == BabyStatus.born || dueDate != null,
            'Beklenen bebeğin tahmini doğum tarihi olmalı');

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'gender': gender.name,
      'status': status.name,
      'lastPeriodDate':
          lastPeriodDate == null ? null : Timestamp.fromDate(lastPeriodDate!),
      'dueDate': dueDate == null ? null : Timestamp.fromDate(dueDate!),
      'birthDate': birthDate == null ? null : Timestamp.fromDate(birthDate!),
      'photoUrl': photoUrl,
    };
  }

  /// Eski kayıtlarda (yalnızca name + birthDate) gender/status yoktur:
  /// cinsiyet bilinmiyor, durum doğmuş kabul edilir.
  factory Baby.fromMap(Map<String, dynamic> map) {
    final birthDate = _toDate(map['birthDate']);
    final dueDate = _toDate(map['dueDate']);
    final lastPeriod = _toDate(map['lastPeriodDate']);
    var status = _enumByName(BabyStatus.values, map['status'],
        birthDate != null ? BabyStatus.born : BabyStatus.expected);
    // Tutarsız veri koruması: doğum tarihi yoksa doğmuş sayılamaz.
    if (status == BabyStatus.born && birthDate == null) {
      status = BabyStatus.expected;
    }
    return Baby(
      id: map['id'] as String,
      name: (map['name'] as String?) ?? '',
      gender: _enumByName(BabyGender.values, map['gender'], BabyGender.unknown),
      status: status,
      lastPeriodDate: lastPeriod,
      // TDT yoksa SAT'tan türet; ikisi de yoksa (bozuk kayıt) bugünü koy ki
      // uygulama çökmesin — kullanıcı düzenleme ekranında düzeltir.
      dueDate: dueDate ??
          (lastPeriod != null
              ? dueDateFromLastPeriod(lastPeriod)
              : (status == BabyStatus.expected ? DateTime.now() : null)),
      birthDate: birthDate,
      photoUrl: map['photoUrl'] as String?,
    );
  }

  Baby copyWith({
    String? id,
    String? name,
    BabyGender? gender,
    BabyStatus? status,
    DateTime? lastPeriodDate,
    DateTime? dueDate,
    DateTime? birthDate,
    String? photoUrl,
    List<Feeding>? feedings,
    List<Diaper>? diapers,
    List<Sleep>? sleeps,
    List<Growth>? growthMeasurements,
    List<Moment>? moments,
    List<Vaccine>? vaccines,
    List<Allergy>? allergies,
  }) {
    return Baby(
      id: id ?? this.id,
      name: name ?? this.name,
      gender: gender ?? this.gender,
      status: status ?? this.status,
      lastPeriodDate: lastPeriodDate ?? this.lastPeriodDate,
      dueDate: dueDate ?? this.dueDate,
      birthDate: birthDate ?? this.birthDate,
      photoUrl: photoUrl ?? this.photoUrl,
      feedings: feedings ?? this.feedings,
      diapers: diapers ?? this.diapers,
      sleeps: sleeps ?? this.sleeps,
      growthMeasurements: growthMeasurements ?? this.growthMeasurements,
      moments: moments ?? this.moments,
      vaccines: vaccines ?? this.vaccines,
      allergies: allergies ?? this.allergies,
    );
  }

  bool get isExpected => status == BabyStatus.expected;
  bool get isBorn => status == BabyStatus.born;

  /// Gebelik yaşı (yalnızca beklenen bebek ve TDT varsa).
  GestationalAge? gestationalAge({DateTime? on}) =>
      isExpected && dueDate != null
          ? GestationalAge.fromDueDate(dueDate!, on: on)
          : null;

  /// TDT'ye kalan gün (geçtiyse negatif).
  int? daysUntilDue({DateTime? on}) =>
      dueDate == null ? null : daysBetween(on ?? DateTime.now(), dueDate!);

  /// Doğumdan bu yana geçen gün.
  int? ageInDays({DateTime? on}) =>
      birthDate == null ? null : daysBetween(birthDate!, on ?? DateTime.now());

  /// Ekranlarda gösterilecek ad: isim yoksa "Bebek".
  String get displayName => name.trim().isEmpty ? 'Bebek' : name;

  Feeding? get lastFeeding => feedings.isNotEmpty ? feedings.last : null;
  Diaper? get lastDiaper => diapers.isNotEmpty ? diapers.last : null;
  Sleep? get lastSleep => sleeps.isNotEmpty ? sleeps.last : null;
  List<Allergy> get activeAllergies =>
      allergies.where((a) => a.isActive).toList();
  List<Allergy> get severeAllergies => allergies
      .where((a) => a.severity == AllergySeverity.severe && a.isActive)
      .toList();
}
