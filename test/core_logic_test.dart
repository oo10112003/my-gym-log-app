import 'package:flutter_test/flutter_test.dart';
import 'package:my_gym_log/models/exercise.dart';
import 'package:my_gym_log/models/personal_record.dart';
import 'package:my_gym_log/models/weight_unit.dart';
import 'package:my_gym_log/models/workout_session.dart';
import 'package:my_gym_log/services/default_data.dart';
import 'package:my_gym_log/services/fitness_calculator.dart';
import 'package:my_gym_log/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('單位換算與健身核心計算測試', () {
    test('kg 與 lbs 雙向換算精準度', () {
      final lbs = FitnessCalculator.convertWeight(
        100.0,
        from: WeightUnit.kg,
        to: WeightUnit.lbs,
      );
      expect(lbs, closeTo(220.46, 0.05));

      final backToKg = FitnessCalculator.convertWeight(
        lbs,
        from: WeightUnit.lbs,
        to: WeightUnit.kg,
      );
      expect(backToKg, closeTo(100.0, 0.01));
    });

    test('Epley 1RM 公式計算', () {
      expect(FitnessCalculator.calculateEpley1RM(100, 1), 100.0);
      expect(FitnessCalculator.calculateEpley1RM(100, 10), closeTo(133.33, 0.01));
      expect(FitnessCalculator.calculateEpley1RM(0, 10), 0.0);
    });

    test('PR 判定：最大重量或 1RM 任一突破即為 PR', () {
      final existing = PersonalRecord(
        exerciseId: 'ex_chest_bench_press',
        maxWeightKg: 100.0,
        maxWeightReps: 1,
        estimated1RMKg: 100.0,
        achievedAt: DateTime(2026, 1, 1),
      );

      // 80kg x 10下 -> 推算 1RM = 106.67kg > 100kg，雖未破最大重量但破 1RM，應為 PR
      final highRepPR = FitnessCalculator.evaluatePR(
        weight: 80.0,
        unit: WeightUnit.kg,
        reps: 10,
        existingPR: existing,
      );
      expect(highRepPR.isPR, isTrue);
      expect(highRepPR.beatMaxWeight, isFalse);
      expect(highRepPR.beatEstimated1RM, isTrue);

      // 80kg x 5下 -> 推算 1RM = 93.33kg < 100kg，兩者皆未突破
      final notPR = FitnessCalculator.evaluatePR(
        weight: 80.0,
        unit: WeightUnit.kg,
        reps: 5,
        existingPR: existing,
      );
      expect(notPR.isPR, isFalse);
    });

    test('跑步機坡度與速度熱量估算', () {
      // 70kg、時速 8 km/h（跑步）、坡度 2%、30 分鐘
      final kcal = FitnessCalculator.estimateTreadmillCalories(
        bodyWeightKg: 70,
        speedKmh: 8.0,
        inclinePercent: 2.0,
        durationMinutes: 30,
      );
      expect(kcal, greaterThan(250));
      expect(kcal, lessThan(450));
    });

    test('跑步機依距離、坡度與時間估算熱量', () {
      // 70kg、4km / 30分鐘 (=8 km/h)、坡度 2%
      final kcal = FitnessCalculator.estimateTreadmillCaloriesByDistance(
        bodyWeightKg: 70,
        distanceKm: 4.0,
        inclinePercent: 2.0,
        durationMinutes: 30,
      );
      expect(kcal, greaterThan(250));
      expect(kcal, lessThan(450));
    });

    test('重訓期間即時累積熱量估算', () {
      final kcal = FitnessCalculator.estimateStrengthWorkoutCalories(
        bodyWeightKg: 70,
        elapsedSeconds: 1800,
        completedSetsCount: 12,
      );
      expect(kcal, greaterThan(120));
      expect(kcal, lessThan(260));
    });

    test('肌肉修復與疲勞程度計算', () {
      final now = DateTime(2026, 12, 12, 16, 0);
      final sessions = [
        WorkoutSession(
          id: 's1',
          date: now.subtract(const Duration(hours: 24)),
          routineName: '推力日',
          durationSeconds: 3600,
          exercises: const [
            WorkoutExercise(
              exerciseId: 'ex_chest_bench_press',
              exerciseName: '槓鈴平板臥推',
              sets: [
                WorkoutSet(
                  id: '1',
                  weight: 60,
                  unit: WeightUnit.kg,
                  reps: 10,
                  isCompleted: true,
                ),
              ],
            ),
          ],
        ),
      ];

      final list = FitnessCalculator.calculateMuscleRecovery(
        sessions: sessions,
        exercises: DefaultData.defaultExercises,
        now: now,
      );

      final chest = list.firstWhere((e) => e.category == ExerciseCategory.chest);
      final back = list.firstWhere((e) => e.category == ExerciseCategory.back);

      expect(chest.recoveryPercent, 50);
      expect(chest.fatiguePercent, 50);
      expect(back.recoveryPercent, 100);
      expect(back.isReady, isTrue);
    });

    test('週／月運動量統計與上週比較', () {
      final now = DateTime(2026, 12, 12, 16, 0);
      final sessions = [
        WorkoutSession(
          id: 'this_week',
          date: DateTime(2026, 12, 12, 10, 0),
          routineName: '胸部',
          durationSeconds: 1800,
          exercises: const [
            WorkoutExercise(
              exerciseId: 'ex_chest_bench_press',
              exerciseName: '槓鈴平板臥推',
              sets: [
                WorkoutSet(
                  id: '1',
                  weight: 100,
                  unit: WeightUnit.kg,
                  reps: 10,
                  isCompleted: true,
                ),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'last_week',
          date: DateTime(2026, 12, 2, 10, 0),
          routineName: '背部',
          durationSeconds: 1800,
          exercises: const [
            WorkoutExercise(
              exerciseId: 'ex_back_lat_pulldown',
              exerciseName: '滑輪下拉',
              sets: [
                WorkoutSet(
                  id: '2',
                  weight: 50,
                  unit: WeightUnit.kg,
                  reps: 10,
                  isCompleted: true,
                ),
              ],
            ),
          ],
        ),
      ];

      final stats = FitnessCalculator.calculateWeeklyMonthlyStats(
        sessions: sessions,
        exercises: DefaultData.defaultExercises,
        now: now,
      );

      expect(stats.thisWeekVolumeKg, 1000.0);
      expect(stats.lastWeekVolumeKg, 500.0);
      expect(stats.volumeChangePercent, closeTo(100.0, 0.1));
      expect(stats.thisMonthCount, 2);
      expect(stats.dailyCategoryVolumes[5][ExerciseCategory.chest], 1000.0);
    });
  });

  group('本機儲存與雙重 JSON 備份防呆測試', () {
    test('純文字 JSON 匯出與還原可正常來回轉換，且壞資料不會覆蓋原有紀錄', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.create();

      final initialExercises = storage.loadExercises();
      expect(initialExercises, isNotEmpty);

      // 1. 匯出純文字 JSON
      final exportedText = storage.exportBackupJsonString();
      expect(exportedText, contains('schemaVersion'));
      expect(exportedText, contains('槓鈴平板臥推'));

      // 2. 嘗試匯入損毀的 JSON，應拋出 FormatException
      expect(
        () => storage.importBackupFromJsonString('{bad json'),
        throwsA(isA<FormatException>()),
      );

      // 3. 嘗試匯入缺少必要欄位的 JSON，應拋出 FormatException
      expect(
        () => storage.importBackupFromJsonString('{"schemaVersion": 1}'),
        throwsA(isA<FormatException>()),
      );

      // 4. 確認原有資料依然完好無損
      expect(storage.loadExercises().length, initialExercises.length);

      // 5. 正常匯入剛匯出的 JSON 字串
      final restored = await storage.importBackupFromJsonString(exportedText);
      expect(restored.exercises.length, initialExercises.length);
    });
  });
}
