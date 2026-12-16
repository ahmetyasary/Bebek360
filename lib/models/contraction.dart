import 'package:cloud_firestore/cloud_firestore.dart';

import 'family.dart';

/// Kasılma zamanlayıcı.
///
/// Süre: kasılmanın başından sonuna. Aralık (sıklık): bir kasılmanın
/// başından sonrakinin başına.
///
/// "5-1-1" ölçüsü hastanelerin hasta bilgilendirmelerinde yaygın kullanılır
/// (ör. UC San Diego Health, Kaiser Permanente): kasılmalar en fazla 5 dakikada
/// bir gelir, yaklaşık 1 dakika sürer ve bu düzen en az 1 saattir devam eder →
/// hekimi/hastaneyi ara. İlk gebelik, riskli gebelik ya da önceki sezaryende
/// hekim farklı bir eşik söyleyebilir; uygulama yalnızca hatırlatır.
///
/// Sağlık Bakanlığı Doğum Öncesi Bakım Yönetim Rehberi (2018): su gelmesi,
/// vajinal kanama, bebek hareketlerinde azalma tehlike işaretidir (PDF s. 21);
/// 37+0 haftadan önceki doğum preterm sayılır, preterm eylem sevk nedenidir.
const String kContractionSource =
    'Hastane hasta rehberlerindeki 5-1-1 ölçüsü; Sağlık Bakanlığı Doğum Öncesi '
    'Bakım Yönetim Rehberi (2018)';

const Duration k511Interval = Duration(minutes: 5);
const Duration k511Duration = Duration(minutes: 1);
const Duration k511Window = Duration(hours: 1);

class Contraction {
  final DateTime start;
  final DateTime? end;
  const Contraction(this.start, [this.end]);

  bool get isRunning => end == null;
  Duration? get duration => end?.difference(start);

  Map<String, dynamic> toMap() => {
        'start': Timestamp.fromDate(start),
        'end': end == null ? null : Timestamp.fromDate(end!),
      };

  factory Contraction.fromMap(Map<String, dynamic> m) => Contraction(
        (m['start'] as Timestamp).toDate(),
        (m['end'] as Timestamp?)?.toDate(),
      );
}

/// Son 1 saatin özeti.
class ContractionSummary {
  final int count;
  final Duration? avgDuration;
  final Duration? avgInterval;

  /// 5-1-1 düzeni: en az 1 saattir, ortalama aralık ≤ 5 dk ve ortalama
  /// süre ≥ 1 dk.
  final bool meets511;

  const ContractionSummary({
    required this.count,
    this.avgDuration,
    this.avgInterval,
    this.meets511 = false,
  });
}

/// Bir oturumdaki kasılmalar (saf mantık; test edilebilir).
class ContractionLog {
  final List<Contraction> _items;
  ContractionLog([List<Contraction>? items]) : _items = [...?items];

  List<Contraction> get items => List.unmodifiable(_items);
  bool get isEmpty => _items.isEmpty;
  bool get isRunning => _items.isNotEmpty && _items.last.isRunning;
  Contraction? get current => isRunning ? _items.last : null;

  /// Kasılma başladı. Zaten sürüyorsa yok sayar.
  bool start(DateTime at) {
    if (isRunning) return false;
    _items.add(Contraction(at));
    return true;
  }

  /// Kasılma bitti.
  bool stop(DateTime at) {
    if (!isRunning) return false;
    _items[_items.length - 1] = Contraction(_items.last.start, at);
    return true;
  }

  /// Son kaydı siler (yanlış dokunuş).
  void undo() {
    if (_items.isNotEmpty) _items.removeLast();
  }

  /// [i]. kasılmanın bir öncekinin başından itibaren aralığı.
  Duration? intervalBefore(int i) =>
      i <= 0 ? null : _items[i].start.difference(_items[i - 1].start);

  ContractionSummary summary(DateTime now) {
    final from = now.subtract(k511Window);
    final idx = [
      for (var i = 0; i < _items.length; i++)
        if (!_items[i].start.isBefore(from) && !_items[i].isRunning) i,
    ];
    if (idx.isEmpty) return const ContractionSummary(count: 0);

    Duration avg(Iterable<Duration> ds) {
      final l = ds.toList();
      if (l.isEmpty) return Duration.zero;
      return Duration(
          microseconds:
              l.fold<int>(0, (a, d) => a + d.inMicroseconds) ~/ l.length);
    }

    final durations = idx.map((i) => _items[i].duration!);
    final intervals = [
      for (final i in idx)
        if (intervalBefore(i) != null) intervalBefore(i)!,
    ];
    final avgDuration = avg(durations);
    final avgInterval = intervals.isEmpty ? null : avg(intervals);

    // Düzen en az 1 saattir sürüyor mu: pencereden önce başlamış bir
    // kasılma olmalı ve pencerede o kadar sık kasılma olmalı.
    final spansHour = _items.first.start.compareTo(from) <= 0;
    final meets = spansHour &&
        avgInterval != null &&
        avgInterval <= k511Interval &&
        avgDuration >= k511Duration &&
        idx.length >= k511Window.inMinutes ~/ k511Interval.inMinutes;

    return ContractionSummary(
      count: idx.length,
      avgDuration: avgDuration,
      avgInterval: avgInterval,
      meets511: meets,
    );
  }
}

/// Firestore'daki oturum: `families/{f}/babies/{b}/contractions/{id}`.
/// Her kasılmada güncellenir; eş canlı izler, uygulama kapansa da kaybolmaz.
class ContractionSession {
  final String id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final List<Contraction> contractions;
  final ParentRole? createdByRole;

  const ContractionSession({
    required this.id,
    required this.startedAt,
    this.endedAt,
    required this.contractions,
    this.createdByRole,
  });

  bool get isActive => endedAt == null;

  factory ContractionSession.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    final role = d['createdByRole'] as String?;
    return ContractionSession(
      id: doc.id,
      startedAt: (d['startedAt'] as Timestamp).toDate(),
      endedAt: (d['endedAt'] as Timestamp?)?.toDate(),
      contractions: [
        for (final c in (d['contractions'] as List? ?? const []))
          Contraction.fromMap(Map<String, dynamic>.from(c as Map)),
      ],
      createdByRole: ParentRole.values.where((r) => r.name == role).firstOrNull,
    );
  }
}
