/// 動作個人最佳紀錄（PR）模型
/// 所有重量統一以公斤 (kg) 儲存，方便跨單位精準比較
class PersonalRecord {
  final String exerciseId;
  final double maxWeightKg;
  final int maxWeightReps;
  final double estimated1RMKg;
  final DateTime achievedAt;

  const PersonalRecord({
    required this.exerciseId,
    required this.maxWeightKg,
    required this.maxWeightReps,
    required this.estimated1RMKg,
    required this.achievedAt,
  });

  PersonalRecord copyWith({
    String? exerciseId,
    double? maxWeightKg,
    int? maxWeightReps,
    double? estimated1RMKg,
    DateTime? achievedAt,
  }) {
    return PersonalRecord(
      exerciseId: exerciseId ?? this.exerciseId,
      maxWeightKg: maxWeightKg ?? this.maxWeightKg,
      maxWeightReps: maxWeightReps ?? this.maxWeightReps,
      estimated1RMKg: estimated1RMKg ?? this.estimated1RMKg,
      achievedAt: achievedAt ?? this.achievedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'maxWeightKg': maxWeightKg,
        'maxWeightReps': maxWeightReps,
        'estimated1RMKg': estimated1RMKg,
        'achievedAt': achievedAt.toIso8601String(),
      };

  factory PersonalRecord.fromJson(Map<String, dynamic> json) {
    return PersonalRecord(
      exerciseId: json['exerciseId'] as String? ?? '',
      maxWeightKg: (json['maxWeightKg'] as num?)?.toDouble() ?? 0.0,
      maxWeightReps: (json['maxWeightReps'] as num?)?.toInt() ?? 0,
      estimated1RMKg: (json['estimated1RMKg'] as num?)?.toDouble() ?? 0.0,
      achievedAt:
          DateTime.tryParse(json['achievedAt'] as String? ?? '') ??
              DateTime.now(),
    );
  }
}
