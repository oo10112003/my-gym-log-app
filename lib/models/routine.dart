/// 課表中的單一動作項目
class RoutineItem {
  final String exerciseId;
  final int targetSets;

  const RoutineItem({
    required this.exerciseId,
    this.targetSets = 3,
  });

  RoutineItem copyWith({
    String? exerciseId,
    int? targetSets,
  }) {
    return RoutineItem(
      exerciseId: exerciseId ?? this.exerciseId,
      targetSets: targetSets ?? this.targetSets,
    );
  }

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'targetSets': targetSets,
      };

  factory RoutineItem.fromJson(Map<String, dynamic> json) {
    final rawSets = (json['targetSets'] as num?)?.toInt() ?? 3;
    return RoutineItem(
      exerciseId: json['exerciseId'] as String? ?? '',
      targetSets: rawSets < 1 ? 1 : rawSets,
    );
  }
}

/// 自訂或預設訓練課表模型
class Routine {
  final String id;
  final String name;
  final List<RoutineItem> items;
  final String notes;

  const Routine({
    required this.id,
    required this.name,
    required this.items,
    this.notes = '',
  });

  Routine copyWith({
    String? id,
    String? name,
    List<RoutineItem>? items,
    String? notes,
  }) {
    return Routine(
      id: id ?? this.id,
      name: name ?? this.name,
      items: items ?? this.items,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'items': items.map((e) => e.toJson()).toList(),
        'notes': notes,
      };

  factory Routine.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? [];
    return Routine(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '未命名課表',
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(RoutineItem.fromJson)
          .toList(),
      notes: json['notes'] as String? ?? '',
    );
  }
}
