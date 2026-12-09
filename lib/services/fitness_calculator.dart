import '../models/personal_record.dart';
import '../models/weight_unit.dart';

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
}
