import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/backup_bundle.dart';
import '../models/body_weight_entry.dart';
import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../models/routine.dart';
import '../models/weight_unit.dart';
import '../models/workout_session.dart';
import '../services/fitness_calculator.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';

/// 全域狀態管理核心（使用 Flutter 內建 ChangeNotifier）
/// 負責串接畫面與 StorageService，並處理 PR 自動判定與資料同步
class GymProvider extends ChangeNotifier {
  final StorageService _storage;

  List<Exercise> _exercises = [];
  List<Routine> _routines = [];
  List<WorkoutSession> _workoutSessions = [];
  Map<String, PersonalRecord> _personalRecords = {};
  List<BodyWeightEntry> _bodyWeightEntries = [];
  AppSettings _settings = const AppSettings();

  // 組間休息計時器狀態（使用結束時間點 DateTime，支援鎖螢幕與切換 App 背景準確倒數）
  Timer? _restTicker;
  DateTime? _restEndTime;
  int _restTotalSeconds = 90;
  int _restPausedSeconds = 0;
  bool _isRestRunning = false;
  bool _isRestVisible = false;
  int _lastBeepSecond = -1;
  String? _activeRestExerciseId;

  GymProvider(this._storage) {
    loadAll();
  }

  @override
  void dispose() {
    _restTicker?.cancel();
    super.dispose();
  }

  // -------------------- 只讀狀態 Getter --------------------

  List<Exercise> get exercises => List.unmodifiable(_exercises);
  List<Routine> get routines => List.unmodifiable(_routines);
  List<WorkoutSession> get workoutSessions =>
      List.unmodifiable(_workoutSessions);
  Map<String, PersonalRecord> get personalRecords =>
      Map.unmodifiable(_personalRecords);
  List<BodyWeightEntry> get bodyWeightEntries =>
      List.unmodifiable(_bodyWeightEntries);
  AppSettings get settings => _settings;

  /// 取得最新一筆體重紀錄（若無則回傳 null）
  BodyWeightEntry? get latestBodyWeight =>
      _bodyWeightEntries.isEmpty ? null : _bodyWeightEntries.first;

  /// 依 ID 查詢動作
  Exercise? findExerciseById(String id) {
    for (final ex in _exercises) {
      if (ex.id == id) return ex;
    }
    return null;
  }

  /// 依 ID 查詢某動作的個人最佳紀錄（PR）
  PersonalRecord? getPRForExercise(String exerciseId) =>
      _personalRecords[exerciseId];

  /// 查詢某動作最近一次已完成訓練的組數紀錄（用於自動帶入預設重量與次數）
  List<WorkoutSet>? getLastSetsForExercise(String exerciseId) {
    for (final session in _workoutSessions) {
      for (final ex in session.exercises) {
        if (ex.exerciseId == exerciseId) {
          final completed = ex.sets.where((s) => s.isCompleted).toList();
          if (completed.isNotEmpty) return completed;
        }
      }
    }
    return null;
  }

  /// 取得各肌群目前的修復與疲勞程度列表
  List<MuscleRecoveryInfo> get muscleRecoveryList =>
      FitnessCalculator.calculateMuscleRecovery(
        sessions: _workoutSessions,
        exercises: _exercises,
      );

  /// 從本機儲存載入全部資料到記憶體
  void loadAll() {
    _exercises = _storage.loadExercises();
    _routines = _storage.loadRoutines();
    _workoutSessions = _storage.loadWorkoutSessions()
      ..sort((a, b) => b.date.compareTo(a.date));
    _personalRecords = {
      for (final pr in _storage.loadPersonalRecords()) pr.exerciseId: pr,
    };
    _bodyWeightEntries = _storage.loadBodyWeightEntries()
      ..sort((a, b) => b.date.compareTo(a.date));
    _settings = _storage.loadSettings();
    notifyListeners();
  }

  // -------------------- 組間休息計時器（背景倒數 + 最後 5 秒提示音） --------------------

  bool get isRestTimerVisible => _isRestVisible;
  bool get isRestTimerRunning => _isRestRunning;
  int get restTotalSeconds => _restTotalSeconds;
  String? get activeRestExerciseId => _activeRestExerciseId;

  /// 取得某動作記憶的休息秒數（若未個別設定則使用全域預設）
  int getRestSecondsForExercise(String? exerciseId) {
    if (exerciseId != null) {
      final ex = findExerciseById(exerciseId);
      if (ex?.restSeconds != null) return ex!.restSeconds!;
    }
    return _settings.defaultRestSeconds;
  }

  /// 記憶並儲存特定動作的專屬休息秒數
  Future<void> setExerciseRestSeconds(String exerciseId, int seconds) async {
    final safe = seconds.clamp(15, 600);
    final ex = findExerciseById(exerciseId);
    if (ex == null) return;
    await updateExercise(ex.copyWith(restSeconds: safe));
  }

  int get restRemainingSeconds {
    if (_isRestRunning && _restEndTime != null) {
      final ms = _restEndTime!.difference(DateTime.now()).inMilliseconds;
      if (ms <= 0) return 0;
      return (ms / 1000).ceil();
    }
    return _restPausedSeconds;
  }

  void startRestTimer([int? seconds, String? exerciseId]) {
    if (exerciseId != null) {
      _activeRestExerciseId = exerciseId;
    }
    final target = (seconds ?? getRestSecondsForExercise(_activeRestExerciseId))
        .clamp(5, 3600);
    _restTotalSeconds = target;
    _restPausedSeconds = target;
    _restEndTime = DateTime.now().add(Duration(seconds: target));
    _isRestRunning = true;
    _isRestVisible = true;
    _lastBeepSecond = -1;

    _startRestTicker();
    NotificationService.instance.scheduleRestTimerDone(_restEndTime!);
    notifyListeners();
  }

  void pauseRestTimer() {
    if (!_isRestRunning) return;
    _restPausedSeconds = restRemainingSeconds;
    _isRestRunning = false;
    _restEndTime = null;
    _restTicker?.cancel();
    NotificationService.instance.cancelRestTimerNotification();
    notifyListeners();
  }

  void resumeRestTimer() {
    if (_isRestRunning) return;
    final rem = _restPausedSeconds > 0 ? _restPausedSeconds : _restTotalSeconds;
    _restEndTime = DateTime.now().add(Duration(seconds: rem));
    _isRestRunning = true;
    _isRestVisible = true;
    _lastBeepSecond = -1;

    _startRestTicker();
    NotificationService.instance.scheduleRestTimerDone(_restEndTime!);
    notifyListeners();
  }

  void adjustRestTimer(int deltaSeconds) {
    if (_isRestRunning && _restEndTime != null) {
      final currentRem = restRemainingSeconds;
      final nextRem = (currentRem + deltaSeconds).clamp(0, 3600);
      if (nextRem == 0) {
        _completeRestTimer();
        return;
      }
      _restEndTime = DateTime.now().add(Duration(seconds: nextRem));
      if (nextRem > _restTotalSeconds) _restTotalSeconds = nextRem;
      _lastBeepSecond = -1;
      NotificationService.instance.scheduleRestTimerDone(_restEndTime!);
    } else {
      final nextRem = (_restPausedSeconds + deltaSeconds).clamp(0, 3600);
      _restPausedSeconds = nextRem;
      if (nextRem > _restTotalSeconds) _restTotalSeconds = nextRem;
    }
    notifyListeners();
  }

  void stopRestTimer() {
    _restTicker?.cancel();
    _isRestRunning = false;
    _isRestVisible = false;
    _restEndTime = null;
    _restPausedSeconds = 0;
    _lastBeepSecond = -1;
    _activeRestExerciseId = null;
    NotificationService.instance.cancelRestTimerNotification();
    notifyListeners();
  }

  void _startRestTicker() {
    _restTicker?.cancel();
    _restTicker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!_isRestRunning) return;
      final remaining = restRemainingSeconds;

      // 最後 5 秒提示音與強震動提醒（改用較明顯的 alert 音效）
      if (remaining >= 1 && remaining <= 5 && remaining != _lastBeepSecond) {
        _lastBeepSecond = remaining;
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.mediumImpact();
      }

      if (remaining <= 0) {
        _completeRestTimer();
      } else {
        notifyListeners();
      }
    });
  }

  void _completeRestTimer() {
    _restTicker?.cancel();
    _isRestRunning = false;
    _restEndTime = null;
    _restPausedSeconds = 0;
    _lastBeepSecond = -1;
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.vibrate();
    Future.delayed(const Duration(milliseconds: 350), () {
      HapticFeedback.vibrate();
    });
    notifyListeners();
  }

  // -------------------- 動作庫管理（CRUD） --------------------

  Future<void> addExercise({
    required String name,
    required ExerciseCategory category,
    WeightUnit defaultUnit = WeightUnit.kg,
    String notes = '',
  }) async {
    final newExercise = Exercise(
      id: _generateId('ex'),
      name: name.trim(),
      category: category,
      isCustom: true,
      defaultUnit: defaultUnit,
      notes: notes.trim(),
    );
    _exercises = [..._exercises, newExercise];
    await _storage.saveExercises(_exercises);
    notifyListeners();
  }

  Future<void> updateExercise(Exercise updated) async {
    _exercises = [
      for (final ex in _exercises) ex.id == updated.id ? updated : ex,
    ];
    await _storage.saveExercises(_exercises);
    notifyListeners();
  }

  Future<void> deleteExercise(String exerciseId) async {
    _exercises = _exercises.where((e) => e.id != exerciseId).toList();
    // 同步從現有課表中移除已被刪除的動作，避免幽靈項目
    _routines = [
      for (final routine in _routines)
        routine.copyWith(
          items: routine.items
              .where((item) => item.exerciseId != exerciseId)
              .toList(),
        ),
    ];
    await _storage.saveExercises(_exercises);
    await _storage.saveRoutines(_routines);
    notifyListeners();
  }

  // -------------------- 課表管理（CRUD） --------------------

  Future<void> addRoutine({
    required String name,
    required List<RoutineItem> items,
    String notes = '',
  }) async {
    final newRoutine = Routine(
      id: _generateId('routine'),
      name: name.trim(),
      items: items,
      notes: notes.trim(),
    );
    _routines = [..._routines, newRoutine];
    await _storage.saveRoutines(_routines);
    notifyListeners();
  }

  Future<void> updateRoutine(Routine updated) async {
    _routines = [
      for (final r in _routines) r.id == updated.id ? updated : r,
    ];
    await _storage.saveRoutines(_routines);
    notifyListeners();
  }

  Future<void> deleteRoutine(String routineId) async {
    _routines = _routines.where((r) => r.id != routineId).toList();
    await _storage.saveRoutines(_routines);
    notifyListeners();
  }

  // -------------------- 訓練紀錄與 PR 自動更新 --------------------

  /// 儲存一次完成的訓練，自動判定並標記破 PR 的組數，並更新歷史 PR 紀錄
  Future<WorkoutSession> saveWorkoutSession(WorkoutSession rawSession) async {
    final updatedExercises = <WorkoutExercise>[];
    final updatedRecords = Map<String, PersonalRecord>.from(_personalRecords);

    for (final ex in rawSession.exercises) {
      final updatedSets = <WorkoutSet>[];
      var currentPR = updatedRecords[ex.exerciseId];

      for (final set in ex.sets) {
        if (!set.isCompleted ||
            set.isWarmup ||
            set.weight <= 0 ||
            set.reps <= 0) {
          updatedSets.add(set.copyWith(isPR: false));
          continue;
        }

        final eval = FitnessCalculator.evaluatePR(
          weight: set.weight,
          unit: set.unit,
          reps: set.reps,
          existingPR: currentPR,
        );

        updatedSets.add(set.copyWith(isPR: eval.isPR));

        if (eval.isPR) {
          final prevMaxW = currentPR?.maxWeightKg ?? 0.0;
          final prevMaxReps = currentPR?.maxWeightReps ?? 0;
          final prev1RM = currentPR?.estimated1RMKg ?? 0.0;

          currentPR = PersonalRecord(
            exerciseId: ex.exerciseId,
            maxWeightKg: eval.beatMaxWeight ? eval.weightKg : prevMaxW,
            maxWeightReps: eval.beatMaxWeight ? set.reps : prevMaxReps,
            estimated1RMKg:
                eval.beatEstimated1RM ? eval.estimated1RMKg : prev1RM,
            achievedAt: rawSession.date,
          );
          updatedRecords[ex.exerciseId] = currentPR;
        }
      }

      updatedExercises.add(ex.copyWith(sets: updatedSets));
    }

    final savedSession = rawSession.copyWith(exercises: updatedExercises);
    _workoutSessions = [savedSession, ..._workoutSessions]
      ..sort((a, b) => b.date.compareTo(a.date));
    _personalRecords = updatedRecords;

    await _storage.saveWorkoutSessions(_workoutSessions);
    await _storage.savePersonalRecords(_personalRecords.values.toList());
    notifyListeners();
    return savedSession;
  }

  /// 刪除指定的訓練紀錄，並重新計算所有動作的 PR 以確保紀錄準確
  Future<void> deleteWorkoutSession(String sessionId) async {
    _workoutSessions =
        _workoutSessions.where((s) => s.id != sessionId).toList();
    _recalculateAllPRsFromHistory();
    await _storage.saveWorkoutSessions(_workoutSessions);
    await _storage.savePersonalRecords(_personalRecords.values.toList());
    notifyListeners();
  }

  void _recalculateAllPRsFromHistory() {
    final recalculated = <String, PersonalRecord>{};
    // 依時間從舊到新重算
    final chronological = [..._workoutSessions]
      ..sort((a, b) => a.date.compareTo(b.date));

    for (final session in chronological) {
      for (final ex in session.exercises) {
        for (final set in ex.sets) {
          if (!set.isCompleted ||
              set.isWarmup ||
              set.weight <= 0 ||
              set.reps <= 0) continue;
          final existing = recalculated[ex.exerciseId];
          final eval = FitnessCalculator.evaluatePR(
            weight: set.weight,
            unit: set.unit,
            reps: set.reps,
            existingPR: existing,
          );
          if (eval.isPR) {
            recalculated[ex.exerciseId] = PersonalRecord(
              exerciseId: ex.exerciseId,
              maxWeightKg: eval.beatMaxWeight
                  ? eval.weightKg
                  : (existing?.maxWeightKg ?? 0.0),
              maxWeightReps: eval.beatMaxWeight
                  ? set.reps
                  : (existing?.maxWeightReps ?? 0),
              estimated1RMKg: eval.beatEstimated1RM
                  ? eval.estimated1RMKg
                  : (existing?.estimated1RMKg ?? 0.0),
              achievedAt: session.date,
            );
          }
        }
      }
    }
    _personalRecords = recalculated;
  }

  // -------------------- 體重追蹤與設定 --------------------

  Future<void> addBodyWeightEntry({
    required double weightKg,
    DateTime? date,
    String note = '',
  }) async {
    if (weightKg <= 0) return;
    final entry = BodyWeightEntry(
      id: _generateId('bw'),
      date: date ?? DateTime.now(),
      weightKg: weightKg,
      note: note.trim(),
    );
    _bodyWeightEntries = [entry, ..._bodyWeightEntries]
      ..sort((a, b) => b.date.compareTo(a.date));
    await _storage.saveBodyWeightEntries(_bodyWeightEntries);
    notifyListeners();
  }

  Future<void> deleteBodyWeightEntry(String entryId) async {
    _bodyWeightEntries =
        _bodyWeightEntries.where((e) => e.id != entryId).toList();
    await _storage.saveBodyWeightEntries(_bodyWeightEntries);
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings updated) async {
    _settings = updated;
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  // -------------------- 雙重 JSON 備份與還原 --------------------

  /// 產生純文字 JSON 備份字串
  String exportJsonText() => _storage.exportBackupJsonString();

  /// 從純文字 JSON 驗證並還原（若格式錯誤會拋出 FormatException，不影響現有資料）
  Future<BackupBundle> importJsonText(String rawJson) async {
    final bundle = await _storage.importBackupFromJsonString(rawJson);
    loadAll();
    return bundle;
  }

  /// 一鍵匯出 .json 備份檔並開啟 iOS 分享面板
  Future<void> exportJsonFile() => _storage.exportBackupToFile();

  /// 從 iPhone「檔案 App」選擇 .json 並還原（取消回傳 null；失敗拋出 FormatException）
  Future<BackupBundle?> importJsonFile() async {
    final bundle = await _storage.pickAndImportBackupFile();
    if (bundle != null) {
      loadAll();
    }
    return bundle;
  }

  String _generateId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}';
}
