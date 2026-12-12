import 'package:flutter/material.dart';

import '../models/exercise.dart';
import '../models/routine.dart';
import '../models/weight_unit.dart';
import '../providers/gym_provider.dart';
import '../services/fitness_calculator.dart';
import '../widgets/exercise_equipment_badge.dart';

/// 分頁二：課表與動作庫管理畫面
class RoutinesExercisesScreen extends StatefulWidget {
  final GymProvider gymProvider;

  const RoutinesExercisesScreen({
    super.key,
    required this.gymProvider,
  });

  @override
  State<RoutinesExercisesScreen> createState() =>
      _RoutinesExercisesScreenState();
}

class _RoutinesExercisesScreenState extends State<RoutinesExercisesScreen> {
  String _searchQuery = '';
  ExerciseCategory? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('課表與動作庫'),
          centerTitle: true,
          bottom: const TabBar(
            tabs: [
              Tab(text: '我的課表'),
              Tab(text: '動作庫'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildRoutinesTab(context),
            _buildExercisesTab(context),
          ],
        ),
      ),
    );
  }

  // -------------------- 我的課表分頁 --------------------

  Widget _buildRoutinesTab(BuildContext context) {
    final routines = widget.gymProvider.routines;

    return Scaffold(
      body: routines.isEmpty
          ? const Center(child: Text('目前沒有課表，請點右下角按鈕新增。'))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: routines.length,
              itemBuilder: (_, index) {
                final routine = routines[index];
                final exerciseNames = routine.items
                    .map((item) =>
                        widget.gymProvider
                            .findExerciseById(item.exerciseId)
                            ?.name ??
                        '已刪除動作')
                    .join('、');

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    title: Text(
                      routine.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      routine.items.isEmpty
                          ? '尚未加入動作'
                          : '${routine.items.length} 個動作：$exerciseNames',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: '編輯課表',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () =>
                              _openRoutineEditor(context, existing: routine),
                        ),
                        IconButton(
                          tooltip: '刪除課表',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmDeleteRoutine(routine),
                        ),
                      ],
                    ),
                    onTap: () =>
                        _openRoutineEditor(context, existing: routine),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openRoutineEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('新增課表'),
      ),
    );
  }

  Future<void> _openRoutineEditor(
    BuildContext context, {
    Routine? existing,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _RoutineEditorPage(
          gymProvider: widget.gymProvider,
          existing: existing,
        ),
      ),
    );
  }

  Future<void> _confirmDeleteRoutine(Routine routine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('刪除課表'),
        content: Text('確定要刪除「${routine.name}」嗎？此動作不會刪除已完成的訓練紀錄。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.gymProvider.deleteRoutine(routine.id);
    }
  }

  // -------------------- 動作庫分頁 --------------------

  Widget _buildExercisesTab(BuildContext context) {
    final filtered = widget.gymProvider.exercises.where((ex) {
      final matchCat =
          _selectedCategory == null || ex.category == _selectedCategory;
      final matchQuery = _searchQuery.isEmpty ||
          ex.name.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchCat && matchQuery;
    }).toList();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: '搜尋動作名稱...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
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
          const Divider(height: 8),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('找不到符合條件的動作'))
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: filtered.length,
                    itemBuilder: (_, index) {
                      final ex = filtered[index];
                      final pr = widget.gymProvider.getPRForExercise(ex.id);
                      return ListTile(
                        leading: ExerciseEquipmentBadge(
                          exerciseName: ex.name,
                          category: ex.category,
                          width: 76,
                          height: 44,
                        ),
                        title: Text(ex.name),
                        subtitle: Text(
                          pr == null
                              ? '${ex.category.label}${ex.isCustom ? ' • 自訂' : ''}'
                              : '${ex.category.label} • PR: ${FitnessCalculator.roundToDecimals(pr.maxWeightKg)} kg (1RM ${FitnessCalculator.roundToDecimals(pr.estimated1RMKg)} kg)',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: '編輯動作',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  _openExerciseDialog(existing: ex),
                            ),
                            IconButton(
                              tooltip: '刪除動作',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _confirmDeleteExercise(ex),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openExerciseDialog(),
        icon: const Icon(Icons.add),
        label: const Text('新增動作'),
      ),
    );
  }

  Future<void> _openExerciseDialog({Exercise? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    var selectedCategory = existing?.category ?? ExerciseCategory.chest;
    var selectedUnit = existing?.defaultUnit ?? WeightUnit.kg;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? '新增動作' : '編輯動作'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: '動作名稱',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ExerciseCategory>(
                  initialValue: selectedCategory,
                  decoration: const InputDecoration(
                    labelText: '肌群分類',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final cat in ExerciseCategory.values)
                      DropdownMenuItem(value: cat, child: Text(cat.label)),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedCategory = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<WeightUnit>(
                  initialValue: selectedUnit,
                  decoration: const InputDecoration(
                    labelText: '預設單位',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: WeightUnit.kg, child: Text('kg')),
                    DropdownMenuItem(value: WeightUnit.lbs, child: Text('lbs')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setDialogState(() => selectedUnit = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: '備註（選填）',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) return;
                Navigator.of(ctx).pop(true);
              },
              child: const Text('儲存'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      if (existing == null) {
        await widget.gymProvider.addExercise(
          name: nameCtrl.text.trim(),
          category: selectedCategory,
          defaultUnit: selectedUnit,
          notes: notesCtrl.text.trim(),
        );
      } else {
        await widget.gymProvider.updateExercise(
          existing.copyWith(
            name: nameCtrl.text.trim(),
            category: selectedCategory,
            defaultUnit: selectedUnit,
            notes: notesCtrl.text.trim(),
          ),
        );
      }
    }

    nameCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _confirmDeleteExercise(Exercise ex) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('刪除動作'),
        content: Text('確定要刪除「${ex.name}」嗎？這也會將它從現有課表中移除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.gymProvider.deleteExercise(ex.id);
    }
  }
}

/// 課表新增／編輯頁面
class _RoutineEditorPage extends StatefulWidget {
  final GymProvider gymProvider;
  final Routine? existing;

  const _RoutineEditorPage({
    required this.gymProvider,
    this.existing,
  });

  @override
  State<_RoutineEditorPage> createState() => _RoutineEditorPageState();
}

class _RoutineEditorPageState extends State<_RoutineEditorPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _notesController;
  late List<RoutineItem> _items;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _notesController =
        TextEditingController(text: widget.existing?.notes ?? '');
    _items = [...(widget.existing?.items ?? const <RoutineItem>[])];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _addExerciseItem() async {
    final exercises = widget.gymProvider.exercises;
    var query = '';
    ExerciseCategory? selectedCategory;

    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = exercises.where((ex) {
            final matchCat =
                selectedCategory == null || ex.category == selectedCategory;
            final matchQuery = query.isEmpty ||
                ex.name.toLowerCase().contains(query.toLowerCase());
            return matchCat && matchQuery;
          }).toList();

          return DraggableScrollableSheet(
            initialChildSize: 0.8,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder: (_, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: '搜尋要加入課表的動作...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (val) =>
                        setSheetState(() => query = val.trim()),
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
                          selected: selectedCategory == null,
                          onSelected: (_) =>
                              setSheetState(() => selectedCategory = null),
                        ),
                      ),
                      for (final cat in ExerciseCategory.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text(cat.label),
                            selected: selectedCategory == cat,
                            onSelected: (_) =>
                                setSheetState(() => selectedCategory = cat),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    controller: scrollCtrl,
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
                        trailing: const Icon(Icons.add_circle_outline),
                        onTap: () => Navigator.of(ctx).pop(ex),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked == null) return;
    setState(() {
      _items = [..._items, RoutineItem(exerciseId: picked.id, targetSets: 3)];
    });
  }

  Future<void> _saveRoutine() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請輸入課表名稱')),
      );
      return;
    }

    if (widget.existing == null) {
      await widget.gymProvider.addRoutine(
        name: name,
        items: _items,
        notes: _notesController.text.trim(),
      );
    } else {
      await widget.gymProvider.updateRoutine(
        widget.existing!.copyWith(
          name: name,
          items: _items,
          notes: _notesController.text.trim(),
        ),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? '新增課表' : '編輯課表'),
        actions: [
          TextButton(
            onPressed: _saveRoutine,
            child: const Text(
              '儲存',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: '課表名稱（例如：推力日 Push）',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesController,
            decoration: const InputDecoration(
              labelText: '課表備註（選填）',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '課表動作清單（${_items.length}）',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              TextButton.icon(
                onPressed: _addExerciseItem,
                icon: const Icon(Icons.add),
                label: const Text('加入動作'),
              ),
            ],
          ),
          const Divider(),
          if (_items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('尚未加入動作，請點右上方「加入動作」。')),
            )
          else
            for (int i = 0; i < _items.length; i++)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    widget.gymProvider
                            .findExerciseById(_items[i].exerciseId)
                            ?.name ??
                        '未知動作',
                  ),
                  subtitle: Text('預設組數：${_items[i].targetSets} 組'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: _items[i].targetSets > 1
                            ? () {
                                setState(() {
                                  _items[i] = _items[i].copyWith(
                                    targetSets: _items[i].targetSets - 1,
                                  );
                                });
                              }
                            : null,
                      ),
                      Text('${_items[i].targetSets}'),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () {
                          setState(() {
                            _items[i] = _items[i].copyWith(
                              targetSets: _items[i].targetSets + 1,
                            );
                          });
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          setState(() {
                            _items = [..._items]..removeAt(i);
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
