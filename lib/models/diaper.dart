import '../data/row.dart';
import 'daily_log.dart';
import 'family.dart';

enum DiaperType { wet, dirty, both }

/// Tablo: diapers
class Diaper {
  final String id;
  final String babyId;
  final DateTime time;
  final DiaperType type;
  final String? note;

  /// Kaydı giren (Anne/Baba).
  final ParentRole? createdByRole;

  const Diaper({
    required this.id,
    required this.babyId,
    required this.time,
    required this.type,
    this.note,
    this.createdByRole,
  });

  factory Diaper.fromMap(Row m) => Diaper(
        id: m['id'] as String,
        babyId: m['baby_id'] as String,
        time: tsReq(m['time']),
        type: enumByName(DiaperType.values, m['type'], DiaperType.wet),
        note: m['note'] as String?,
        createdByRole: roleFrom(m['created_by_role']),
      );

  Row toMap() => {
        'id': id,
        'baby_id': babyId,
        'time': iso(time),
        'type': type.name,
        'note': note,
      };
}
