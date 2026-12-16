import 'package:cloud_firestore/cloud_firestore.dart';

import 'daily_log.dart';
import 'family.dart';

enum FeedingType { breast, bottle, food }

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

  /// Kaydı giren (Anne/Baba); eski kayıtlarda yok.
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

  factory Feeding.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Feeding(
      id: doc.id,
      babyId: data['babyId'] as String,
      startTime: (data['startTime'] as Timestamp).toDate(),
      endTime: (data['endTime'] as Timestamp?)?.toDate(),
      type: FeedingType.values.firstWhere(
        (e) => e.toString() == data['type'] as String,
      ),
      amount: (data['amount'] as num?)?.toDouble(),
      note: data['note'] as String?,
      segments: FeedSegment.listFrom(data['segments']),
      createdByRole: roleFrom(data['createdByRole']),
    );
  }

  factory Feeding.fromMap(Map<String, dynamic> map) {
    return Feeding(
      id: map['id'] as String,
      babyId: map['babyId'] as String,
      startTime: (map['startTime'] as Timestamp).toDate(),
      endTime: (map['endTime'] as Timestamp?)?.toDate(),
      type: FeedingType.values.firstWhere(
        (e) => e.toString() == map['type'] as String,
      ),
      amount: (map['amount'] as num?)?.toDouble(),
      note: map['note'] as String?,
      segments: FeedSegment.listFrom(map['segments']),
      createdByRole: roleFrom(map['createdByRole']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'babyId': babyId,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': endTime != null ? Timestamp.fromDate(endTime!) : null,
      'type': type.toString(),
      'amount': amount,
      'note': note,
      'segments': [for (final s in segments) s.toMap()],
    };
  }

  Feeding copyWith({
    String? id,
    String? babyId,
    DateTime? startTime,
    DateTime? endTime,
    FeedingType? type,
    double? amount,
    String? note,
    List<FeedSegment>? segments,
  }) {
    return Feeding(
      id: id ?? this.id,
      babyId: babyId ?? this.babyId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      segments: segments ?? this.segments,
      createdByRole: createdByRole,
    );
  }
}
