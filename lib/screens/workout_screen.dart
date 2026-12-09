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
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RestTimerSheet(
        initialSeconds: widget.gymProvider.settings.defaultRestSeconds,
      ),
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
    final updatedSets = [...target.sets];
    updatedSets[setIndex] = updatedSet;
    setState(() {
      _activeExercises[exerciseIndex] = target.copyWith(sets: updatedSets);
    });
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
    setState(() {
      _isWorkoutActive = false;
      _activeExercises = [];
      _elapsedSeconds = 0;
    });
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
          const SizedBox(height: 24),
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
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '進行中 ${_formatDuration(_elapsedSeconds)}',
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        children: [
          for (int exIdx = 0; exIdx < _activeExercises.length; exIdx++)
            _buildExerciseCard(context, exIdx, _activeExercises[exIdx]),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _addExerciseToWorkout,
            icon: const Icon(Icons.add),
            label: const Text('新增訓練動作'),
          ),
          const SizedBox(height: 16),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openRestTimer,
        icon: const Icon(Icons.timer),
        label: const Text('休息計時'),
      ),
    );
  }

  Widget _buildExerciseCard(
    BuildContext context,
    int exerciseIndex,
    WorkoutExercise exercise,
  ) {
    final pr = widget.gymProvider.getPRForExercise(exercise.exerciseId);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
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
                          '歷史最佳：${FitnessCalculator.roundToDecimals(pr.maxWeightKg)} kg • 推算 1RM ${FitnessCalculator.roundToDecimals(pr.estimated1RMKg)} kg',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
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
          ? widget.workoutSet.weight.toString()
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

  void _toggleUnit() {
    final current = widget.workoutSet;
    final nextUnit =
        current.unit == WeightUnit.kg ? WeightUnit.lbs : WeightUnit.kg;
    widget.onChanged(current.copyWith(unit: nextUnit));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.workoutSet;
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 26,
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
                widget.onChanged(s.copyWith(weight: parsed < 0 ? 0.0 : parsed));
              },
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: _toggleUnit,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
              padding: const EdgeInsets.only(left: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.shade700,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'PR',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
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
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            icon: const Icon(Icons.remove_circle_outline, size: 18),
          ),
        ],
      ),
    );
  }
}

class _ExercisePickerSheet extends StatefulWidget {
  final List<Exercise> exercises;

  const _ExercisePickerSheet({required this.exercises});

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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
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
                    onSelected: (_) => setState(() => _selectedCategory = null),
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
                  title: Text(ex.name),
                  subtitle: Text(ex.category.label),
                  trailing: const Icon(Icons.add_circle_outline),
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
