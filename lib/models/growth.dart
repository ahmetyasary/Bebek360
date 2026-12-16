import 'package:cloud_firestore/cloud_firestore.dart';

import 'daily_log.dart';
import 'family.dart';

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

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'babyId': babyId,
      'date': Timestamp.fromDate(date),
      'weight': weight,
      'height': height,
      'headCircumference': headCircumference,
    };
  }

  factory Growth.fromMap(Map<String, dynamic> map) {
    return Growth(
      id: map['id'] as String,
      babyId: map['babyId'] as String,
      date: (map['date'] as Timestamp).toDate(),
      weight: (map['weight'] as num?)?.toDouble(),
      height: (map['height'] as num?)?.toDouble(),
      headCircumference: (map['headCircumference'] as num?)?.toDouble(),
      atBirth: map['atBirth'] == true,
      createdByRole: roleFrom(map['createdByRole']),
    );
  }
}
