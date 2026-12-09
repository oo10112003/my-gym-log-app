import 'package:flutter_test/flutter_test.dart';
import 'package:my_gym_log/models/personal_record.dart';
import 'package:my_gym_log/models/weight_unit.dart';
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
