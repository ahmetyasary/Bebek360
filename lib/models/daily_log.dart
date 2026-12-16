import 'package:cloud_firestore/cloud_firestore.dart';

import 'diaper.dart';
import 'family.dart';
import 'feeding.dart';
import 'sleep.dart';

/// Doğum sonrası günlük: emzirme tarafları, akış satırları ve "Bugün" özeti.

ParentRole? roleFrom(Object? name) {
  for (final r in ParentRole.values) {
    if (r.name == name) return r;
  }
  return null;
}

enum BreastSide { sol, sag }

extension BreastSideX on BreastSide {
  String get label => this == BreastSide.sol ? 'Sol' : 'Sağ';
  BreastSide get other =>
      this == BreastSide.sol ? BreastSide.sag : BreastSide.sol;
}

/// Emzirmenin tek taraftaki dilimi. Taraf değişince yeni dilim açılır.
class FeedSegment {
  final BreastSide side;
  final DateTime start;
  final DateTime? end;

  const FeedSegment({required this.side, required this.start, this.end});

  Duration duration(DateTime now) => (end ?? now).difference(start);

  FeedSegment close(DateTime at) =>
      FeedSegment(side: side, start: start, end: end ?? at);

  Map<String, dynamic> toMap() => {
        'side': side.name,
        'start': Timestamp.fromDate(start),
        'end': end == null ? null : Timestamp.fromDate(end!),
      };

  static List<FeedSegment> listFrom(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final m in raw.whereType<Map>())
        FeedSegment(
          side: m['side'] == 'sag' ? BreastSide.sag : BreastSide.sol,
          start: (m['start'] as Timestamp).toDate(),
          end: (m['end'] as Timestamp?)?.toDate(),
        ),
    ];
  }
}

/// Açık dilimi kapatıp karşı tarafta yenisini açar.
List<FeedSegment> switchSide(List<FeedSegment> segments, DateTime at) {
  if (segments.isEmpty) return segments;
  final last = segments.last;
  return [
    ...segments.take(segments.length - 1),
    last.close(at),
    FeedSegment(side: last.side.other, start: at),
  ];
}

/// Tüm açık dilimleri kapatır.
List<FeedSegment> closeSegments(List<FeedSegment> segments, DateTime at) =>
    [for (final s in segments) s.close(at)];

/// "1 sa 35 dk", "14 dk", "45 sn".
String formatDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours;
  final m = d.inMinutes % 60;
  if (h > 0) return m == 0 ? '$h sa' : '$h sa $m dk';
  if (d.inMinutes > 0) return '$m dk';
  return '${d.inSeconds} sn';
}

/// Zamanlayıcı göstergesi: 08:42 ya da 1:08:42.
String formatClock(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final ms = '${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  return h > 0 ? '$h:$ms' : ms;
}

/// "az önce", "25 dk önce", "2 sa önce".
String formatAgo(Duration d) {
  if (d.inMinutes < 1) return 'az önce';
  if (d.inHours < 1) return '${d.inMinutes} dk önce';
  return '${d.inHours} sa önce';
}

extension DiaperTypeX on DiaperType {
  String get label => switch (this) {
        DiaperType.wet => 'Islak',
        DiaperType.dirty => 'Kirli',
        DiaperType.both => 'Islak + kirli',
      };
  bool get isWet => this != DiaperType.dirty;
  bool get isDirty => this != DiaperType.wet;
}

enum LogKind { feeding, diaper, sleep }

/// Akıştaki bir satır; üç kayıt türünü tek listede gösterir.
class LogEntry {
  final LogKind kind;
  final String id;
  final DateTime time;
  final ParentRole? by;
  final Feeding? feeding;
  final Diaper? diaper;
  final Sleep? sleep;

  const LogEntry._(this.kind, this.id, this.time, this.by,
      {this.feeding, this.diaper, this.sleep});

  factory LogEntry.feeding(Feeding f) =>
      LogEntry._(LogKind.feeding, f.id, f.startTime, f.createdByRole,
          feeding: f);
  factory LogEntry.diaper(Diaper d) =>
      LogEntry._(LogKind.diaper, d.id, d.time, d.createdByRole, diaper: d);
  factory LogEntry.sleep(Sleep s) =>
      LogEntry._(LogKind.sleep, s.id, s.startTime, s.createdByRole, sleep: s);

  bool get isActive =>
      (feeding?.isActive ?? false) || (sleep?.isActive ?? false);

  String get title => switch (kind) {
        LogKind.feeding => feeding!.type == FeedingType.breast
            ? 'Emzirme${feeding!.side == null ? '' : ' · ${_sides(feeding!)}'}'
            : feeding!.type == FeedingType.bottle
                ? 'Biberon${feeding!.amount == null ? '' : ' · ${feeding!.amount!.round()} ml'}'
                : 'Ek gıda',
        LogKind.diaper => 'Bez · ${diaper!.type.label}',
        LogKind.sleep => 'Uyku',
      };

  /// "09:30 · 14 dk", "10:05 – 11:40 · 1 sa 35 dk", "09:58".
  String detail(DateTime now, String Function(DateTime) hm) {
    switch (kind) {
      case LogKind.diaper:
        return hm(time);
      case LogKind.feeding:
        final f = feeding!;
        if (f.type != FeedingType.breast && f.segments.isEmpty) {
          return hm(time);
        }
        return f.isActive
            ? '${hm(time)} · sürüyor'
            : '${hm(time)} · ${formatDuration(f.duration(now))}';
      case LogKind.sleep:
        final s = sleep!;
        return s.isActive
            ? '${hm(time)} – sürüyor'
            : '${hm(time)} – ${hm(s.endTime!)} · ${formatDuration(s.duration(now))}';
    }
  }

  /// "Sol" ya da her iki taraf kullanıldıysa "Sol, Sağ" (kullanım sırasıyla).
  static String _sides(Feeding f) {
    final seen = <BreastSide>[];
    for (final s in f.segments) {
      if (!seen.contains(s.side)) seen.add(s.side);
    }
    return seen.map((s) => s.label).join(', ');
  }
}

/// Günlük ekranının verisi: son ~36 saatin kayıtları ve bugünün özeti.
class DayLog {
  final List<Feeding> feedings;
  final List<Diaper> diapers;
  final List<Sleep> sleeps;

  const DayLog({
    this.feedings = const [],
    this.diapers = const [],
    this.sleeps = const [],
  });

  static DateTime dayStart(DateTime now) =>
      DateTime(now.year, now.month, now.day);

  Feeding? get activeFeeding =>
      _latest(feedings.where((f) => f.isActive), (f) => f.startTime);
  Sleep? get activeSleep =>
      _latest(sleeps.where((s) => s.isActive), (s) => s.startTime);

  /// Son biten emzirme (zamanlayıcıdaki "Önceki: Sağ · 14 dk").
  Feeding? get previousBreastFeeding => _latest(
      feedings.where((f) => !f.isActive && f.type == FeedingType.breast),
      (f) => f.startTime);

  Feeding? get lastFeeding => _latest(feedings, (f) => f.startTime);

  /// Bugün başlayan ya da hâlâ süren kayıtlar, yeniden eskiye.
  List<LogEntry> entriesToday(DateTime now) {
    final from = dayStart(now);
    bool today(DateTime t, bool active) => active || !t.isBefore(from);
    final list = [
      for (final f in feedings)
        if (today(f.startTime, f.isActive)) LogEntry.feeding(f),
      for (final d in diapers)
        if (today(d.time, false)) LogEntry.diaper(d),
      for (final s in sleeps)
        if (today(s.startTime, s.isActive) ||
            (s.endTime != null && s.endTime!.isAfter(from)))
          LogEntry.sleep(s),
    ];
    list.sort((a, b) => b.time.compareTo(a.time));
    return list;
  }

  DaySummary summary(DateTime now) {
    final from = dayStart(now);
    final todayFeeds = feedings.where((f) => !f.startTime.isBefore(from));
    final todayDiapers = diapers.where((d) => !d.time.isBefore(from)).toList();

    var sleepTotal = Duration.zero;
    var longest = Duration.zero;
    for (final s in sleeps) {
      final end = s.endTime ?? now;
      if (!end.isAfter(from)) continue;
      // Gece yarısını geçen uykunun yalnız bugüne düşen kısmı sayılır.
      final start = s.startTime.isBefore(from) ? from : s.startTime;
      if (end.isAfter(start)) sleepTotal += end.difference(start);
      if (s.isActive) continue;
      final full = s.duration(now);
      if (full > longest) longest = full;
    }

    return DaySummary(
      feedCount: todayFeeds.length,
      lastFeedAt: lastFeeding?.startTime,
      diaperCount: todayDiapers.length,
      wet: todayDiapers.where((d) => d.type.isWet).length,
      dirty: todayDiapers.where((d) => d.type.isDirty).length,
      sleepTotal: sleepTotal,
      longestSleep: longest,
    );
  }

  static T? _latest<T>(Iterable<T> items, DateTime Function(T) at) {
    T? best;
    for (final i in items) {
      if (best == null || at(i).isAfter(at(best))) best = i;
    }
    return best;
  }
}

class DaySummary {
  final int feedCount;
  final DateTime? lastFeedAt;
  final int diaperCount;
  final int wet;
  final int dirty;
  final Duration sleepTotal;
  final Duration longestSleep;

  const DaySummary({
    required this.feedCount,
    required this.lastFeedAt,
    required this.diaperCount,
    required this.wet,
    required this.dirty,
    required this.sleepTotal,
    required this.longestSleep,
  });
}
