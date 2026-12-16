import '../data/row.dart';
import 'daily_log.dart';
import 'family.dart';

/// Tablo: sleeps
class Sleep {
  final String id;
  final String babyId;
  final DateTime startTime;
  final DateTime? endTime;
  final String? note;

  /// Kaydı giren (Anne/Baba).
  final ParentRole? createdByRole;

  const Sleep({
    required this.id,
    required this.babyId,
    required this.startTime,
    this.endTime,
    this.note,
    this.createdByRole,
  });

  bool get isActive => endTime == null;

  Duration duration(DateTime now) => (endTime ?? now).difference(startTime);

  factory Sleep.fromMap(Row m) => Sleep(
        id: m['id'] as String,
        babyId: m['baby_id'] as String,
        startTime: tsReq(m['start_time']),
        endTime: ts(m['end_time']),
        note: m['note'] as String?,
        createdByRole: roleFrom(m['created_by_role']),
      );

  Row toMap() => {
        'id': id,
        'baby_id': babyId,
        'start_time': iso(startTime),
        'end_time': isoOrNull(endTime),
        'note': note,
      };
}
