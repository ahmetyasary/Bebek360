import '../data/row.dart';
import 'daily_log.dart';
import 'family.dart';

enum FeedingType { breast, bottle, food }

/// Tablo: feedings
class Feeding {
  final String id;
  final String babyId;
  final DateTime startTime;
  final DateTime? endTime;
  final FeedingType type;
  final double? amount;
  final String? note;

  /// Emzirmede taraf dilimleri (sırayla). Biberonda boş.
  final List<FeedSegment> segments;

  /// Kaydı giren (Anne/Baba).
  final ParentRole? createdByRole;

  const Feeding({
    required this.id,
    required this.babyId,
    required this.startTime,
    this.endTime,
    required this.type,
    this.amount,
    this.note,
    this.segments = const [],
    this.createdByRole,
  });

  bool get isActive => endTime == null;

  /// Emzirmede şu anki (ya da son) taraf.
  BreastSide? get side => segments.isEmpty ? null : segments.last.side;

  /// Toplam süre; sürüyorsa [now]'a kadar.
  Duration duration(DateTime now) {
    if (segments.isNotEmpty) {
      return segments.fold(Duration.zero, (a, s) => a + s.duration(now));
    }
    return (endTime ?? now).difference(startTime);
  }

  factory Feeding.fromMap(Row m) => Feeding(
        id: m['id'] as String,
        babyId: m['baby_id'] as String,
        startTime: tsReq(m['start_time']),
        endTime: ts(m['end_time']),
        type: enumByName(FeedingType.values, m['type'], FeedingType.breast),
        amount: dbl(m['amount']),
        note: m['note'] as String?,
        segments: FeedSegment.listFrom(m['segments']),
        createdByRole: roleFrom(m['created_by_role']),
      );

  Row toMap() => {
        'id': id,
        'baby_id': babyId,
        'start_time': iso(startTime),
        'end_time': isoOrNull(endTime),
        'type': type.name,
        'amount': amount,
        'note': note,
        'segments': [for (final s in segments) s.toMap()],
      };
}
