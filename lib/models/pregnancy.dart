/// Gebelik tarih hesapları (saf Dart, Flutter/Firebase bağımlılığı yok).
///
/// Alan bilgisi (WHO / ACOG, T.C. Sağlık Bakanlığı Doğum Öncesi Bakım Rehberi):
/// - Gebelik yaşı son adet tarihinin (SAT) ilk gününden sayılır.
/// - Tahmini doğum tarihi (TDT) = SAT + 280 gün (40 hafta, Naegele kuralı).
///   Ultrason ile düzeltilmiş TDT varsa o esas alınır; SAT = TDT − 280 gün.
/// - Trimesterler: 1. = 0+0 – 13+6, 2. = 14+0 – 27+6, 3. = 28+0 ve sonrası.
/// - Miadında doğum: 37+0 – 41+6 hafta.
library;

/// Ortalama gebelik süresi (SAT'tan itibaren).
const int kPregnancyDays = 280;

/// Bir tarihin saat bilgisini atar (yerel gece yarısı).
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// İki tarih arasındaki takvim günü farkı (b − a). UTC üzerinden hesaplanır
/// ki yaz saati geçişindeki 23/25 saatlik günler sonucu bozmasın.
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

/// SAT'tan tahmini doğum tarihi (taşan günleri DateTime kendisi normalize eder).
DateTime dueDateFromLastPeriod(DateTime lastPeriod) => DateTime(
    lastPeriod.year, lastPeriod.month, lastPeriod.day + kPregnancyDays);

/// Tahmini doğum tarihinden SAT (geriye hesap).
DateTime lastPeriodFromDueDate(DateTime dueDate) =>
    DateTime(dueDate.year, dueDate.month, dueDate.day - kPregnancyDays);

/// "24 hafta 3 gün" gibi gebelik yaşı.
class GestationalAge implements Comparable<GestationalAge> {
  /// SAT'tan bu yana geçen toplam gün.
  final int totalDays;

  const GestationalAge(this.totalDays);

  /// [dueDate]'e göre [on] günündeki gebelik yaşı.
  factory GestationalAge.fromDueDate(DateTime dueDate, {DateTime? on}) =>
      GestationalAge(
          daysBetween(lastPeriodFromDueDate(dueDate), on ?? DateTime.now()));

  int get weeks => totalDays ~/ 7;
  int get days => totalDays % 7;

  /// 1, 2 veya 3. Gebelik başlamadıysa (negatif) 1 döner.
  int get trimester {
    if (weeks >= 28) return 3;
    if (weeks >= 14) return 2;
    return 1;
  }

  /// 37+0 – 41+6 arası.
  bool get isTerm => weeks >= 37 && weeks < 42;

  /// 42+0 ve sonrası.
  bool get isPostTerm => weeks >= 42;

  /// Halka göstergesi için 0.0 – 1.0 arası ilerleme (40 haftaya göre).
  double get progress => (totalDays / kPregnancyDays).clamp(0.0, 1.0);

  /// Kısa gösterim: "24+3".
  String get short => '$weeks+$days';

  @override
  int compareTo(GestationalAge other) => totalDays.compareTo(other.totalDays);

  @override
  bool operator ==(Object other) =>
      other is GestationalAge && other.totalDays == totalDays;

  @override
  int get hashCode => totalDays.hashCode;

  @override
  String toString() => 'GestationalAge($short)';
}
