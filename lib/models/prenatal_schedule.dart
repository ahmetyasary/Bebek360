import 'pregnancy.dart';

/// Gebelik izlem ve tarama takvimi.
///
/// Kaynak: T.C. Sağlık Bakanlığı Halk Sağlığı Genel Müdürlüğü,
/// "Doğum Öncesi Bakım Yönetim Rehberi", Ankara 2018.
/// (WHO kopyası: platform.who.int ... TUR-MN-21-01-GUIDELINE-2018-tur-
/// Antenatal-Care-Management-Guidelines.pdf — PDF s. 10, 23, 27, 31 izlemler;
/// s. 18 tarama testleri.)
///
/// Rehber, düşük riskli gebelikte en az 4 izlem önerir; riskli gebelikte
/// izlem sayısı hekim tarafından artırılır. Uygulama yalnızca hatırlatır,
/// tıbbi karar vermez.
const String kPrenatalScheduleSource =
    'T.C. Sağlık Bakanlığı, Doğum Öncesi Bakım Yönetim Rehberi (2018)';

enum PrenatalItemKind { visit, test }

class PrenatalItem {
  final String id;
  final PrenatalItemKind kind;
  final String title;

  /// Rehberdeki hafta aralığı (dahil). [startWeek] 0 = gebeliğin başı.
  final int startWeek;
  final int endWeek;

  /// Kısa açıklama (rehberdeki ifadeye sadık).
  final String note;

  const PrenatalItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.startWeek,
    required this.endWeek,
    required this.note,
  });

  /// "18–24. hafta" / "İlk 14 hafta"
  String get weekLabel =>
      startWeek == 0 ? 'İlk $endWeek hafta' : '$startWeek–$endWeek. hafta';

  /// Aralığın ilk günü (SAT'tan gün olarak).
  int get startDay => startWeek * 7;

  /// Aralığın son günü (bitiş haftası dahil: 24. hafta → 24+6).
  int get endDay => endWeek * 7 + 6;

  /// TDT'ye göre takvim tarihleri.
  DateTime startDate(DateTime dueDate) => _fromLmp(dueDate, startDay);
  DateTime endDate(DateTime dueDate) => _fromLmp(dueDate, endDay);

  static DateTime _fromLmp(DateTime dueDate, int days) {
    final lmp = lastPeriodFromDueDate(dueDate);
    return DateTime(lmp.year, lmp.month, lmp.day + days);
  }

  bool isActive(GestationalAge ga) =>
      ga.totalDays >= startDay && ga.totalDays <= endDay;
  bool isPast(GestationalAge ga) => ga.totalDays > endDay;
}

/// Rehberdeki izlemler ve gebelik haftasına bağlı tarama testleri.
const List<PrenatalItem> kPrenatalSchedule = [
  PrenatalItem(
    id: 'visit1',
    kind: PrenatalItemKind.visit,
    title: '1. gebelik kontrolü',
    startWeek: 0,
    endWeek: 14,
    note: 'İlk izlem gebeliğin ilk 14 haftası içinde yapılır.',
  ),
  PrenatalItem(
    id: 'nt',
    kind: PrenatalItemKind.test,
    title: 'Ense saydamlığı ve kombine test',
    startWeek: 11,
    endWeek: 14,
    note: 'Ultrasonografi ile ense saydamlığı ve kombine test.',
  ),
  PrenatalItem(
    id: 'triple',
    kind: PrenatalItemKind.test,
    title: 'Üçlü / dörtlü test',
    startWeek: 16,
    endWeek: 20,
    note: 'Kombine test yapılmamışsa. Aynı dönemde maternal serum AFP.',
  ),
  PrenatalItem(
    id: 'visit2',
    kind: PrenatalItemKind.visit,
    title: '2. gebelik kontrolü',
    startWeek: 18,
    endWeek: 24,
    note: 'İkinci izlem 18–24. haftalar arasında yapılır.',
  ),
  PrenatalItem(
    id: 'anomaly',
    kind: PrenatalItemKind.test,
    title: 'Ayrıntılı ultrason (anomali taraması)',
    startWeek: 18,
    endWeek: 22,
    note: 'Ultrasonografi ile fetal anomali taraması.',
  ),
  PrenatalItem(
    id: 'visit3',
    kind: PrenatalItemKind.visit,
    title: '3. gebelik kontrolü',
    startWeek: 24,
    endWeek: 28,
    note: 'Üçüncü izlem 24–28. haftalar arasında yapılır.',
  ),
  PrenatalItem(
    id: 'ogtt',
    kind: PrenatalItemKind.test,
    title: 'Şeker yükleme testi (75 g OGTT)',
    startWeek: 24,
    endWeek: 28,
    note: 'İlk kontroldeki şeker taraması negatifse bu dönemde tekrarlanır.',
  ),
  PrenatalItem(
    id: 'visit4',
    kind: PrenatalItemKind.visit,
    title: '4. gebelik kontrolü',
    startWeek: 36,
    endWeek: 38,
    note: 'Dördüncü izlem 36–38. haftalar arasında yapılır.',
  ),
];

/// Şu an dönemi açık olanlar + sıradaki ilk öğe (kart için).
/// Geçmişte kalanlar dahil edilmez.
List<PrenatalItem> upcomingPrenatal(GestationalAge ga, {int limit = 2}) {
  final open = kPrenatalSchedule.where((i) => !i.isPast(ga)).toList()
    ..sort((a, b) {
      // Önce şu an aktif olanlar, sonra başlangıca göre.
      final aa = a.isActive(ga) ? 0 : 1, bb = b.isActive(ga) ? 0 : 1;
      if (aa != bb) return aa - bb;
      return a.startDay.compareTo(b.startDay);
    });
  return open.take(limit).toList();
}
