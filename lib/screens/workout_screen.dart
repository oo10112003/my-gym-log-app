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

  void _startBlankWorkout() {
    _beginWorkout(routineName: '自由訓練', exercises: []);
  }

  void _startFromRoutine(Routine routine) {
    final defaultUnit = widget.gymProvider.settings.defaultUnit;
    final exercises = <WorkoutExercise>[];

    for (final item in routine.items) {
      final ex = widget.gymProvider.findExerciseById(item.exerciseId);
      if (ex == null) continue;
      final sets = List.generate(
        item.targetSets,
        (index) => WorkoutSet(
          id: _newId('set_${index}_'),
          weight: 0,
          unit: defaultUnit,
          reps: 0,
        ),
      );
      exercises.add(
        WorkoutExercise(
          exerciseId: ex.id,
          exerciseName: ex.name,
          sets: sets,
        ),
      );
    }

    _beginWorkout(routineName: routine.name, exercises: exercises);
  }

  void _beginWorkout({
    required String routineName,
    required List<WorkoutExercise> exercises,
  }) {
    _elapsedTimer?.cancel();
    setState(() {
      _isWorkoutActive = true;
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
    final exercises = widget.gymProvider.exercises;
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ExercisePickerSheet(exercises: exercises),
    );
    if (picked == null) return;

    final defaultUnit = widget.gymProvider.settings.defaultUnit;
    setState(() {
      _activeExercises = [
        ..._activeExercises,
        WorkoutExercise(
          exerciseId: picked.id,
          exerciseName: picked.name,
          sets: [
            WorkoutSet(
              id: _newId('set'),
              weight: 0,
              unit: defaultUnit,
              reps: 0,
            ),
          ],
        ),
      ];
    });
  }

  /// 變更（替換）目前卡片的訓練動作
  Future<void> _replaceExercise(int exerciseIndex) async {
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
      _activeExercises[exerciseIndex] = target.copyWith(
        exerciseId: picked.id,
        exerciseName: picked.name,
      );
    });
  }

  void _addSet(int exerciseIndex) {
    final target = _activeExercises[exerciseIndex];
    final lastSet = target.sets.isNotEmpty ? target.sets.last : null;
    final newSet = WorkoutSet(
      id: _newId('set'),
      weight: lastSet?.weight ?? 0,
      unit: lastSet?.unit ?? widget.gymProvider.settings.defaultUnit,
      reps: lastSet?.reps ?? 0,
    );
    setState(() {
      _activeExercises[exerciseIndex] = target.copyWith(
        sets: [...target.sets, newSet],
      );
    });
  }

  void _removeSet(int exerciseIndex, int setIndex) {
    final target = _activeExercises[exerciseIndex];
    final updatedSets = [...target.sets]..removeAt(setIndex);
    setState(() {
      _activeExercises[exerciseIndex] = target.copyWith(sets: updatedSets);
    });
  }

  void _removeExercise(int exerciseIndex) {
    setState(() {
      _activeExercises = [..._activeExercises]..removeAt(exerciseIndex);
    });
  }

  void _updateSet(int exerciseIndex, int setIndex, WorkoutSet updatedSet) {
    final target = _activeExercises[exerciseIndex];
    final wasCompleted = target.sets[setIndex].isCompleted;
    final updatedSets = [...target.sets];
    updatedSets[setIndex] = updatedSet;
    setState(() {
      _activeExercises[exerciseIndex] = target.copyWith(sets: updatedSets);
    });

    // 勾選完成一組時，若開啟設定則自動啟動組間休息倒數（支援背景提醒）
    if (!wasCompleted &&
        updatedSet.isCompleted &&
        widget.gymProvider.settings.autoStartRestTimer) {
      widget.gymProvider.startRestTimer();
    }
  }

  /// 即時判定某組是否突破歷史 PR（含本次訓練前面已勾選的組數）
  bool _isSetLivePR(int exerciseIndex, int setIndex, WorkoutSet currentSet) {
    if (currentSet.weight <= 0 || currentSet.reps <= 0) return false;
    final exercise = _activeExercises[exerciseIndex];
    var bestPR = widget.gymProvider.getPRForExercise(exercise.exerciseId);

    for (int i = 0; i < setIndex; i++) {
      final earlier = exercise.sets[i];
      if (!earlier.isCompleted || earlier.weight <= 0 || earlier.reps <= 0) {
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
    final hasAnyCompleted = _activeExercises.any(
      (ex) => ex.sets.any((s) => s.isCompleted),
    );
    if (!hasAnyCompleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請至少勾選完成一組訓練再儲存紀錄喔！')),
      );
      return;
    }

    final session = WorkoutSession(
      id: _newId('session'),
      date: _startTime ?? DateTime.now(),
      routineName: _routineName,
      durationSeconds: _elapsedSeconds,
      exercises: _activeExercises,
    );

    final saved = await widget.gymProvider.saveWorkoutSession(session);
    _elapsedTimer?.cancel();
    widget.gymProvider.stopRestTimer();

    if (!mounted) return;
    setState(() {
      _isWorkoutActive = false;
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
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('太棒了'),
          ),
        ],
      ),
    );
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

  double get _currentCalories =>
      FitnessCalculator.estimateStrengthWorkoutCalories(
        bodyWeightKg: widget.gymProvider.latestBodyWeight?.weightKg ?? 70.0,
        elapsedSeconds: _elapsedSeconds,
        completedSetsCount: _completedSetsCount,
      );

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
    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              _routineName,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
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
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addExerciseToWorkout,
        icon: const Icon(Icons.add),
        label: const Text('新增動作'),
      ),
    );
  }

  Widget _buildExerciseCard(
    BuildContext context,
    int exerciseIndex,
    WorkoutExercise exercise,
  ) {
    final pr = widget.gymProvider.getPRForExercise(exercise.exerciseId);
    final exerciseInfo =
        widget.gymProvider.findExerciseById(exercise.exerciseId);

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
                      if (pr != null)
                        Text(
                          '最佳：${FitnessCalculator.roundToDecimals(pr.maxWeightKg)} kg • 1RM ${FitnessCalculator.roundToDecimals(pr.estimated1RMKg)} kg',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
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
            for (int setIdx = 0; setIdx < exercise.sets.length; setIdx++)
              _WorkoutSetRow(
                key: ValueKey(exercise.sets[setIdx].id),
                setNumber: setIdx + 1,
                workoutSet: exercise.sets[setIdx],
                isPR: exercise.sets[setIdx].isCompleted &&
                    _isSetLivePR(exerciseIndex, setIdx, exercise.sets[setIdx]),
                onChanged: (updated) =>
                    _updateSet(exerciseIndex, setIdx, updated),
                onDelete: () => _removeSet(exerciseIndex, setIdx),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _addSet(exerciseIndex),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('新增一組'),
              ),
            ),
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
  final WorkoutSet workoutSet;
  final bool isPR;
  final ValueChanged<WorkoutSet> onChanged;
  final VoidCallback onDelete;

  const _WorkoutSetRow({
    super.key,
    required this.setNumber,
    required this.workoutSet,
    required this.isPR,
    required this.onChanged,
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
    final next = (widget.workoutSet.weight + delta).clamp(0.0, 9999.0);
    final rounded = (next * 10).round() / 10.0;
    _weightController.text = rounded > 0 ? _formatWeightText(rounded) : '';
    widget.onChanged(widget.workoutSet.copyWith(weight: rounded));
  }

  void _adjustReps(int delta) {
    HapticFeedback.selectionClick();
    final next = (widget.workoutSet.reps + delta).clamp(0, 999);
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
              SizedBox(
                width: 24,
                child: Text(
                  '${widget.setNumber}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _weightController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                  ],
                  decoration: const InputDecoration(
                    hintText: '重量',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (val) {
                    final parsed = double.tryParse(val) ?? 0.0;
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
                  decoration: const InputDecoration(
                    hintText: '次數',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (val) {
                    final parsed = int.tryParse(val) ?? 0;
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
                    size: 40,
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
