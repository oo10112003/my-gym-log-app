import 'weight_unit.dart';

/// 動作分類（含重訓肌群與有氧）
enum ExerciseCategory {
  chest('胸部'),
  back('背部'),
  legs('腿部'),
  shoulders('肩部'),
  biceps('二頭肌'),
  triceps('三頭肌'),
  core('核心'),
  cardio('有氧');

  final String label;
  const ExerciseCategory(this.label);

  /// 從字串安全解析分類，預設回傳胸部
  static ExerciseCategory fromString(String? raw) {
    for (final category in ExerciseCategory.values) {
      if (category.name == raw) return category;
    }
    return ExerciseCategory.chest;
  }
}

/// 單一訓練動作模型
class Exercise {
  final String id;
  final String name;
  final ExerciseCategory category;
  final bool isCustom;
  final WeightUnit defaultUnit;
  final int? restSeconds;
  final String notes;

  const Exercise({
    required this.id,
    required this.name,
    required this.category,
    this.isCustom = false,
    this.defaultUnit = WeightUnit.kg,
    this.restSeconds,
    this.notes = '',
  });

  Exercise copyWith({
    String? id,
    String? name,
    ExerciseCategory? category,
    bool? isCustom,
    WeightUnit? defaultUnit,
    int? restSeconds,
    bool clearRestSeconds = false,
    String? notes,
  }) {
    return Exercise(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      isCustom: isCustom ?? this.isCustom,
      defaultUnit: defaultUnit ?? this.defaultUnit,
      restSeconds:
          clearRestSeconds ? null : (restSeconds ?? this.restSeconds),
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'isCustom': isCustom,
        'defaultUnit': defaultUnit.name,
        if (restSeconds != null) 'restSeconds': restSeconds,
        'notes': notes,
      };

  factory Exercise.fromJson(Map<String, dynamic> json) {
    final rawRest = (json['restSeconds'] as num?)?.toInt();
    return Exercise(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '未命名動作',
      category: ExerciseCategory.fromString(json['category'] as String?),
      isCustom: json['isCustom'] as bool? ?? false,
      defaultUnit: WeightUnit.fromString(json['defaultUnit'] as String?),
      restSeconds: (rawRest != null && rawRest >= 5) ? rawRest : null,
      notes: json['notes'] as String? ?? '',
    );
  }
}
