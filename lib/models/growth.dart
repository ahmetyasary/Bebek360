import '../data/row.dart';
import 'daily_log.dart';
import 'family.dart';

/// Tablo: growth
class Growth {
  final String id;
  final String babyId;
  final DateTime date;
  final double? weight;
  final double? height;
  final double? headCircumference;

  /// Doğum anındaki ölçüm ("Bebek doğdu" ekranından).
  final bool atBirth;
  final ParentRole? createdByRole;

  Growth({
    required this.id,
    required this.babyId,
    required this.date,
    this.weight,
    this.height,
    this.headCircumference,
    this.atBirth = false,
    this.createdByRole,
  });

  Row toMap() => {
        'id': id,
        'baby_id': babyId,
        'date': iso(date),
        'weight': weight,
        'height': height,
        'head_circumference': headCircumference,
        'at_birth': atBirth,
      };

  factory Growth.fromMap(Row m) => Growth(
        id: m['id'] as String,
        babyId: m['baby_id'] as String,
        date: tsReq(m['date']),
        weight: dbl(m['weight']),
        height: dbl(m['height']),
        headCircumference: dbl(m['head_circumference']),
        atBirth: m['at_birth'] == true,
        createdByRole: roleFrom(m['created_by_role']),
      );
}
