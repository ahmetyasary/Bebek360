import 'package:bebek360/models/daily_log.dart';
import 'package:bebek360/models/diaper.dart';
import 'package:bebek360/models/family.dart';
import 'package:bebek360/models/feeding.dart';
import 'package:bebek360/models/sleep.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2027, 2, 20, 14, 0);
  DateTime t(int h, [int m = 0, int day = 20]) => DateTime(2027, 2, day, h, m);

  Feeding breast(String id, DateTime start, List<FeedSegment> segs,
          {DateTime? end, ParentRole? by}) =>
      Feeding(
        id: id,
        babyId: 'b',
        startTime: start,
        endTime: end,
        type: FeedingType.breast,
        segments: segs,
        createdByRole: by,
      );

  test('taraf değiştirme dilimi kapatıp karşı tarafı açar', () {
    final segs = [FeedSegment(side: BreastSide.sol, start: t(13, 50))];
    final switched = switchSide(segs, t(13, 58));
    expect(switched, hasLength(2));
    expect(switched[0].end, t(13, 58));
    expect(switched[1].side, BreastSide.sag);
    expect(switched[1].end, isNull);

    final f = breast('1', t(13, 50), switched);
    expect(f.side, BreastSide.sag);
    expect(f.duration(now), const Duration(minutes: 10));

    final closed = closeSegments(switched, t(14));
    expect(closed.every((s) => s.end != null), isTrue);
  });

  test('özet: bugünkü sayılar, ıslak/kirli, gece yarısını geçen uyku', () {
    final log = DayLog(
      feedings: [
        breast('dün', t(23, 0, 19), [], end: t(23, 20, 19)),
        breast(
            '1',
            t(9, 30),
            [
              FeedSegment(side: BreastSide.sag, start: t(9, 30), end: t(9, 44)),
            ],
            end: t(9, 44)),
        breast('2', t(13, 50), [
          FeedSegment(side: BreastSide.sol, start: t(13, 50)),
        ]),
      ],
      diapers: [
        Diaper(id: 'a', babyId: 'b', time: t(8), type: DiaperType.wet),
        Diaper(id: 'c', babyId: 'b', time: t(10), type: DiaperType.both),
        Diaper(
            id: 'd', babyId: 'b', time: t(22, 0, 19), type: DiaperType.dirty),
      ],
      sleeps: [
        // 22:00 dün – 02:00 bugün: bugüne 2 saat düşer, uzunluğu 4 saat.
        Sleep(id: 's1', babyId: 'b', startTime: t(22, 0, 19), endTime: t(2)),
        Sleep(id: 's2', babyId: 'b', startTime: t(10, 5), endTime: t(11, 40)),
      ],
    );
    final s = log.summary(now);
    expect(s.feedCount, 2);
    expect(s.lastFeedAt, t(13, 50));
    expect(s.diaperCount, 2);
    expect(s.wet, 2);
    expect(s.dirty, 1);
    expect(s.sleepTotal, const Duration(hours: 3, minutes: 35));
    expect(s.longestSleep, const Duration(hours: 4));

    expect(log.activeFeeding?.id, '2');
    expect(log.previousBreastFeeding?.id, '1');
    expect(log.activeSleep, isNull);
  });

  test('akış: bugünkü ve süren kayıtlar, yeniden eskiye', () {
    final log = DayLog(
      feedings: [
        breast('eski', t(20, 0, 19), [], end: t(20, 10, 19)),
      ],
      diapers: [
        Diaper(id: 'a', babyId: 'b', time: t(9, 58), type: DiaperType.wet),
      ],
      sleeps: [
        Sleep(id: 'gece', babyId: 'b', startTime: t(23, 0, 19), endTime: t(1)),
        Sleep(id: 'şimdi', babyId: 'b', startTime: t(13)),
      ],
    );
    final entries = log.entriesToday(now);
    expect(entries.map((e) => e.id), ['şimdi', 'a', 'gece']);
    expect(entries.first.isActive, isTrue);
    expect(entries[1].title, 'Bez · Islak');
  });

  test('akış başlığı: iki taraf ve biberon miktarı', () {
    final f = breast(
        '1',
        t(9),
        [
          FeedSegment(side: BreastSide.sol, start: t(9), end: t(9, 10)),
          FeedSegment(side: BreastSide.sag, start: t(9, 10), end: t(9, 18)),
        ],
        end: t(9, 18));
    final e = LogEntry.feeding(f);
    expect(e.title, 'Emzirme · Sol, Sağ');
    String hm(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    expect(e.detail(now, hm), '09:00 · 18 dk');

    final b = Feeding(
        id: 'x',
        babyId: 'b',
        startTime: t(11),
        type: FeedingType.bottle,
        endTime: t(11),
        amount: 90);
    expect(LogEntry.feeding(b).title, 'Biberon · 90 ml');
  });

  test('süre biçimleri', () {
    expect(formatDuration(const Duration(minutes: 95)), '1 sa 35 dk');
    expect(formatDuration(const Duration(hours: 13)), '13 sa');
    expect(formatDuration(const Duration(seconds: 40)), '40 sn');
    expect(formatClock(const Duration(minutes: 8, seconds: 42)), '08:42');
    expect(formatClock(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03');
    expect(formatAgo(const Duration(minutes: 70)), '1 sa önce');
  });

  test('roleFrom bilinmeyen değerde null döner', () {
    expect(roleFrom('baba'), ParentRole.baba);
    expect(roleFrom(null), isNull);
    expect(roleFrom('x'), isNull);
  });
}
