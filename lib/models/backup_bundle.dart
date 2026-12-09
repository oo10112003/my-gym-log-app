import 'app_settings.dart';
import 'body_weight_entry.dart';
import 'exercise.dart';
import 'personal_record.dart';
import 'routine.dart';
import 'workout_session.dart';

/// JSON 備份與還原專用資料總結構
class BackupBundle {
  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final DateTime exportedAt;
  final List<Exercise> exercises;
  final List<Routine> routines;
  final List<WorkoutSession> workoutSessions;
  final List<PersonalRecord> personalRecords;
  final List<BodyWeightEntry> bodyWeightEntries;
  final AppSettings settings;

  const BackupBundle({
    this.schemaVersion = currentSchemaVersion,
    required this.exportedAt,
    required this.exercises,
    required this.routines,
    required this.workoutSessions,
    required this.personalRecords,
    required this.bodyWeightEntries,
    required this.settings,
  });

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'exportedAt': exportedAt.toIso8601String(),
        'exercises': exercises.map((e) => e.toJson()).toList(),
        'routines': routines.map((e) => e.toJson()).toList(),
        'workoutSessions': workoutSessions.map((e) => e.toJson()).toList(),
        'personalRecords': personalRecords.map((e) => e.toJson()).toList(),
        'bodyWeightEntries': bodyWeightEntries.map((e) => e.toJson()).toList(),
        'settings': settings.toJson(),
      };

  factory BackupBundle.fromJson(Map<String, dynamic> json) {
    return BackupBundle(
      schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
      exportedAt:
          DateTime.tryParse(json['exportedAt'] as String? ?? '') ??
              DateTime.now(),
      exercises: (json['exercises'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(Exercise.fromJson)
          .toList(),
      routines: (json['routines'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(Routine.fromJson)
          .toList(),
      workoutSessions: (json['workoutSessions'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(WorkoutSession.fromJson)
          .toList(),
      personalRecords: (json['personalRecords'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(PersonalRecord.fromJson)
          .toList(),
      bodyWeightEntries: (json['bodyWeightEntries'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(BodyWeightEntry.fromJson)
          .toList(),
      settings: AppSettings.fromJson(
        json['settings'] as Map<String, dynamic>,
      ),
    );
  }
}
