import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../models/weight_unit.dart';
import '../models/workout_session.dart';

/// 肌群恢復與疲勞程度資訊
class MuscleRecoveryInfo {
  final ExerciseCategory category;
  final int recoveryPercent;
  final int fatiguePercent;
  final DateTime? lastTrainedAt;
  final int hoursRemaining;

  const MuscleRecoveryInfo({
    required this.category,
    required this.recoveryPercent,
    required this.fatiguePercent,
    required this.lastTrainedAt,
    required this.hoursRemaining,
  });

  bool get isReady => recoveryPercent >= 85;
  bool get isRecovering => recoveryPercent >= 50 && recoveryPercent < 85;
}

/// 每週與每月運動統計摘要
class WeeklyMonthlyStats {
  final double thisWeekVolumeKg;
  final double lastWeekVolumeKg;
  final int thisWeekCount;
  final int lastWeekCount;
  final int thisMonthCount;

  /// 長度固定為 7（0 = 星期一 ... 6 = 星期日），每天依肌群分類累計訓練量 (kg)
  final List<Map<ExerciseCategory, double>> dailyCategoryVolumes;

  const WeeklyMonthlyStats({
    required this.thisWeekVolumeKg,
    required this.lastWeekVolumeKg,
    required this.thisWeekCount,
    required this.lastWeekCount,
    required this.thisMonthCount,
    required this.dailyCategoryVolumes,
  });

  double get volumeDiffKg => thisWeekVolumeKg - lastWeekVolumeKg;

  double? get volumeChangePercent {
    if (lastWeekVolumeKg <= 0) return null;
    return ((thisWeekVolumeKg - lastWeekVolumeKg) / lastWeekVolumeKg) * 100.0;
  }
}

/// PR 判定結果
class PREvaluationResult {
  final bool isPR;
  final bool beatMaxWeight;
  final bool beatEstimated1RM;
  final double weightKg;
  final double estimated1RMKg;

  const PREvaluationResult({
    required this.isPR,
    required this.beatMaxWeight,
    required this.beatEstimated1RM,
    required this.weightKg,
    required this.estimated1RMKg,
  });
}

/// 健身核心計算工具（單位換算、1RM 與 PR 判定、跑步機熱量估算）
class FitnessCalculator {
  FitnessCalculator._();

  static const double _epsilon = 1e-6;

  /// 雙向單位換算（kg <-> lbs）
  static double convertWeight(
    double value, {
    required WeightUnit from,
    required WeightUnit to,
  }) {
    if (from == to) return value;
    final inKg = from.toKg(value);
    return to.fromKg(inKg);
  }

  /// 四捨五入至指定小數位數（預設小數點後 1 位）
  static double roundToDecimals(double value, [int decimals = 1]) {
    final factor = _pow10(decimals);
    return (value * factor).round() / factor;
  }

  static double _pow10(int n) {
    double result = 1.0;
    for (int i = 0; i < n; i++) {
      result *= 10.0;
    }
    return result;
  }

  /// 使用 Epley 公式估算單次最大肌力（1RM）
  /// 公式：1RM = Weight * (1 + Reps / 30)
  /// 若次數為 1 下，1RM 即為該重量本身；若重量或次數 <= 0，回傳 0。
  static double calculateEpley1RM(double weightKg, int reps) {
    if (weightKg <= 0 || reps <= 0) return 0.0;
    if (reps == 1) return weightKg;
    return weightKg * (1.0 + reps / 30.0);
  }

  /// 判定該組表現是否突破個人最佳紀錄（PR）
  /// 規則：最大重量「或」推算 1RM 任一項突破歷史紀錄，即判定為 PR
  static PREvaluationResult evaluatePR({
    required double weight,
    required WeightUnit unit,
    required int reps,
    PersonalRecord? existingPR,
  }) {
    final weightKg = unit.toKg(weight);
    final estimated1RM = calculateEpley1RM(weightKg, reps);

    if (weightKg <= 0 || reps <= 0) {
      return PREvaluationResult(
        isPR: false,
        beatMaxWeight: false,
        beatEstimated1RM: false,
        weightKg: weightKg,
        estimated1RMKg: estimated1RM,
      );
    }

    if (existingPR == null) {
      return PREvaluationResult(
        isPR: true,
        beatMaxWeight: true,
        beatEstimated1RM: true,
        weightKg: weightKg,
        estimated1RMKg: estimated1RM,
      );
    }

    final beatMaxWeight = weightKg > existingPR.maxWeightKg + _epsilon;
    final beat1RM = estimated1RM > existingPR.estimated1RMKg + _epsilon;

    return PREvaluationResult(
      isPR: beatMaxWeight || beat1RM,
      beatMaxWeight: beatMaxWeight,
      beatEstimated1RM: beat1RM,
      weightKg: weightKg,
      estimated1RMKg: estimated1RM,
    );
  }

  /// 跑步機熱量估算（採用運動科學 ACSM 代謝當量公式）
  ///
  /// - [bodyWeightKg]：使用者體重（公斤）
  /// - [speedKmh]：跑步機速度（公里/小時，km/h）
  /// - [inclinePercent]：跑步機坡度（百分比 %，例如 3.0 代表 3%）
  /// - [durationMinutes]：運動時間（分鐘）
  ///
  /// 回傳預估總消耗熱量（大卡 kcal）。
  static double estimateTreadmillCalories({
    required double bodyWeightKg,
    required double speedKmh,
    required double inclinePercent,
    required double durationMinutes,
  }) {
    if (bodyWeightKg <= 0 || speedKmh <= 0 || durationMinutes <= 0) {
      return 0.0;
    }

    final safeIncline = inclinePercent < 0 ? 0.0 : inclinePercent;
    // 將時速 (km/h) 轉換為每分鐘公尺數 (m/min)
    final speedMetersPerMin = speedKmh * 1000.0 / 60.0;
    // 坡度百分比轉為小數（例：5% -> 0.05）
    final grade = safeIncline / 100.0;

    // ACSM 公式：時速低於 6.4 km/h（約 4 mph）採用步行公式，否則採用跑步公式
    final double vo2;
    if (speedKmh < 6.4) {
      vo2 = 0.1 * speedMetersPerMin + 1.8 * speedMetersPerMin * grade + 3.5;
    } else {
      vo2 = 0.2 * speedMetersPerMin + 0.9 * speedMetersPerMin * grade + 3.5;
    }

    // 每分鐘消耗熱量 (kcal/min) = (VO2 * 體重kg) / 200
    final kcalPerMin = (vo2 * bodyWeightKg) / 200.0;
    final totalKcal = kcalPerMin * durationMinutes;
    return totalKcal < 0 ? 0.0 : totalKcal;
  }

  /// 依距離（km）、坡度（%）與時間（分鐘）估算跑步機熱量
  static double estimateTreadmillCaloriesByDistance({
    required double bodyWeightKg,
    required double distanceKm,
    required double inclinePercent,
    required double durationMinutes,
  }) {
    if (bodyWeightKg <= 0 || distanceKm <= 0 || durationMinutes <= 0) {
      return 0.0;
    }
    final speedKmh = distanceKm / (durationMinutes / 60.0);
    return estimateTreadmillCalories(
      bodyWeightKg: bodyWeightKg,
      speedKmh: speedKmh,
      inclinePercent: inclinePercent,
      durationMinutes: durationMinutes,
    );
  }

  /// 重訓期間即時累積熱量估算（kcal）
  /// 結合訓練時長（基礎重訓代謝 3.5 METs）與已完成組數的額外做功消耗
  static double estimateStrengthWorkoutCalories({
    required double bodyWeightKg,
    required int elapsedSeconds,
    required int completedSetsCount,
  }) {
    final safeWeight = bodyWeightKg > 0 ? bodyWeightKg : 70.0;
    final minutes = elapsedSeconds > 0 ? elapsedSeconds / 60.0 : 0.0;
    // MET 公式：(MET * 3.5 * 體重kg / 200) * 分鐘數
    final timeBasedKcal = (3.5 * 3.5 * safeWeight / 200.0) * minutes;
    // 每完成一組重訓約額外消耗 2.5 kcal（依體重微調）
    final setBasedKcal = completedSetsCount * (2.5 * (safeWeight / 70.0));
    final total = timeBasedKcal + setBasedKcal;
    return total < 0 ? 0.0 : total;
  }

  /// 依過往訓練紀錄計算各肌群目前的恢復百分比與疲勞程度
  static List<MuscleRecoveryInfo> calculateMuscleRecovery({
    required List<WorkoutSession> sessions,
    required List<Exercise> exercises,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final categoryByExerciseId = {
      for (final ex in exercises) ex.id: ex.category,
    };

    final latestDate = <ExerciseCategory, DateTime>{};
    final latestSets = <ExerciseCategory, int>{};

    final sortedSessions = [...sessions]
      ..sort((a, b) => b.date.compareTo(a.date));

    for (final session in sortedSessions) {
      final setsInSessionByCat = <ExerciseCategory, int>{};
      for (final ex in session.exercises) {
        final completed =
            ex.sets.where((s) => s.isCompleted && !s.isWarmup).length;
        if (completed <= 0) continue;
        final cat = categoryByExerciseId[ex.exerciseId];
        if (cat == null) continue;
        setsInSessionByCat[cat] = (setsInSessionByCat[cat] ?? 0) + completed;
      }

      for (final entry in setsInSessionByCat.entries) {
        if (!latestDate.containsKey(entry.key)) {
          latestDate[entry.key] = session.date;
          latestSets[entry.key] = entry.value;
        }
      }
    }

    return [
      for (final cat in ExerciseCategory.values)
        _buildRecoveryForCategory(
          category: cat,
          lastDate: latestDate[cat],
          completedSets: latestSets[cat] ?? 0,
          now: current,
        ),
    ];
  }

  static MuscleRecoveryInfo _buildRecoveryForCategory({
    required ExerciseCategory category,
    required DateTime? lastDate,
    required int completedSets,
    required DateTime now,
  }) {
    if (lastDate == null) {
      return MuscleRecoveryInfo(
        category: category,
        recoveryPercent: 100,
        fatiguePercent: 0,
        lastTrainedAt: null,
        hoursRemaining: 0,
      );
    }

    final double baseHours;
    switch (category) {
      case ExerciseCategory.chest:
      case ExerciseCategory.back:
      case ExerciseCategory.legs:
        baseHours = completedSets >= 8 ? 72.0 : 48.0;
        break;
      case ExerciseCategory.shoulders:
      case ExerciseCategory.biceps:
      case ExerciseCategory.triceps:
      case ExerciseCategory.core:
        baseHours = completedSets >= 8 ? 48.0 : 36.0;
        break;
      case ExerciseCategory.cardio:
        baseHours = 24.0;
        break;
    }

    final elapsedHours =
        now.difference(lastDate).inMinutes.clamp(0, 100000) / 60.0;
    final ratio = (elapsedHours / baseHours).clamp(0.0, 1.0);
    final recovery = (ratio * 100).round();
    final fatigue = 100 - recovery;
    final remaining =
        elapsedHours >= baseHours ? 0 : (baseHours - elapsedHours).ceil();

    return MuscleRecoveryInfo(
      category: category,
      recoveryPercent: recovery,
      fatiguePercent: fatigue,
      lastTrainedAt: lastDate,
      hoursRemaining: remaining,
    );
  }

  /// 統計本週（星期一～日）每日各肌群運動量、與上週比較，以及本月運動次數
  static WeeklyMonthlyStats calculateWeeklyMonthlyStats({
    required List<WorkoutSession> sessions,
    required List<Exercise> exercises,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final todayStart = DateTime(current.year, current.month, current.day);
    final thisWeekStart =
        todayStart.subtract(Duration(days: current.weekday - 1));
    final nextWeekStart = thisWeekStart.add(const Duration(days: 7));
    final lastWeekStart = thisWeekStart.subtract(const Duration(days: 7));

    final categoryByExerciseId = {
      for (final ex in exercises) ex.id: ex.category,
    };

    double thisWeekVol = 0.0;
    double lastWeekVol = 0.0;
    int thisWeekCount = 0;
    int lastWeekCount = 0;
    int thisMonthCount = 0;

    final daily = List.generate(7, (_) => <ExerciseCategory, double>{});

    for (final session in sessions) {
      final d = session.date;
      if (d.year == current.year && d.month == current.month) {
        thisMonthCount++;
      }

      if (!d.isBefore(thisWeekStart) && d.isBefore(nextWeekStart)) {
        thisWeekCount++;
        thisWeekVol += session.totalVolumeKg;
        final dayIdx = (d.weekday - 1).clamp(0, 6);
        for (final ex in session.exercises) {
          final cat =
              categoryByExerciseId[ex.exerciseId] ?? ExerciseCategory.chest;
          final exVol = ex.sets.fold(0.0, (sum, s) => sum + s.volumeInKg);
          if (exVol > 0) {
            daily[dayIdx][cat] = (daily[dayIdx][cat] ?? 0.0) + exVol;
          }
        }
      } else if (!d.isBefore(lastWeekStart) && d.isBefore(thisWeekStart)) {
        lastWeekCount++;
        lastWeekVol += session.totalVolumeKg;
      }
    }

    return WeeklyMonthlyStats(
      thisWeekVolumeKg: thisWeekVol,
      lastWeekVolumeKg: lastWeekVol,
      thisWeekCount: thisWeekCount,
      lastWeekCount: lastWeekCount,
      thisMonthCount: thisMonthCount,
      dailyCategoryVolumes: daily,
    );
  }

  /// 一鍵產生可貼上至 LINE／記事本的簡潔訓練戰報純文字
  static String formatWorkoutReportText(
    WorkoutSession session, {
    double bodyWeightKg = 70.0,
  }) {
    final d = session.date;
    final dateStr =
        '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
    final mins = session.durationSeconds ~/ 60;
    final strengthKcal = estimateStrengthWorkoutCalories(
      bodyWeightKg: bodyWeightKg,
      elapsedSeconds: session.durationSeconds,
      completedSetsCount: session.completedSetsCount,
    );
    double cardioKcal = 0.0;
    for (final ex in session.exercises) {
      for (final s in ex.sets) {
        if (s.isCompleted && s.caloriesKcal != null) {
          cardioKcal += s.caloriesKcal!;
        }
      }
    }
    final totalKcal = (strengthKcal + cardioKcal).round();

    final buf = StringBuffer()
      ..writeln('🏋️ MyGymLog 訓練戰報（$dateStr）')
      ..writeln('課表：${session.routineName}')
      ..writeln(
        '時長：$mins 分鐘 • 正式組數：${session.completedSetsCount} 組 • 總訓練量：${roundToDecimals(session.totalVolumeKg)} kg',
      )
      ..writeln('預估消耗：約 $totalKcal kcal');

    if (session.prCount > 0) {
      buf.writeln('🏆 本次共突破 ${session.prCount} 項個人最佳紀錄（PR）！');
    }
    buf.writeln('---');
    for (final ex in session.exercises) {
      final completed = ex.sets.where((s) => s.isCompleted).toList();
      if (completed.isEmpty) continue;
      final setsText = completed.map((s) {
        if (s.durationMinutes != null) {
          return '坡度${(s.inclinePercent ?? 0).toStringAsFixed(0)}/${(s.durationMinutes ?? 0).toStringAsFixed(0)}分/${(s.distanceKm ?? 0).toStringAsFixed(1)}km';
        }
        final prefix = s.isWarmup ? '[熱身]' : '';
        final prTag = s.isPR ? '🏆' : '';
        return '$prefix${s.weight}${s.unit.label}×${s.reps}$prTag';
      }).join('、');
      buf.writeln('• ${ex.exerciseName}：$setsText');
    }
    return buf.toString().trim();
  }
}
