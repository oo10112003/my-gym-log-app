import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/exercise.dart';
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
  late final TextEditingController _inclineController;
  late final TextEditingController _durationController;
  late final TextEditingController _distanceController;

  double _estimatedKcal = 0.0;
  double _avgSpeedKmh = 0.0;

  @override
  void initState() {
    super.initState();
    final latestWeight = widget.gymProvider.latestBodyWeight?.weightKg ?? 70.0;
    _weightController =
        TextEditingController(text: latestWeight.toStringAsFixed(1));
    _inclineController = TextEditingController(text: '3.0');
    _durationController = TextEditingController(text: '30');
    _distanceController = TextEditingController(text: '3.0');
    _recalculateCalories();
  }

  @override
  void dispose() {
    _weightController.dispose();
    _inclineController.dispose();
    _durationController.dispose();
    _distanceController.dispose();
    super.dispose();
  }

  void _recalculateCalories() {
    final weight =
        (double.tryParse(_weightController.text) ?? 0.0).clamp(0.0, 100.0);
    final incline =
        (double.tryParse(_inclineController.text) ?? 0.0).clamp(0.0, 15.0);
    final duration =
        (double.tryParse(_durationController.text) ?? 0.0).clamp(0.0, 300.0);
    final distance =
        (double.tryParse(_distanceController.text) ?? 0.0).clamp(0.0, 100.0);

    setState(() {
      _avgSpeedKmh = duration > 0 ? (distance / (duration / 60.0)) : 0.0;
      _estimatedKcal = FitnessCalculator.estimateTreadmillCaloriesByDistance(
        bodyWeightKg: weight,
        distanceKm: distance,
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
    final stats = FitnessCalculator.calculateWeeklyMonthlyStats(
      sessions: sessions,
      exercises: widget.gymProvider.exercises,
    );
    final dateFmt = DateFormat('yyyy/MM/dd HH:mm');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _WeeklyStatsCard(stats: stats),
        const SizedBox(height: 16),
        if (sessions.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('目前還沒有任何訓練紀錄，快去「今日訓練」開始第一次訓練吧！'),
              ),
            ),
          )
        else ...[
          Text(
            '歷史訓練明細（共 ${sessions.length} 筆）',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          for (final session in sessions)
            Card(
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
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
            ),
        ],
      ],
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    session.routineName,
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final report = FitnessCalculator.formatWorkoutReportText(
                      session,
                      bodyWeightKg:
                          widget.gymProvider.latestBodyWeight?.weightKg ?? 70.0,
                    );
                    await Clipboard.setData(ClipboardData(text: report));
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('已複製訓練戰報到剪貼簿！')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('複製戰報'),
                ),
              ],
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
                          ex.sets[i].durationMinutes != null
                              ? '坡度 ${(ex.sets[i].inclinePercent ?? 0).toStringAsFixed(1)}% • ${(ex.sets[i].durationMinutes ?? 0).toStringAsFixed(0)} 分 • ${(ex.sets[i].distanceKm ?? 0).toStringAsFixed(1)} km（約 ${(ex.sets[i].caloriesKcal ?? 0).round()} kcal）'
                              : '${ex.sets[i].isWarmup ? '[熱身] ' : ''}${ex.sets[i].weight} ${ex.sets[i].unit.label} × ${ex.sets[i].reps} 下',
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

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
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
                    '平均時速 ${_avgSpeedKmh.toStringAsFixed(1)} km/h • 採用 ACSM 代謝公式',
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
            controller: _inclineController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            decoration: const InputDecoration(
              labelText: '跑步機坡度刻度（0～15）',
              helperText: '對應商業健身房跑步機面板刻度 0～15（1 級約等於 1% 坡度）',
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
          const SizedBox(height: 14),
          TextField(
            controller: _distanceController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            decoration: const InputDecoration(
              labelText: '跑步距離（公里 km）',
              helperText: '系統會自動依距離與時間換算平均配速並計算熱量',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => _recalculateCalories(),
          ),
        ],
      ),
    );
  }
}

/// 週／月運動量統計卡片（含星期一～日彩色堆疊長條圖、與上週比較、本月運動次數）
class _WeeklyStatsCard extends StatelessWidget {
  final WeeklyMonthlyStats stats;

  const _WeeklyStatsCard({required this.stats});

  Color _categoryColor(ExerciseCategory cat) {
    switch (cat) {
      case ExerciseCategory.chest:
        return Colors.blue;
      case ExerciseCategory.back:
        return Colors.teal;
      case ExerciseCategory.legs:
        return Colors.deepOrange;
      case ExerciseCategory.shoulders:
        return Colors.indigo;
      case ExerciseCategory.biceps:
        return Colors.purple;
      case ExerciseCategory.triceps:
        return Colors.pink;
      case ExerciseCategory.core:
        return Colors.amber.shade700;
      case ExerciseCategory.cardio:
        return Colors.green;
    }
  }

  @override
  Widget build(BuildContext context) {
    const weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];
    final colorScheme = Theme.of(context).colorScheme;

    double maxDayVol = 100.0;
    final barGroups = <BarChartGroupData>[];

    for (int day = 0; day < 7; day++) {
      final catMap = stats.dailyCategoryVolumes[day];
      double runningY = 0.0;
      final stackItems = <BarChartRodStackItem>[];

      for (final cat in ExerciseCategory.values) {
        final vol = catMap[cat] ?? 0.0;
        if (vol > 0) {
          stackItems.add(
            BarChartRodStackItem(
              runningY,
              runningY + vol,
              _categoryColor(cat),
            ),
          );
          runningY += vol;
        }
      }

      if (runningY > maxDayVol) maxDayVol = runningY;

      barGroups.add(
        BarChartGroupData(
          x: day,
          barRods: [
            BarChartRodData(
              toY: runningY,
              width: 20,
              color: Colors.transparent,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              rodStackItems: stackItems,
            ),
          ],
        ),
      );
    }

    final diff = stats.volumeDiffKg;
    final pct = stats.volumeChangePercent;
    final String compareText;
    final Color compareColor;

    if (stats.lastWeekVolumeKg <= 0 && stats.thisWeekVolumeKg <= 0) {
      compareText = '尚無上週紀錄可比較';
      compareColor = colorScheme.onSurfaceVariant;
    } else if (pct == null) {
      compareText = '較上週新增 +${FitnessCalculator.roundToDecimals(diff)} kg';
      compareColor = Colors.green;
    } else if (diff >= 0) {
      compareText =
          '較上週 +${pct.toStringAsFixed(1)}% (+${FitnessCalculator.roundToDecimals(diff)} kg) ↑';
      compareColor = Colors.green;
    } else {
      compareText =
          '較上週 ${pct.toStringAsFixed(1)}% (${FitnessCalculator.roundToDecimals(diff)} kg) ↓';
      compareColor = Colors.orange.shade700;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                        '本週訓練量',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        '${FitnessCalculator.roundToDecimals(stats.thisWeekVolumeKg)} kg',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      Text(
                        compareText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: compareColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        '本月運動次數',
                        style: TextStyle(
                          fontSize: 11,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        '${stats.thisMonthCount} 次',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        '本週 ${stats.thisWeekCount} / 上週 ${stats.lastWeekCount}',
                        style: TextStyle(
                          fontSize: 10,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              '每週運動量分布（星期一～日・依部位區分顏色）',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 165,
              child: BarChart(
                BarChartData(
                  maxY: (maxDayVol * 1.2).ceilToDouble(),
                  barGroups: barGroups,
                  gridData: const FlGridData(show: true, drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 42,
                        getTitlesWidget: (value, meta) => Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Text(
                            value >= 1000
                                ? '${(value / 1000).toStringAsFixed(1)}k'
                                : value.toStringAsFixed(0),
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx > 6) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              weekdayLabels[idx],
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                for (final cat in ExerciseCategory.values)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: _categoryColor(cat),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        cat.label,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
