import 'daily_log.dart';
import 'feeding.dart';

/// Bir takvim gününün toplamları (İstatistik ekranı).
class DayStats {
  final DateTime day;
  final int feeds;
  final int breastFeeds;
  final int bottleMl;
  final int diapers;
  final int wet;
  final int dirty;
  final Duration sleep;

  const DayStats({
    required this.day,
    this.feeds = 0,
    this.breastFeeds = 0,
    this.bottleMl = 0,
    this.diapers = 0,
    this.wet = 0,
    this.dirty = 0,
    this.sleep = Duration.zero,
  });
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// Son [days] günün (bugün dahil, eskiden yeniye) günlük toplamları.
/// [birth] verilirse doğumdan önceki günler atlanır. Gece yarısını geçen
/// uyku iki güne bölünür; süren uyku [now]'a kadar sayılır.
List<DayStats> dailyStats(DayLog log, DateTime now, int days,
    {DateTime? birth}) {
  final today = _day(now);
  var first = DateTime(today.year, today.month, today.day - (days - 1));
  if (birth != null && _day(birth).isAfter(first)) first = _day(birth);

  final out = <DayStats>[];
  for (var d = first;
      !d.isAfter(today);
      d = DateTime(d.year, d.month, d.day + 1)) {
    final next = DateTime(d.year, d.month, d.day + 1);
    bool inDay(DateTime t) => !t.isBefore(d) && t.isBefore(next);

    final feeds = log.feedings.where((f) => inDay(f.startTime)).toList();
    final diapers = log.diapers.where((x) => inDay(x.time)).toList();

    var sleep = Duration.zero;
    for (final s in log.sleeps) {
      final end = s.endTime ?? now;
      final from = s.startTime.isAfter(d) ? s.startTime : d;
      final to = end.isBefore(next) ? end : next;
      if (to.isAfter(from)) sleep += to.difference(from);
    }

    out.add(DayStats(
      day: d,
      feeds: feeds.length,
      breastFeeds: feeds.where((f) => f.type == FeedingType.breast).length,
      bottleMl: feeds
          .where((f) => f.type == FeedingType.bottle)
          .fold<double>(0, (a, f) => a + (f.amount ?? 0))
          .round(),
      diapers: diapers.length,
      wet: diapers.where((x) => x.type.isWet).length,
      dirty: diapers.where((x) => x.type.isDirty).length,
      sleep: sleep,
    ));
  }
  return out;
}

/// Tamamlanmış günlerin ortalaması (bugün yarım olduğu için hariç).
/// Tamamlanmış gün yoksa null.
({double feeds, double diapers, Duration sleep})? dailyAverage(
    List<DayStats> stats) {
  final full = stats.length <= 1
      ? const <DayStats>[]
      : stats.sublist(0, stats.length - 1);
  if (full.isEmpty) return null;
  final n = full.length;
  return (
    feeds: full.fold<int>(0, (a, s) => a + s.feeds) / n,
    diapers: full.fold<int>(0, (a, s) => a + s.diapers) / n,
    sleep: Duration(
        minutes: full.fold<int>(0, (a, s) => a + s.sleep.inMinutes) ~/ n),
  );
}
