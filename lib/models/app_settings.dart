import 'weight_unit.dart';

/// 應用程式個人偏好與目標設定
class AppSettings {
  final WeightUnit defaultUnit;
  final int defaultRestSeconds;
  final double? targetWeightKg;
  final bool autoStartRestTimer;

  const AppSettings({
    this.defaultUnit = WeightUnit.kg,
    this.defaultRestSeconds = 90,
    this.targetWeightKg,
    this.autoStartRestTimer = true,
  });

  AppSettings copyWith({
    WeightUnit? defaultUnit,
    int? defaultRestSeconds,
    double? targetWeightKg,
    bool clearTargetWeight = false,
    bool? autoStartRestTimer,
  }) {
    return AppSettings(
      defaultUnit: defaultUnit ?? this.defaultUnit,
      defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
      targetWeightKg:
          clearTargetWeight ? null : (targetWeightKg ?? this.targetWeightKg),
      autoStartRestTimer: autoStartRestTimer ?? this.autoStartRestTimer,
    );
  }

  Map<String, dynamic> toJson() => {
        'defaultUnit': defaultUnit.name,
        'defaultRestSeconds': defaultRestSeconds,
        'targetWeightKg': targetWeightKg,
        'autoStartRestTimer': autoStartRestTimer,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawRest = (json['defaultRestSeconds'] as num?)?.toInt() ?? 90;
    final rawTarget = (json['targetWeightKg'] as num?)?.toDouble();
    return AppSettings(
      defaultUnit: WeightUnit.fromString(json['defaultUnit'] as String?),
      defaultRestSeconds: rawRest < 5 ? 5 : rawRest,
      targetWeightKg: (rawTarget != null && rawTarget > 0) ? rawTarget : null,
      autoStartRestTimer: json['autoStartRestTimer'] as bool? ?? true,
    );
  }
}
