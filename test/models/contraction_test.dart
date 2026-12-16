import 'package:bebek360/models/contraction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime(2027, 2, 1, 22, 0);
  DateTime at(int minutes, [int seconds = 0]) =>
      t0.add(Duration(minutes: minutes, seconds: seconds));

  /// [every] dakikada bir, [lasting] saniye süren [n] kasılma.
  ContractionLog regular(int n, int every, int lasting) {
    final log = ContractionLog();
    for (var i = 0; i < n; i++) {
      log.start(at(i * every));
      log.stop(at(i * every, lasting));
    }
    return log;
  }

  test('başla / bitir / geri al', () {
    final log = ContractionLog();
    expect(log.start(t0), isTrue);
    expect(log.isRunning, isTrue);
    expect(log.start(at(1)), isFalse);
    expect(log.stop(at(0, 45)), isTrue);
    expect(log.items.single.duration, const Duration(seconds: 45));
    expect(log.stop(at(2)), isFalse);
    log.undo();
    expect(log.isEmpty, isTrue);
  });

  test('aralık başlangıçtan başlangıca ölçülür', () {
    final log = regular(3, 7, 40);
    expect(log.intervalBefore(0), isNull);
    expect(log.intervalBefore(1), const Duration(minutes: 7));
  });

  test('son 1 saat özeti; süren kasılma sayılmaz', () {
    final log = regular(4, 10, 50)..start(at(40));
    final s = log.summary(at(40, 20));
    expect(s.count, 4);
    expect(s.avgDuration, const Duration(seconds: 50));
    expect(s.avgInterval, const Duration(minutes: 10));
    expect(s.meets511, isFalse);
  });

  test('1 saattir 5 dakikada bir, 1 dakika süren kasılmalar: 5-1-1', () {
    final log = regular(14, 5, 60); // 0..65. dakika
    expect(log.summary(at(66)).meets511, isTrue);
  });

  test('henüz 1 saat olmadıysa 5-1-1 değil', () {
    final log = regular(8, 5, 60); // 0..35. dakika
    expect(log.summary(at(36)).meets511, isFalse);
  });

  test('kısa kasılmalarla 5-1-1 değil', () {
    final log = regular(14, 5, 30);
    expect(log.summary(at(66)).meets511, isFalse);
  });

  test('seyrek kasılmalarla 5-1-1 değil', () {
    final log = regular(8, 9, 70);
    expect(log.summary(at(66)).meets511, isFalse);
  });

  test('pencere dışı kasılmalar özete girmez', () {
    final log = regular(3, 5, 60);
    expect(log.summary(at(200)).count, 0);
  });
}
