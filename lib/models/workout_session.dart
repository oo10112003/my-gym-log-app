import 'weight_unit.dart';

/// 單組訓練紀錄（支援重訓每組獨立切換 kg / lbs，以及有氧的坡度／時間／距離）
class WorkoutSet {
  final String id;
  final double weight;
  final WeightUnit unit;
  final int reps;
  final bool isCompleted;
  final bool isPR;
  final bool isWarmup;
  final double? inclinePercent;
  final double? durationMinutes;
  final double? distanceKm;
  final double? caloriesKcal;

  const WorkoutSet({
    required this.id,
    required this.weight,
    required this.unit,
    required this.reps,
    this.isCompleted = false,
    this.isPR = false,
    this.isWarmup = false,
    this.inclinePercent,
    this.durationMinutes,
    this.distanceKm,
    this.caloriesKcal,
  });

  /// 將該組重量統一換算為公斤 (kg)，方便統計與 PR 比較
  double get weightInKg => unit.toKg(weight);

  /// 該組總訓練量（公斤，暖身組不計入正式訓練量）
  double get volumeInKg =>
      (isCompleted && !isWarmup) ? weightInKg * reps : 0.0;

  WorkoutSet copyWith({
    String? id,
    double? weight,
    WeightUnit? unit,
    int? reps,
    bool? isCompleted,
    bool? isPR,
    bool? isWarmup,
    double? inclinePercent,
    double? durationMinutes,
    double? distanceKm,
    double? caloriesKcal,
  }) {
    return WorkoutSet(
      id: id ?? this.id,
      weight: weight ?? this.weight,
      unit: unit ?? this.unit,
      reps: reps ?? this.reps,
      isCompleted: isCompleted ?? this.isCompleted,
      isPR: isPR ?? this.isPR,
      isWarmup: isWarmup ?? this.isWarmup,
      inclinePercent: inclinePercent ?? this.inclinePercent,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      distanceKm: distanceKm ?? this.distanceKm,
      caloriesKcal: caloriesKcal ?? this.caloriesKcal,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'weight': weight,
        'unit': unit.name,
        'reps': reps,
        'isCompleted': isCompleted,
        'isPR': isPR,
        if (isWarmup) 'isWarmup': isWarmup,
        if (inclinePercent != null) 'inclinePercent': inclinePercent,
        if (durationMinutes != null) 'durationMinutes': durationMinutes,
        if (distanceKm != null) 'distanceKm': distanceKm,
        if (caloriesKcal != null) 'caloriesKcal': caloriesKcal,
      };

  factory WorkoutSet.fromJson(Map<String, dynamic> json) {
    final rawWeight = (json['weight'] as num?)?.toDouble() ?? 0.0;
    final rawReps = (json['reps'] as num?)?.toInt() ?? 0;
    return WorkoutSet(
      id: json['id'] as String? ?? '',
      weight: rawWeight < 0 ? 0.0 : rawWeight,
      unit: WeightUnit.fromString(json['unit'] as String?),
      reps: rawReps < 0 ? 0 : rawReps,
      isCompleted: json['isCompleted'] as bool? ?? false,
      isPR: json['isPR'] as bool? ?? false,
      isWarmup: json['isWarmup'] as bool? ?? false,
      inclinePercent: (json['inclinePercent'] as num?)?.toDouble(),
      durationMinutes: (json['durationMinutes'] as num?)?.toDouble(),
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      caloriesKcal: (json['caloriesKcal'] as num?)?.toDouble(),
    );
  }
}

/// 單次訓練中的某一個動作與其所有組數
class WorkoutExercise {
  final String exerciseId;
  final String exerciseName;
  final List<WorkoutSet> sets;

  const WorkoutExercise({
    required this.exerciseId,
    required this.exerciseName,
    required this.sets,
  });

  WorkoutExercise copyWith({
    String? exerciseId,
    String? exerciseName,
    List<WorkoutSet>? sets,
  }) {
    return WorkoutExercise(
      exerciseId: exerciseId ?? this.exerciseId,
      exerciseName: exerciseName ?? this.exerciseName,
      sets: sets ?? this.sets,
    );
  }

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'exerciseName': exerciseName,
        'sets': sets.map((e) => e.toJson()).toList(),
      };

  factory WorkoutExercise.fromJson(Map<String, dynamic> json) {
    final rawSets = json['sets'] as List<dynamic>? ?? [];
    return WorkoutExercise(
      exerciseId: json['exerciseId'] as String? ?? '',
      exerciseName: json['exerciseName'] as String? ?? '未知動作',
      sets: rawSets
          .whereType<Map<String, dynamic>>()
          .map(WorkoutSet.fromJson)
          .toList(),
    );
  }
}

/// 完整單次訓練日誌
class WorkoutSession {
  final String id;
  final DateTime date;
  final String routineName;
  final int durationSeconds;
  final List<WorkoutExercise> exercises;

  const WorkoutSession({
    required this.id,
    required this.date,
    required this.routineName,
    required this.durationSeconds,
    required this.exercises,
  });

  /// 計算本次訓練已完成正式組數（排除暖身組）
  int get completedSetsCount => exercises.fold(
        0,
        (sum, ex) =>
            sum + ex.sets.where((s) => s.isCompleted && !s.isWarmup).length,
      );

  /// 計算本次破 PR 的組數（排除暖身組）
  int get prCount => exercises.fold(
        0,
        (sum, ex) =>
            sum +
            ex.sets.where((s) => s.isCompleted && !s.isWarmup && s.isPR).length,
      );

  /// 計算本次總訓練容量（統一換算為 kg）
  double get totalVolumeKg => exercises.fold(
        0.0,
        (sum, ex) =>
            sum + ex.sets.fold(0.0, (setSum, s) => setSum + s.volumeInKg),
      );

  WorkoutSession copyWith({
    String? id,
    DateTime? date,
    String? routineName,
    int? durationSeconds,
    List<WorkoutExercise>? exercises,
  }) {
    return WorkoutSession(
      id: id ?? this.id,
      date: date ?? this.date,
      routineName: routineName ?? this.routineName,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      exercises: exercises ?? this.exercises,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'routineName': routineName,
        'durationSeconds': durationSeconds,
        'exercises': exercises.map((e) => e.toJson()).toList(),
      };

  factory WorkoutSession.fromJson(Map<String, dynamic> json) {
    final rawExercises = json['exercises'] as List<dynamic>? ?? [];
    final rawDuration = (json['durationSeconds'] as num?)?.toInt() ?? 0;
    return WorkoutSession(
      id: json['id'] as String? ?? '',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      routineName: json['routineName'] as String? ?? '自由訓練',
      durationSeconds: rawDuration < 0 ? 0 : rawDuration,
      exercises: rawExercises
          .whereType<Map<String, dynamic>>()
          .map(WorkoutExercise.fromJson)
          .toList(),
    );
  }
}
