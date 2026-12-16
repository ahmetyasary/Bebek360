import 'package:bebek360/models/kick_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime(2026, 12, 16, 20, 14);
  DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

  test('ilk dokunuş sayımı başlatır', () {
    final c = KickCounter();
    expect(c.isStarted, isFalse);
    expect(c.elapsed(at(5)), Duration.zero);
    c.kick(t0);
    expect(c.startedAt, t0);
    expect(c.elapsed(at(5)), const Duration(minutes: 5));
  });

  test('10. hareketten sonra sayım durur ve süre sabitlenir', () {
    final c = KickCounter();
    for (var i = 0; i < 10; i++) {
      expect(c.kick(at(i * 3)), isTrue);
    }
    expect(c.isComplete, isTrue);
    expect(c.kick(at(40)), isFalse);
    expect(c.count, 10);
    expect(c.elapsed(at(90)), const Duration(minutes: 27));
    expect(c.isOverdue(at(200)), isFalse);
  });

  test('2 saatte 10 hareket yoksa gecikme uyarısı', () {
    final c = KickCounter()
      ..kick(t0)
      ..kick(at(30));
    expect(c.isOverdue(at(119)), isFalse);
    expect(c.isOverdue(at(120)), isTrue);
  });

  test('geri al ve sıfırla', () {
    final c = KickCounter()
      ..kick(t0)
      ..kick(at(1));
    c.undo();
    expect(c.count, 1);
    c.reset();
    expect(c.isStarted, isFalse);
  });

  test('oturuma dönüşüm', () {
    final c = KickCounter();
    for (var i = 0; i < 10; i++) {
      c.kick(at(i * 4));
    }
    final s = c.toSession();
    expect(s.count, 10);
    expect(s.duration, const Duration(minutes: 36));
    expect(s.reachedTarget, isTrue);
    expect(s.toMap()['count'], 10);
  });
}
