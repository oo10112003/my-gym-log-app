import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/workout_session.dart';
import '../providers/gym_provider.dart';
import '../services/fitness_calculator.dart';

/// 分頁三：歷史訓練紀錄與跑步機熱量估算工具
class HistoryToolsScreen extends StatefulWidget {
  final GymProvider gymProvider;

  const HistoryToolsScreen({
    super.key,
    required this.gymProvider,
  });

  @override
  State<HistoryToolsScreen> createState() => _HistoryToolsScreenState();
}

class _HistoryToolsScreenState extends State<HistoryToolsScreen> {
  late final TextEditingController _weightController;
  late final TextEditingController _speedController;
  late final TextEditingController _inclineController;
  late final TextEditingController _durationController;

  double _estimatedKcal = 0.0;

  @override
  void initState() {
    super.initState();
    final latestWeight = widget.gymProvider.latestBodyWeight?.weightKg ?? 70.0;
    _weightController =
        TextEditingController(text: latestWeight.toStringAsFixed(1));
    _speedController = TextEditingController(text: '6.0');
    _inclineController = TextEditingController(text: '3.0');
    _durationController = TextEditingController(text: '30');
    _recalculateCalories();
  }

  @override
  void dispose() {
    _weightController.dispose();
    _speedController.dispose();
    _inclineController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _recalculateCalories() {
    final weight = double.tryParse(_weightController.text) ?? 0.0;
    final speed = double.tryParse(_speedController.text) ?? 0.0;
    final incline = double.tryParse(_inclineController.text) ?? 0.0;
    final duration = double.tryParse(_durationController.text) ?? 0.0;

    setState(() {
      _estimatedKcal = FitnessCalculator.estimateTreadmillCalories(
        bodyWeightKg: weight,
        speedKmh: speed,
        inclinePercent: incline,
        durationMinutes: duration,
      );
    });
  }

  String _formatDuration(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    if (mins == 0) return '$secs 秒';
    return '$mins 分 $secs 秒';
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('紀錄與工具'),
          centerTitle: true,
          bottom: const TabBar(
            tabs: [
              Tab(text: '訓練紀錄'),
              Tab(text: '跑步機熱量估算'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildHistoryTab(context),
            _buildTreadmillTab(context),
          ],
        ),
      ),
    );
  }

  // -------------------- 訓練紀錄分頁 --------------------

  Widget _buildHistoryTab(BuildContext context) {
    final sessions = widget.gymProvider.workoutSessions;
    final dateFmt = DateFormat('yyyy/MM/dd HH:mm');

    if (sessions.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('目前還沒有任何訓練紀錄，快去「今日訓練」開始第一次訓練吧！'),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sessions.length,
      itemBuilder: (_, index) {
        final session = sessions[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    session.routineName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (session.prCount > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade700,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${session.prCount} PR',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            subtitle: Text(
              '${dateFmt.format(session.date)}\n'
              '完成 ${session.completedSetsCount} 組 • 總容量 ${FitnessCalculator.roundToDecimals(session.totalVolumeKg)} kg • ${_formatDuration(session.durationSeconds)}',
            ),
            isThreeLine: true,
            trailing: IconButton(
              tooltip: '刪除紀錄',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDeleteSession(session),
            ),
            onTap: () => _showSessionDetail(session),
          ),
        );
      },
    );
  }

  Future<void> _showSessionDetail(WorkoutSession session) async {
    final dateFmt = DateFormat('yyyy/MM/dd HH:mm');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              session.routineName,
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              '${dateFmt.format(session.date)} • ${_formatDuration(session.durationSeconds)}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const Divider(height: 24),
            for (final ex in session.exercises) ...[
              Text(
                ex.exerciseName,
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 6),
              for (int i = 0; i < ex.sets.length; i++)
                if (ex.sets[i].isCompleted)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Text('第 ${i + 1} 組：'),
                        Text(
                          '${ex.sets[i].weight} ${ex.sets[i].unit.label} × ${ex.sets[i].reps} 下',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        if (ex.sets[i].isPR)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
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
                      ],
                    ),
                  ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteSession(WorkoutSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('刪除訓練紀錄'),
        content: Text(
          '確定要刪除「${session.routineName}」的訓練紀錄嗎？刪除後系統會自動重新計算所有動作的 PR。',
        ),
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
      await widget.gymProvider.deleteWorkoutSession(session.id);
    }
  }

  // -------------------- 跑步機熱量估算分頁 --------------------

  Widget _buildTreadmillTab(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final latestWeight = widget.gymProvider.latestBodyWeight;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(
                  '預估消耗熱量',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${_estimatedKcal.round()} kcal',
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onPrimaryContainer,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  '採用 ACSM 運動科學步行／跑步代謝公式計算',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                      ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _weightController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
          ],
          decoration: InputDecoration(
            labelText: '體重（kg）',
            helperText: latestWeight != null
                ? '已自動帶入最新紀錄體重：${latestWeight.weightKg} kg'
                : '尚無體重紀錄，預設 70.0 kg',
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => _recalculateCalories(),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _speedController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
          ],
          decoration: const InputDecoration(
            labelText: '跑步機速度（km/h）',
            helperText: '一般快走約 5~6 km/h，慢跑約 7~10 km/h',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => _recalculateCalories(),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _inclineController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
          ],
          decoration: const InputDecoration(
            labelText: '跑步機坡度（Incline %）',
            helperText: '例如：坡度 3 代表 3%，平地請填 0',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => _recalculateCalories(),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _durationController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
          ],
          decoration: const InputDecoration(
            labelText: '運動時間（分鐘）',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => _recalculateCalories(),
        ),
      ],
    );
  }
}
