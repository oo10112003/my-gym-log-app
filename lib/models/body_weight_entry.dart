/// 體重紀錄模型
class BodyWeightEntry {
  final String id;
  final DateTime date;
  final double weightKg;
  final String note;

  const BodyWeightEntry({
    required this.id,
    required this.date,
    required this.weightKg,
    this.note = '',
  });

  BodyWeightEntry copyWith({
    String? id,
    DateTime? date,
    double? weightKg,
    String? note,
  }) {
    return BodyWeightEntry(
      id: id ?? this.id,
      date: date ?? this.date,
      weightKg: weightKg ?? this.weightKg,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'weightKg': weightKg,
        'note': note,
      };

  factory BodyWeightEntry.fromJson(Map<String, dynamic> json) {
    final rawWeight = (json['weightKg'] as num?)?.toDouble() ?? 0.0;
    return BodyWeightEntry(
      id: json['id'] as String? ?? '',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      weightKg: rawWeight < 0 ? 0.0 : rawWeight,
      note: json['note'] as String? ?? '',
    );
  }
}
