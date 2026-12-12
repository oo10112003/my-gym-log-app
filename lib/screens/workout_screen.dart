import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../models/routine.dart';
import '../models/weight_unit.dart';
import '../models/workout_session.dart';
import '../providers/gym_provider.dart';
import '../services/fitness_calculator.dart';
import '../widgets/exercise_equipment_badge.dart';
import '../widgets/rest_timer_sheet.dart';

/// 分頁一：今日訓練畫面
class WorkoutScreen extends StatefulWidget {
  final GymProvider gymProvider;

  const WorkoutScreen({
    super.key,
    required this.gymProvider,
  });

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  bool _isWorkoutActive = false;
  String? _startedRoutineId;
  bool _hasModifiedRoutine = false;
  String _routineName = '自由訓練';
  DateTime? _startTime;
  int _elapsedSeconds = 0;
  Timer? _elapsedTimer;
  List<WorkoutExercise> _activeExercises = [];

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    super.dispose();
  }

  bool _isCardioExercise(String exerciseId) {
    final ex = widget.gymProvider.findExerciseById(exerciseId);
    return ex?.category == ExerciseCategory.cardio;
  }

  bool _isBodyweightExercise(String exerciseId) {
    const bwIds = {
      'ex_back_pull_up',
      'ex_chest_dips',
      'ex_chest_wall_pushup',
      'ex_chest_push_up',
      'ex_back_extension',
      'ex_core_hanging_leg_raise',
      'ex_core_plank',
      'ex_core_russian_twist',
    };
    if (bwIds.contains(exerciseId)) return true;
    final name =
        widget.gymProvider.findExerciseById(exerciseId)?.name.toLowerCase() ??
            '';
    return name.contains('引體') ||
        name.contains('棒式') ||
        name.contains('plank') ||
        name.contains('伏地挺身') ||
        name.contains('山羊挺身') ||
        name.contains('徒手');
  }

  bool _isDurationBasedCore(String exerciseId) {
    if (exerciseId == 'ex_core_plank') return true;
    final name =
        widget.gymProvider.findExerciseById(exerciseId)?.name.toLowerCase() ??
            '';
    return name.contains('棒式') || name.contains('plank');
  }

  /// 產生單一動作的預設組數：優先帶入上次訓練紀錄，若無紀錄則帶入新手推薦值
  List<WorkoutSet> _buildPrefilledSets({
    required String exerciseId,
    required int targetSets,
  }) {
    final defaultUnit = widget.gymProvider.settings.defaultUnit;
    final lastSets = widget.gymProvider.getLastSetsForExercise(exerciseId);
    final isCardio = _isCardioExercise(exerciseId);
    final isPlank = _isDurationBasedCore(exerciseId);

    if (isCardio) {
      final ref = (lastSets != null && lastSets.isNotEmpty)
          ? lastSets.first
          : null;
      return [
        WorkoutSet(
          id: _newId('cardio_0_'),
          weight: 0,
          unit: defaultUnit,
          reps: 1,
          inclinePercent: ref?.inclinePercent ?? 3.0,
          durationMinutes: ref?.durationMinutes ?? 30.0,
          distanceKm: ref?.distanceKm ?? 3.0,
        ),
      ];
    }

    return List.generate(targetSets, (index) {
      if (lastSets != null && lastSets.isNotEmpty) {
        final ref =
            index < lastSets.length ? lastSets[index] : lastSets.last;
        return WorkoutSet(
          id: _newId('set_${index}_'),
          weight: ref.weight,
          unit: ref.unit,
          reps: ref.reps > 0 ? ref.reps : (isPlank ? 45 : 12),
        );
      }
      return WorkoutSet(
        id: _newId('set_${index}_'),
        weight: 0,
        unit: defaultUnit,
        reps: isPlank ? 45 : 12,
      );
    });
  }

  void _startBlankWorkout() {
    _beginWorkout(
      routineId: null,
      routineName: '自由訓練',
      exercises: [],
    );
  }

  void _startFromRoutine(Routine routine) {
    final exercises = <WorkoutExercise>[];

    for (final item in routine.items) {
      final ex = widget.gymProvider.findExerciseById(item.exerciseId);
      if (ex == null) continue;
      exercises.add(
        WorkoutExercise(
          exerciseId: ex.id,
          exerciseName: ex.name,
          sets: _buildPrefilledSets(
            exerciseId: ex.id,
            targetSets: item.targetSets,
          ),
        ),
      );
    }

    _beginWorkout(
      routineId: routine.id,
      routineName: routine.name,
      exercises: exercises,
    );
  }

  void _beginWorkout({
    required String? routineId,
    required String routineName,
    required List<WorkoutExercise> exercises,
  }) {
    _elapsedTimer?.cancel();
    setState(() {
      _isWorkoutActive = true;
      _startedRoutineId = routineId;
      _hasModifiedRoutine = routineId == null;
      _routineName = routineName;
      _startTime = DateTime.now();
      _elapsedSeconds = 0;
      _activeExercises = exercises;
    });
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _elapsedSeconds++;
      });
    });
  }

  void _openRestTimer() {
    if (!widget.gymProvider.isRestTimerVisible) {
      widget.gymProvider.startRestTimer();
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RestTimerSheet(gymProvider: widget.gymProvider),
    );
  }

  Future<void> _addExerciseToWorkout() async {
    FocusScope.of(context).unfocus();
    final exercises = widget.gymProvider.exercises;
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ExercisePickerSheet(exercises: exercises),
    );
    if (picked == null) return;

    setState(() {
      _hasModifiedRoutine = true;
      _activeExercises = [
        ..._activeExercises,
        WorkoutExercise(
          exerciseId: picked.id,
          exerciseName: picked.name,
          sets: _buildPrefilledSets(exerciseId: picked.id, targetSets: 3),
        ),
      ];
    });
  }

  /// 變更（替換）目前卡片的訓練動作
  Future<void> _replaceExercise(int exerciseIndex) async {
    FocusScope.of(context).unfocus();
    final exercises = widget.gymProvider.exercises;
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ExercisePickerSheet(
        exercises: exercises,
        title: '變更訓練動作',
      ),
    );
    if (picked == null) return;

    final target = _activeExercises[exerciseIndex];
    setState(() {
      _hasModifiedRoutine = true;
      _activeExercises[exerciseIndex] = target.copyWith(
        exerciseId: picked.id,
        exerciseName: picked.name,
        sets: _buildPrefilledSets(
          exerciseId: picked.id,
          targetSets: target.sets.isNotEmpty ? target.sets.length : 3,
        ),
      );
    });
  }

  /// 批次統一設定該動作所有組數的重量與次數
  Future<void> _batchApplyToExercise(int exerciseIndex) async {
    FocusScope.of(context).unfocus();
    final target = _activeExercises[exerciseIndex];
    if (target.sets.isEmpty) return;

    final firstSet = target.sets.first;
    final weightCtrl = TextEditingController(
      text: firstSet.weight > 0 ? firstSet.weight.toString() : '',
    );
    final repsCtrl = TextEditingController(
      text: firstSet.reps > 0 ? firstSet.reps.toString() : '12',
    );
    var unit = firstSet.unit;
    var onlyIncomplete = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('統一設定「${target.exerciseName}」'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: weightCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                      ],
                      decoration: const InputDecoration(
                        labelText: '統一重量',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SegmentedButton<WeightUnit>(
                    segments: const [
                      ButtonSegment(value: WeightUnit.kg, label: Text('kg')),
                      ButtonSegment(value: WeightUnit.lbs, label: Text('lbs')),
                    ],
                    selected: {unit},
                    onSelectionChanged: (sel) {
                      setDialogState(() => unit = sel.first);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: repsCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: '統一目標次數',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('僅套用到「尚未完成」的組數'),
                value: onlyIncomplete,
                onChanged: (val) =>
                    setDialogState(() => onlyIncomplete = val ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('套用到各組'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final maxWeight = unit == WeightUnit.kg ? 150.0 : 330.0;
      final newWeight =
          (double.tryParse(weightCtrl.text) ?? 0.0).clamp(0.0, maxWeight);
      final newReps = (int.tryParse(repsCtrl.text) ?? 0).clamp(0, 100);
      setState(() {
        _activeExercises[exerciseIndex] = target.copyWith(
          sets: [
            for (final s in target.sets)
              (onlyIncomplete && s.isCompleted)
                  ? s
                  : s.copyWith(
                      weight: newWeight,
                      unit: unit,
                      reps: newReps,
                    ),
          ],
        );
      });
    }

    weightCtrl.dispose();
    repsCtrl.dispose();
  }

  /// 將某一組的重量與次數快速複製套用到之後的所有組數
  void _copySetToFollowing(int exerciseIndex, int fromSetIndex) {
    final target = _activeExercises[exerciseIndex];
    final source = target.sets[fromSetIndex];
    final updatedSets = [...target.sets];
    for (int i = fromSetIndex + 1; i < updatedSets.length; i++) {
      updatedSets[i] = updatedSets[i].copyWith(
        weight: source.weight,
        unit: source.unit,
        reps: source.reps,
      );
    }
    setState(() {
      _activeExercises[exerciseIndex] = target.copyWith(sets: updatedSets);
    });
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '已將第 ${fromSetIndex + 1} 組（${source.weight}${source.unit.label} × ${source.reps}次）套用到後續組數',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _addSet(int exerciseIndex) {
    final target = _activeExercises[exerciseIndex];
    final lastSet = target.sets.isNotEmpty ? target.sets.last : null;
    final newSet = WorkoutSet(
      id: _newId('set'),
      weight: lastSet?.weight ?? 0,
      unit: lastSet?.unit ?? widget.gymProvider.settings.defaultUnit,
      reps: lastSet?.reps ?? 12,
    );
    setState(() {
      _hasModifiedRoutine = true;
      _activeExercises[exerciseIndex] = target.copyWith(
        sets: [...target.sets, newSet],
      );
    });
  }

  void _removeSet(int exerciseIndex, int setIndex) {
    final target = _activeExercises[exerciseIndex];
    final updatedSets = [...target.sets]..removeAt(setIndex);
    setState(() {
      _hasModifiedRoutine = true;
      _activeExercises[exerciseIndex] = target.copyWith(sets: updatedSets);
    });
  }

  Future<void> _removeExercise(int exerciseIndex) async {
    final target = _activeExercises[exerciseIndex];
    final hasCompleted = target.sets.any((s) => s.isCompleted);
    if (hasCompleted) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('移除動作？'),
          content: Text('「${target.exerciseName}」已有完成的組數，確定要移除嗎？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('確定移除'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    setState(() {
      _hasModifiedRoutine = true;
      _activeExercises = [..._activeExercises]..removeAt(exerciseIndex);
    });
  }

  void _updateSet(int exerciseIndex, int setIndex, WorkoutSet updatedSet) {
    final target = _activeExercises[exerciseIndex];
    final wasCompleted = target.sets[setIndex].isCompleted;
    final isCardio = _isCardioExercise(target.exerciseId);
    final isBodyweight = _isBodyweightExercise(target.exerciseId);

    // 防呆檢查：有氧必須有時間與距離；徒手動作必須有次數/秒數；負重動作重量與次數皆不可為 0
    if (!wasCompleted && updatedSet.isCompleted) {
      if (isCardio) {
        if ((updatedSet.durationMinutes ?? 0) <= 0 ||
            (updatedSet.distanceKm ?? 0) <= 0) {
          HapticFeedback.vibrate();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('請先填入有效的「時間（分鐘）」與「距離（km）」再勾選完成喔！'),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }
      } else if (isBodyweight) {
        if (updatedSet.reps <= 0) {
          HapticFeedback.vibrate();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('請先填入次數或秒數（不可為 0）再勾選完成！'),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }
      } else {
        if (updatedSet.weight <= 0 || updatedSet.reps <= 0) {
          HapticFeedback.vibrate();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('請先填入重量與次數（不可為 0），才能勾選完成這組喔！'),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }
      }
    }

    // 有氧組別自動計算消耗熱量
    var finalSet = updatedSet;
    if (isCardio) {
      final bodyW = widget.gymProvider.latestBodyWeight?.weightKg ?? 70.0;
      final kcal = FitnessCalculator.estimateTreadmillCaloriesByDistance(
        bodyWeightKg: bodyW,
        distanceKm: updatedSet.distanceKm ?? 0,
        inclinePercent: updatedSet.inclinePercent ?? 0,
        durationMinutes: updatedSet.durationMinutes ?? 0,
      );
      finalSet = updatedSet.copyWith(caloriesKcal: kcal, reps: 1);
    }

    final updatedSets = [...target.sets];
    updatedSets[setIndex] = finalSet;
    setState(() {
      _activeExercises[exerciseIndex] = target.copyWith(sets: updatedSets);
    });

    if (!wasCompleted &&
        finalSet.isCompleted &&
        widget.gymProvider.settings.autoStartRestTimer) {
      widget.gymProvider.startRestTimer(null, target.exerciseId);
    }
  }

  /// 即時判定某組是否突破歷史 PR（暖身組不計入 PR，含本次訓練前面已勾選的正式組）
  bool _isSetLivePR(int exerciseIndex, int setIndex, WorkoutSet currentSet) {
    if (currentSet.isWarmup || currentSet.weight <= 0 || currentSet.reps <= 0) {
      return false;
    }
    final exercise = _activeExercises[exerciseIndex];
    var bestPR = widget.gymProvider.getPRForExercise(exercise.exerciseId);

    for (int i = 0; i < setIndex; i++) {
      final earlier = exercise.sets[i];
      if (!earlier.isCompleted ||
          earlier.isWarmup ||
          earlier.weight <= 0 ||
          earlier.reps <= 0) {
        continue;
      }
      final eval = FitnessCalculator.evaluatePR(
        weight: earlier.weight,
        unit: earlier.unit,
        reps: earlier.reps,
        existingPR: bestPR,
      );
      if (eval.isPR) {
        bestPR = PersonalRecord(
          exerciseId: exercise.exerciseId,
          maxWeightKg: eval.beatMaxWeight
              ? eval.weightKg
              : (bestPR?.maxWeightKg ?? 0),
          maxWeightReps:
              eval.beatMaxWeight ? earlier.reps : (bestPR?.maxWeightReps ?? 0),
          estimated1RMKg: eval.beatEstimated1RM
              ? eval.estimated1RMKg
              : (bestPR?.estimated1RMKg ?? 0),
          achievedAt: DateTime.now(),
        );
      }
    }

    return FitnessCalculator.evaluatePR(
      weight: currentSet.weight,
      unit: currentSet.unit,
      reps: currentSet.reps,
      existingPR: bestPR,
    ).isPR;
  }

  Future<void> _finishWorkout() async {
    FocusScope.of(context).unfocus();
    final completedCount = _completedSetsCount;
    final totalCount = _activeExercises.fold(
      0,
      (sum, ex) => sum + ex.sets.length,
    );

    if (completedCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請至少勾選完成一組訓練再儲存紀錄喔！')),
      );
      return;
    }

    // 防誤按確認視窗
    final confirmFinish = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('結束並儲存訓練？'),
        content: Text(
          '目前已完成 $completedCount / $totalCount 組，訓練時間 ${_formatDuration(_elapsedSeconds)}。\n\n確定要結束本次訓練並寫入紀錄嗎？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('繼續訓練'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('確定儲存'),
          ),
        ],
      ),
    );
    if (confirmFinish != true) return;

    final session = WorkoutSession(
      id: _newId('session'),
      date: _startTime ?? DateTime.now(),
      routineName: _routineName,
      durationSeconds: _elapsedSeconds,
      exercises: _activeExercises,
    );

    final shouldAskSaveRoutine =
        _hasModifiedRoutine && _activeExercises.isNotEmpty;
    final originalRoutineId = _startedRoutineId;
    final originalRoutineName = _routineName;
    final savedExercisesSnapshot = [..._activeExercises];

    final saved = await widget.gymProvider.saveWorkoutSession(session);
    _elapsedTimer?.cancel();
    widget.gymProvider.stopRestTimer();

    if (!mounted) return;
    setState(() {
      _isWorkoutActive = false;
      _startedRoutineId = null;
      _hasModifiedRoutine = false;
      _activeExercises = [];
      _elapsedSeconds = 0;
    });

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('訓練完成！'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('課表：${saved.routineName}'),
            Text('完成組數：${saved.completedSetsCount} 組'),
            Text(
              '總訓練量：${FitnessCalculator.roundToDecimals(saved.totalVolumeKg)} kg',
            ),
            if (saved.prCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '本次共突破 ${saved.prCount} 項個人最佳紀錄（PR）！',
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final report = FitnessCalculator.formatWorkoutReportText(
                saved,
                bodyWeightKg:
                    widget.gymProvider.latestBodyWeight?.weightKg ?? 70.0,
              );
              await Clipboard.setData(ClipboardData(text: report));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('已複製今日訓練戰報到剪貼簿！')),
                );
              }
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('複製戰報'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('太棒了'),
          ),
        ],
      ),
    );

    if (shouldAskSaveRoutine && mounted) {
      await _askSaveAsRoutineDialog(
        originalRoutineId: originalRoutineId,
        originalRoutineName: originalRoutineName,
        exercises: savedExercisesSnapshot,
      );
    }
  }

  Future<void> _askSaveAsRoutineDialog({
    required String? originalRoutineId,
    required String originalRoutineName,
    required List<WorkoutExercise> exercises,
  }) async {
    final nameCtrl = TextEditingController(
      text: originalRoutineId == null
          ? '我的自訂課表'
          : '$originalRoutineName（調整版）',
    );
    final items = [
      for (final ex in exercises)
        RoutineItem(
          exerciseId: ex.exerciseId,
          targetSets: ex.sets.isNotEmpty ? ex.sets.length : 3,
        ),
    ];

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('儲存為新課表？'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              originalRoutineId == null
                  ? '您剛剛使用空白訓練完成了 ${items.length} 個動作，要將這套組合存成新課表嗎？'
                  : '您剛剛調整了課表的動作或組數，要將這次的組合存成課表嗎？',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: '課表名稱',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('skip'),
            child: const Text('不用了'),
          ),
          if (originalRoutineId != null)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('update'),
              child: const Text('更新原課表'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('new'),
            child: const Text('存成新課表'),
          ),
        ],
      ),
    );

    if (choice == 'new') {
      final name = nameCtrl.text.trim();
      await widget.gymProvider.addRoutine(
        name: name.isNotEmpty ? name : '我的自訂課表',
        items: items,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已新增課表「${name.isNotEmpty ? name : '我的自訂課表'}」！')),
        );
      }
    } else if (choice == 'update' && originalRoutineId != null) {
      Routine? found;
      for (final r in widget.gymProvider.routines) {
        if (r.id == originalRoutineId) {
          found = r;
          break;
        }
      }
      if (found != null) {
        await widget.gymProvider.updateRoutine(found.copyWith(items: items));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已更新原課表「${found.name}」！')),
          );
        }
      }
    }

    nameCtrl.dispose();
  }

  Future<void> _discardWorkout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('放棄本次訓練？'),
        content: const Text('目前尚未儲存的組數將會清除，確定要放棄嗎？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('繼續訓練'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('放棄'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    _elapsedTimer?.cancel();
    widget.gymProvider.stopRestTimer();
    setState(() {
      _isWorkoutActive = false;
      _activeExercises = [];
      _elapsedSeconds = 0;
    });
  }

  int get _completedSetsCount => _activeExercises.fold(
        0,
        (sum, ex) => sum + ex.sets.where((s) => s.isCompleted).length,
      );

  double get _currentCalories {
    final bodyW = widget.gymProvider.latestBodyWeight?.weightKg ?? 70.0;
    double cardioKcal = 0.0;
    int strengthSets = 0;

    for (final ex in _activeExercises) {
      if (_isCardioExercise(ex.exerciseId)) {
        for (final s in ex.sets) {
          if (s.isCompleted) {
            cardioKcal += s.caloriesKcal ??
                FitnessCalculator.estimateTreadmillCaloriesByDistance(
                  bodyWeightKg: bodyW,
                  distanceKm: s.distanceKm ?? 0,
                  inclinePercent: s.inclinePercent ?? 0,
                  durationMinutes: s.durationMinutes ?? 0,
                );
          }
        }
      } else {
        strengthSets += ex.sets.where((s) => s.isCompleted).length;
      }
    }

    return cardioKcal +
        FitnessCalculator.estimateStrengthWorkoutCalories(
          bodyWeightKg: bodyW,
          elapsedSeconds: _elapsedSeconds,
          completedSetsCount: strengthSets,
        );
  }

  String _formatDuration(int totalSeconds) {
    final hrs = totalSeconds ~/ 3600;
    final mins = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    if (hrs > 0) return '$hrs:$mins:$secs';
    return '$mins:$secs';
  }

  String _newId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}';

  @override
  Widget build(BuildContext context) {
    if (!_isWorkoutActive) {
      return _buildStartView(context);
    }
    return _buildActiveWorkoutView(context);
  }

  Widget _buildStartView(BuildContext context) {
    final routines = widget.gymProvider.routines;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('今日訓練'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _openRestTimer,
            tooltip: '休息計時器',
            icon: const Icon(Icons.timer_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilledButton.icon(
            onPressed: _startBlankWorkout,
            icon: const Icon(Icons.add),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text('空白開始自由訓練'),
            ),
          ),
          const SizedBox(height: 16),
          _MuscleRecoveryCard(
            recoveryList: widget.gymProvider.muscleRecoveryList,
          ),
          const SizedBox(height: 20),
          Text(
            '選擇課表開練',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          if (routines.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('目前沒有課表，您可以先到「課表動作」分頁新增，或直接點上方空白開始。'),
              ),
            )
          else
            for (final routine in routines)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    routine.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${routine.items.length} 個動作${routine.notes.isNotEmpty ? ' • ${routine.notes}' : ''}',
                  ),
                  trailing: Icon(
                    Icons.play_circle_fill,
                    size: 36,
                    color: colorScheme.primary,
                  ),
                  onTap: () => _startFromRoutine(routine),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildActiveWorkoutView(BuildContext context) {
    final isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            children: [
              Text(
                _routineName,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              Text(
                '進行中 ${_formatDuration(_elapsedSeconds)} • 約 ${_currentCalories.round()} kcal',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          leading: IconButton(
            onPressed: _discardWorkout,
            tooltip: '放棄訓練',
            icon: const Icon(Icons.close),
          ),
          actions: [
            IconButton(
              onPressed: _openRestTimer,
              tooltip: '組間休息計時器',
              icon: const Icon(Icons.timer_outlined),
            ),
            TextButton(
              onPressed: _finishWorkout,
              child: const Text(
                '完成',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            if (widget.gymProvider.isRestTimerVisible)
              _MiniRestTimerBar(
                gymProvider: widget.gymProvider,
                onExpand: _openRestTimer,
              ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                children: [
                  if (_activeExercises.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text('目前尚未加入動作，請點右下角「新增動作」按鈕！'),
                        ),
                      ),
                    ),
                  for (int exIdx = 0; exIdx < _activeExercises.length; exIdx++)
                    _buildExerciseCard(context, exIdx, _activeExercises[exIdx]),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _finishWorkout,
                    icon: const Icon(Icons.check),
                    label: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Text('完成並儲存訓練紀錄'),
                    ),
                  ),
                ],
              ),
            ),
            if (isKeyboardOpen)
              Container(
                width: double.infinity,
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => FocusScope.of(context).unfocus(),
                    icon: const Icon(Icons.keyboard_hide, size: 18),
                    label: const Text('收起數字鍵盤'),
                  ),
                ),
              ),
          ],
        ),
        floatingActionButton: isKeyboardOpen
            ? null
            : FloatingActionButton.extended(
                onPressed: _addExerciseToWorkout,
                icon: const Icon(Icons.add),
                label: const Text('新增動作'),
              ),
      ),
    );
  }

  Future<void> _pickExerciseRestSeconds(
    String exerciseId,
    String exerciseName,
  ) async {
    final current = widget.gymProvider.getRestSecondsForExercise(exerciseId);
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('設定「$exerciseName」休息秒數'),
        children: [
          for (final sec in const [30, 45, 60, 90, 120, 150, 180])
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(sec),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('$sec 秒'),
                  if (current == sec)
                    Icon(
                      Icons.check,
                      color: Theme.of(ctx).colorScheme.primary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked != null) {
      await widget.gymProvider.setExerciseRestSeconds(exerciseId, picked);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已記憶「$exerciseName」專屬休息時間為 $picked 秒'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _editExerciseNote(Exercise exerciseInfo) async {
    final ctrl = TextEditingController(text: exerciseInfo.notes);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${exerciseInfo.name} 器材備忘'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: '例如：座椅高度第 4 格、握距中、插銷第 5 格',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('儲存備忘'),
          ),
        ],
      ),
    );
    if (saved == true) {
      await widget.gymProvider.updateExercise(
        exerciseInfo.copyWith(notes: ctrl.text.trim()),
      );
    }
    ctrl.dispose();
  }

  Widget _buildExerciseCard(
    BuildContext context,
    int exerciseIndex,
    WorkoutExercise exercise,
  ) {
    final pr = widget.gymProvider.getPRForExercise(exercise.exerciseId);
    final exerciseInfo =
        widget.gymProvider.findExerciseById(exercise.exerciseId);
    final isCardio = exerciseInfo?.category == ExerciseCategory.cardio;
    final isPlank = _isDurationBasedCore(exercise.exerciseId);
    final isBodyweight = _isBodyweightExercise(exercise.exerciseId);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ExerciseEquipmentBadge(
                  exerciseName: exercise.exerciseName,
                  category: exerciseInfo?.category ?? ExerciseCategory.chest,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.exerciseName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      if (pr != null && !isCardio)
                        Text(
                          '最佳：${FitnessCalculator.roundToDecimals(pr.maxWeightKg)} kg • 1RM ${FitnessCalculator.roundToDecimals(pr.estimated1RMKg)} kg',
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      else if (isCardio)
                        Text(
                          '有氧器材（設定坡度、時間與距離）',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (exerciseInfo != null && exerciseInfo.notes.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '📝 ${exerciseInfo.notes}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      if (!isCardio)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => _pickExerciseRestSeconds(
                              exercise.exerciseId,
                              exercise.exerciseName,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '⏱ 休 ${widget.gymProvider.getRestSecondsForExercise(exercise.exerciseId)}s（點此記憶調整）',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (exerciseInfo != null)
                  IconButton(
                    onPressed: () => _editExerciseNote(exerciseInfo),
                    tooltip: '器材刻度備忘',
                    icon: const Icon(Icons.edit_note),
                  ),
                IconButton(
                  onPressed: () => _replaceExercise(exerciseIndex),
                  tooltip: '變更動作',
                  icon: const Icon(Icons.swap_horiz),
                ),
                IconButton(
                  onPressed: () => _removeExercise(exerciseIndex),
                  tooltip: '移除動作',
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            const Divider(),
            if (isCardio) ...[
              for (int setIdx = 0; setIdx < exercise.sets.length; setIdx++)
                _CardioSetRow(
                  key: ValueKey(exercise.sets[setIdx].id),
                  workoutSet: exercise.sets[setIdx],
                  bodyWeightKg:
                      widget.gymProvider.latestBodyWeight?.weightKg ?? 70.0,
                  onChanged: (updated) =>
                      _updateSet(exerciseIndex, setIdx, updated),
                ),
            ] else ...[
              for (int setIdx = 0; setIdx < exercise.sets.length; setIdx++)
                _WorkoutSetRow(
                  key: ValueKey(exercise.sets[setIdx].id),
                  setNumber: setIdx + 1,
                  hasFollowingSets: setIdx < exercise.sets.length - 1,
                  isBodyweight: isBodyweight,
                  isDurationReps: isPlank,
                  workoutSet: exercise.sets[setIdx],
                  isPR: exercise.sets[setIdx].isCompleted &&
                      _isSetLivePR(
                        exerciseIndex,
                        setIdx,
                        exercise.sets[setIdx],
                      ),
                  onChanged: (updated) =>
                      _updateSet(exerciseIndex, setIdx, updated),
                  onCopyToFollowing: () =>
                      _copySetToFollowing(exerciseIndex, setIdx),
                  onDelete: () => _removeSet(exerciseIndex, setIdx),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () => _addSet(exerciseIndex),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('新增一組'),
                  ),
                  TextButton.icon(
                    onPressed: () => _batchApplyToExercise(exerciseIndex),
                    icon: const Icon(Icons.auto_fix_high, size: 18),
                    label: const Text('統一設定全部組數'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 肌肉修復提醒與各部位疲勞程度看板
class _MuscleRecoveryCard extends StatelessWidget {
  final List<MuscleRecoveryInfo> recoveryList;

  const _MuscleRecoveryCard({required this.recoveryList});

  @override
  Widget build(BuildContext context) {
    final readyNames = recoveryList
        .where((r) => r.category != ExerciseCategory.cardio && r.isReady)
        .map((r) => r.category.label)
        .toList();

    final fatigued = recoveryList.where((r) => r.fatiguePercent > 0).toList();

    return Card(
      child: ExpansionTile(
        initiallyExpanded: fatigued.isNotEmpty,
        leading: const Icon(Icons.bolt, color: Colors.green),
        title: const Text(
          '肌肉修復與疲勞狀態',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          readyNames.isEmpty
              ? '各部位皆在修復中，建議輕度活動或休息'
              : '今日已恢復可開練：${readyNames.join('、')}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        children: [
          for (final item in recoveryList)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.category.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        item.isReady
                            ? '恢復 ${item.recoveryPercent}%（可開練）'
                            : '疲勞 ${item.fatiguePercent}% • 約 ${item.hoursRemaining} 小時後恢復',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: item.isReady
                              ? Colors.green
                              : (item.isRecovering
                                  ? Colors.orange.shade700
                                  : Colors.red),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: item.recoveryPercent / 100.0,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(4),
                    color: item.isReady
                        ? Colors.green
                        : (item.isRecovering
                            ? Colors.orange
                            : Colors.red),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 常駐迷你休息倒數條（不遮擋輸入下一組重量與次數）
class _MiniRestTimerBar extends StatelessWidget {
  final GymProvider gymProvider;
  final VoidCallback onExpand;

  const _MiniRestTimerBar({
    required this.gymProvider,
    required this.onExpand,
  });

  String _formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final remaining = gymProvider.restRemainingSeconds;
    final isRunning = gymProvider.isRestTimerRunning;
    final isLastFive = isRunning && remaining > 0 && remaining <= 5;
    final isDone = !isRunning && remaining == 0;
    final colorScheme = Theme.of(context).colorScheme;

    final bgColor = isLastFive
        ? colorScheme.errorContainer
        : (isDone
            ? colorScheme.primaryContainer
            : colorScheme.secondaryContainer);
    final fgColor = isLastFive
        ? colorScheme.onErrorContainer
        : (isDone
            ? colorScheme.onPrimaryContainer
            : colorScheme.onSecondaryContainer);

    return Material(
      color: bgColor,
      child: InkWell(
        onTap: onExpand,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Icon(Icons.timer, size: 20, color: fgColor),
              const SizedBox(width: 8),
              Text(
                isDone ? '休息結束！' : _formatTime(remaining),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: fgColor,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => gymProvider.adjustRestTimer(-15),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: fgColor,
                ),
                child: const Text('-15s'),
              ),
              TextButton(
                onPressed: () => gymProvider.adjustRestTimer(15),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: fgColor,
                ),
                child: const Text('+15s'),
              ),
              IconButton(
                onPressed: isRunning
                    ? gymProvider.pauseRestTimer
                    : (remaining > 0
                        ? gymProvider.resumeRestTimer
                        : () => gymProvider.startRestTimer()),
                visualDensity: VisualDensity.compact,
                color: fgColor,
                icon: Icon(isRunning ? Icons.pause : Icons.play_arrow),
              ),
              IconButton(
                onPressed: gymProvider.stopRestTimer,
                visualDensity: VisualDensity.compact,
                color: fgColor,
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkoutSetRow extends StatefulWidget {
  final int setNumber;
  final bool hasFollowingSets;
  final bool isBodyweight;
  final bool isDurationReps;
  final WorkoutSet workoutSet;
  final bool isPR;
  final ValueChanged<WorkoutSet> onChanged;
  final VoidCallback onCopyToFollowing;
  final VoidCallback onDelete;

  const _WorkoutSetRow({
    super.key,
    required this.setNumber,
    required this.hasFollowingSets,
    this.isBodyweight = false,
    this.isDurationReps = false,
    required this.workoutSet,
    required this.isPR,
    required this.onChanged,
    required this.onCopyToFollowing,
    required this.onDelete,
  });

  @override
  State<_WorkoutSetRow> createState() => _WorkoutSetRowState();
}

class _WorkoutSetRowState extends State<_WorkoutSetRow> {
  late final TextEditingController _weightController;
  late final TextEditingController _repsController;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(
      text: widget.workoutSet.weight > 0
          ? _formatWeightText(widget.workoutSet.weight)
          : '',
    );
    _repsController = TextEditingController(
      text: widget.workoutSet.reps > 0 ? widget.workoutSet.reps.toString() : '',
    );
  }

  @override
  void didUpdateWidget(covariant _WorkoutSetRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutSet.weight != widget.workoutSet.weight) {
      final newText = widget.workoutSet.weight > 0
          ? _formatWeightText(widget.workoutSet.weight)
          : '';
      if (_weightController.text != newText) {
        _weightController.text = newText;
      }
    }
    if (oldWidget.workoutSet.reps != widget.workoutSet.reps) {
      final newRepsText =
          widget.workoutSet.reps > 0 ? widget.workoutSet.reps.toString() : '';
      if (_repsController.text != newRepsText) {
        _repsController.text = newRepsText;
      }
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    super.dispose();
  }

  String _formatWeightText(double w) {
    if (w == w.roundToDouble()) return w.toInt().toString();
    return w.toStringAsFixed(1);
  }

  void _toggleUnit() {
    final current = widget.workoutSet;
    final nextUnit =
        current.unit == WeightUnit.kg ? WeightUnit.lbs : WeightUnit.kg;
    widget.onChanged(current.copyWith(unit: nextUnit));
  }

  void _adjustWeight(double delta) {
    HapticFeedback.selectionClick();
    final maxWeight =
        widget.workoutSet.unit == WeightUnit.kg ? 150.0 : 330.0;
    final next = (widget.workoutSet.weight + delta).clamp(0.0, maxWeight);
    final rounded = (next * 10).round() / 10.0;
    _weightController.text = rounded > 0 ? _formatWeightText(rounded) : '';
    widget.onChanged(widget.workoutSet.copyWith(weight: rounded));
  }

  void _adjustReps(int delta) {
    HapticFeedback.selectionClick();
    final maxReps = widget.isDurationReps ? 600 : 100;
    final next = (widget.workoutSet.reps + delta).clamp(0, maxReps);
    _repsController.text = next > 0 ? next.toString() : '';
    widget.onChanged(widget.workoutSet.copyWith(reps: next));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.workoutSet;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: s.isCompleted
            ? colorScheme.primaryContainer.withValues(alpha: 0.25)
            : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  widget.onChanged(s.copyWith(isWarmup: !s.isWarmup));
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: s.isWarmup
                      ? BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.amber.shade700),
                        )
                      : null,
                  child: Text(
                    s.isWarmup ? 'W' : '${widget.setNumber}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: s.isWarmup ? Colors.amber.shade800 : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _weightController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  decoration: InputDecoration(
                    hintText: widget.isBodyweight ? '負重(可0)' : '重量',
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (val) {
                    final maxWeight = s.unit == WeightUnit.kg ? 150.0 : 330.0;
                    var parsed = double.tryParse(val) ?? 0.0;
                    if (parsed > maxWeight) {
                      parsed = maxWeight;
                      _weightController.text = _formatWeightText(maxWeight);
                      _weightController.selection = TextSelection.fromPosition(
                        TextPosition(offset: _weightController.text.length),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '單組重量上限為 ${maxWeight.toInt()} ${s.unit.label}，已自動調整',
                          ),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    }
                    widget.onChanged(
                      s.copyWith(weight: parsed < 0 ? 0.0 : parsed),
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _toggleUnit,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    s.unit.label,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _repsController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: widget.isDurationReps ? '秒數' : '次數',
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (val) {
                    final maxReps = widget.isDurationReps ? 600 : 100;
                    var parsed = int.tryParse(val) ?? 0;
                    if (parsed > maxReps) {
                      parsed = maxReps;
                      _repsController.text = maxReps.toString();
                      _repsController.selection = TextSelection.fromPosition(
                        TextPosition(offset: _repsController.text.length),
                      );
                    }
                    widget.onChanged(s.copyWith(reps: parsed < 0 ? 0 : parsed));
                  },
                ),
              ),
              if (widget.isPR)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade700,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'PR',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              Checkbox(
                value: s.isCompleted,
                onChanged: (checked) {
                  if (checked == true) {
                    HapticFeedback.lightImpact();
                  }
                  widget.onChanged(s.copyWith(isCompleted: checked ?? false));
                },
              ),
              if (widget.hasFollowingSets)
                IconButton(
                  onPressed: widget.onCopyToFollowing,
                  tooltip: '套用到以下各組',
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 26, minHeight: 26),
                  icon: const Icon(Icons.arrow_downward, size: 17),
                ),
              IconButton(
                onPressed: widget.onDelete,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                icon: const Icon(Icons.remove_circle_outline, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _QuickStepButton(label: '-5', onTap: () => _adjustWeight(-5)),
                _QuickStepButton(
                  label: '-0.5',
                  onTap: () => _adjustWeight(-0.5),
                ),
                _QuickStepButton(
                  label: '+0.5',
                  onTap: () => _adjustWeight(0.5),
                ),
                _QuickStepButton(label: '+5', onTap: () => _adjustWeight(5)),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text('|', style: TextStyle(color: Colors.grey)),
                ),
                _QuickStepButton(label: '-5次', onTap: () => _adjustReps(-5)),
                _QuickStepButton(label: '-1次', onTap: () => _adjustReps(-1)),
                _QuickStepButton(label: '+1次', onTap: () => _adjustReps(1)),
                _QuickStepButton(label: '+5次', onTap: () => _adjustReps(5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardioSetRow extends StatefulWidget {
  final WorkoutSet workoutSet;
  final double bodyWeightKg;
  final ValueChanged<WorkoutSet> onChanged;

  const _CardioSetRow({
    super.key,
    required this.workoutSet,
    required this.bodyWeightKg,
    required this.onChanged,
  });

  @override
  State<_CardioSetRow> createState() => _CardioSetRowState();
}

class _CardioSetRowState extends State<_CardioSetRow> {
  late final TextEditingController _inclineCtrl;
  late final TextEditingController _durationCtrl;
  late final TextEditingController _distanceCtrl;

  @override
  void initState() {
    super.initState();
    _inclineCtrl = TextEditingController(
      text: (widget.workoutSet.inclinePercent ?? 0).toStringAsFixed(1),
    );
    _durationCtrl = TextEditingController(
      text: (widget.workoutSet.durationMinutes ?? 30).toStringAsFixed(0),
    );
    _distanceCtrl = TextEditingController(
      text: (widget.workoutSet.distanceKm ?? 3.0).toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _inclineCtrl.dispose();
    _durationCtrl.dispose();
    _distanceCtrl.dispose();
    super.dispose();
  }

  void _emit({double? incline, double? duration, double? distance}) {
    final nextIncline =
        (incline ?? (double.tryParse(_inclineCtrl.text) ?? 0)).clamp(0.0, 15.0);
    final nextDuration =
        (duration ?? (double.tryParse(_durationCtrl.text) ?? 0))
            .clamp(0.0, 300.0);
    final nextDistance =
        (distance ?? (double.tryParse(_distanceCtrl.text) ?? 0))
            .clamp(0.0, 100.0);

    widget.onChanged(
      widget.workoutSet.copyWith(
        inclinePercent: nextIncline,
        durationMinutes: nextDuration,
        distanceKm: nextDistance,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final incline = widget.workoutSet.inclinePercent ?? 0.0;
    final duration = widget.workoutSet.durationMinutes ?? 0.0;
    final distance = widget.workoutSet.distanceKm ?? 0.0;
    final kcal = FitnessCalculator.estimateTreadmillCaloriesByDistance(
      bodyWeightKg: widget.bodyWeightKg,
      distanceKm: distance,
      inclinePercent: incline,
      durationMinutes: duration,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _inclineCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                decoration: const InputDecoration(
                  labelText: '坡度 (0~15)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _emit(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _durationCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                decoration: const InputDecoration(
                  labelText: '時間 (分)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _emit(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _distanceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                decoration: const InputDecoration(
                  labelText: '距離 (km)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _emit(),
              ),
            ),
            Checkbox(
              value: widget.workoutSet.isCompleted,
              onChanged: (checked) {
                if (checked == true) {
                  HapticFeedback.lightImpact();
                }
                widget.onChanged(
                  widget.workoutSet.copyWith(isCompleted: checked ?? false),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '預估消耗：${kcal.round()} kcal',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            Wrap(
              spacing: 4,
              children: [
                _QuickStepButton(
                  label: '坡+1',
                  onTap: () {
                    final v = (incline + 1).clamp(0.0, 15.0);
                    _inclineCtrl.text = v.toStringAsFixed(1);
                    _emit(incline: v);
                  },
                ),
                _QuickStepButton(
                  label: '時+5分',
                  onTap: () {
                    final v = (duration + 5).clamp(0.0, 300.0);
                    _durationCtrl.text = v.toStringAsFixed(0);
                    _emit(duration: v);
                  },
                ),
                _QuickStepButton(
                  label: '距+0.5',
                  onTap: () {
                    final v = (distance + 0.5).clamp(0.0, 100.0);
                    _distanceCtrl.text = v.toStringAsFixed(1);
                    _emit(distance: v);
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickStepButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickStepButton({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _ExercisePickerSheet extends StatefulWidget {
  final List<Exercise> exercises;
  final String title;

  const _ExercisePickerSheet({
    required this.exercises,
    this.title = '新增訓練動作',
  });

  @override
  State<_ExercisePickerSheet> createState() => _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends State<_ExercisePickerSheet> {
  String _query = '';
  ExerciseCategory? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.exercises.where((ex) {
      final matchesCategory =
          _selectedCategory == null || ex.category == _selectedCategory;
      final matchesQuery =
          _query.isEmpty || ex.name.toLowerCase().contains(_query.toLowerCase());
      return matchesCategory && matchesQuery;
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              widget.title,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: '搜尋動作名稱...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (val) => setState(() => _query = val.trim()),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: const Text('全部'),
                    selected: _selectedCategory == null,
                    onSelected: (_) =>
                        setState(() => _selectedCategory = null),
                  ),
                ),
                for (final cat in ExerciseCategory.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(cat.label),
                      selected: _selectedCategory == cat,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              itemCount: filtered.length,
              itemBuilder: (_, index) {
                final ex = filtered[index];
                return ListTile(
                  leading: ExerciseEquipmentBadge(
                    exerciseName: ex.name,
                    category: ex.category,
                    width: 76,
                    height: 44,
                    tappable: false,
                  ),
                  title: Text(ex.name),
                  subtitle: Text(ex.category.label),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(ctx).pop(ex),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
