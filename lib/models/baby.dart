import '../data/row.dart';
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

  Baby({
    required this.id,
    required this.name,
    this.gender = BabyGender.unknown,
    this.status = BabyStatus.born,
    this.lastPeriodDate,
    this.dueDate,
    this.birthDate,
    this.photoUrl,
  })  : assert(status == BabyStatus.expected || birthDate != null,
            'Doğmuş bebeğin doğum tarihi olmalı'),
        assert(status == BabyStatus.born || dueDate != null,
            'Beklenen bebeğin tahmini doğum tarihi olmalı');

  /// Tablo: babies (family_id yazılırken eklenir). [photoUrl] Storage yoludur.
  Row toMap() => {
        'id': id,
        'name': name,
        'gender': gender.name,
        'status': status.name,
        'last_period_date': isoOrNull(lastPeriodDate),
        'due_date': isoOrNull(dueDate),
        'birth_date': isoOrNull(birthDate),
        'photo_path': photoUrl,
      };

  /// Eski kayıtlarda (yalnızca name + birthDate) gender/status yoktur:
  /// cinsiyet bilinmiyor, durum doğmuş kabul edilir.
  factory Baby.fromMap(Row map) {
    final birthDate = ts(map['birth_date']);
    final dueDate = ts(map['due_date']);
    final lastPeriod = ts(map['last_period_date']);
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
      photoUrl: map['photo_path'] as String?,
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
}
