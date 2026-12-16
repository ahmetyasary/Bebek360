import 'package:bebek360/models/daily_log.dart';
import 'package:bebek360/models/diaper.dart';
import 'package:bebek360/models/feeding.dart';
import 'package:bebek360/models/log_stats.dart';
import 'package:bebek360/models/sleep.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 16, 9, 30);
  DateTime t(int day, int h, [int m = 0]) => DateTime(2026, 12, day, h, m);

  final log = DayLog(
    feedings: [
      Feeding(
          id: 'f1', babyId: 'b', startTime: t(15, 8), type: FeedingType.breast),
      Feeding(
          id: 'f2',
          babyId: 'b',
          startTime: t(15, 12),
          type: FeedingType.bottle,
          amount: 90),
      Feeding(
          id: 'f3',
          babyId: 'b',
          startTime: t(16, 6),
          type: FeedingType.bottle,
          amount: 60.4),
    ],
    diapers: [
      Diaper(id: 'd1', babyId: 'b', time: t(15, 9), type: DiaperType.wet),
      Diaper(id: 'd2', babyId: 'b', time: t(15, 13), type: DiaperType.both),
    ],
    sleeps: [
      // 15'i 22:00 → 16'sı 02:00: 2 sa + 2 sa.
      Sleep(id: 's1', babyId: 'b', startTime: t(15, 22), endTime: t(16, 2)),
      // Sürüyor: 08:30 → şimdi (09:30) = 1 sa.
      Sleep(id: 's2', babyId: 'b', startTime: t(16, 8, 30)),
    ],
  );

  test('günlük toplamlar, eskiden yeniye', () {
    final s = dailyStats(log, now, 3);
    expect(s.map((x) => x.day), [t(14, 0), t(15, 0), t(16, 0)]);
    expect(s[1].feeds, 2);
    expect(s[1].breastFeeds, 1);
    expect(s[1].bottleMl, 90);
    expect(s[1].diapers, 2);
    expect(s[1].wet, 2);
    expect(s[1].dirty, 1);
    expect(s[2].bottleMl, 60);
    expect(s[0].feeds, 0);
  });

  test('uyku gece yarısında bölünür, süren uyku şimdiye kadar', () {
    final s = dailyStats(log, now, 2);
    expect(s[0].sleep, const Duration(hours: 2));
    expect(s[1].sleep, const Duration(hours: 3));
  });

  test('doğumdan önceki günler atlanır', () {
    final s = dailyStats(log, now, 7, birth: DateTime(2026, 12, 15, 4));
    expect(s.map((x) => x.day), [t(15, 0), t(16, 0)]);
  });

  test('ortalama yalnız tamamlanmış günler', () {
    final avg = dailyAverage(dailyStats(log, now, 2))!;
    expect(avg.feeds, 2);
    expect(avg.diapers, 2);
    expect(avg.sleep, const Duration(hours: 2));
    expect(dailyAverage(dailyStats(log, now, 1)), isNull);
  });
}
