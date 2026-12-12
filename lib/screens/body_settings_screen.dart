import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/body_weight_entry.dart';
import '../models/weight_unit.dart';
import '../providers/gym_provider.dart';

/// 分頁四：身體數據追蹤與偏好設定／雙重備份畫面
class BodySettingsScreen extends StatefulWidget {
  final GymProvider gymProvider;

  const BodySettingsScreen({
    super.key,
    required this.gymProvider,
  });

  @override
  State<BodySettingsScreen> createState() => _BodySettingsScreenState();
}

class _BodySettingsScreenState extends State<BodySettingsScreen> {
  Future<void> _openAddWeightDialog() async {
    final weightCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新增體重紀錄'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: weightCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              decoration: const InputDecoration(
                labelText: '今日體重（kg）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: '備註（選填，例如：晨起空腹）',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final val = double.tryParse(weightCtrl.text) ?? 0.0;
              if (val <= 0 || val > 100) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('請輸入合理的體重數值（1 ~ 100 kg）')),
                );
                return;
              }
              Navigator.of(ctx).pop(true);
            },
            child: const Text('儲存'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final val = double.tryParse(weightCtrl.text) ?? 0.0;
      if (val > 0) {
        await widget.gymProvider.addBodyWeightEntry(
          weightKg: val,
          note: noteCtrl.text.trim(),
        );
      }
    }

    weightCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _openTargetWeightDialog() async {
    final currentTarget = widget.gymProvider.settings.targetWeightKg;
    final ctrl = TextEditingController(
      text: currentTarget != null ? currentTarget.toString() : '',
    );

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('設定目標體重'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
          ],
          decoration: const InputDecoration(
            labelText: '目標體重（kg）',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          if (currentTarget != null)
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('clear'),
              child: const Text('清除目標'),
            ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('save'),
            child: const Text('儲存'),
          ),
        ],
      ),
    );

    if (action == 'clear') {
      await widget.gymProvider.updateSettings(
        widget.gymProvider.settings.copyWith(clearTargetWeight: true),
      );
    } else if (action == 'save') {
      final parsed = double.tryParse(ctrl.text);
      if (parsed != null && parsed > 0 && parsed <= 100) {
        await widget.gymProvider.updateSettings(
          widget.gymProvider.settings.copyWith(targetWeightKg: parsed),
        );
      } else if (mounted) {
        _showMessage('目標體重請輸入 1 ~ 100 kg 之間的合理數值');
      }
    }
    ctrl.dispose();
  }

  Future<void> _exportJsonFile() async {
    try {
      await widget.gymProvider.exportJsonFile();
    } catch (e) {
      if (!mounted) return;
      _showMessage('匯出檔案失敗：$e');
    }
  }

  Future<void> _importJsonFile() async {
    final confirmed = await _confirmOverwriteDialog(
      '從檔案匯入備份',
      '匯入 .json 備份檔將會覆蓋目前手機內的所有課表、訓練紀錄與體重數據，確定要繼續嗎？',
    );
    if (!confirmed) return;

    try {
      final bundle = await widget.gymProvider.importJsonFile();
      if (!mounted) return;
      if (bundle != null) {
        _showMessage('備份還原成功！已匯入 ${bundle.workoutSessions.length} 筆訓練紀錄。');
      }
    } on FormatException catch (e) {
      if (!mounted) return;
      _showErrorDialog('備份格式錯誤', e.message);
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog('匯入失敗', '$e');
    }
  }

  Future<void> _copyJsonText() async {
    final jsonText = widget.gymProvider.exportJsonText();
    await Clipboard.setData(ClipboardData(text: jsonText));
    if (!mounted) return;
    _showMessage('已將完整 JSON 備份文字複製到剪貼簿！');
  }

  Future<void> _openPasteJsonDialog() async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('貼上 JSON 純文字還原'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '請貼上先前複製的 MyGymLog JSON 備份文字。還原成功後將會覆蓋現有資料。',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: '{"schemaVersion": 1, ...}',
                border: OutlineInputBorder(),
              ),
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
            child: const Text('驗證並還原'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final bundle = await widget.gymProvider.importJsonText(ctrl.text);
        if (!mounted) return;
        _showMessage('純文字還原成功！已匯入 ${bundle.workoutSessions.length} 筆訓練紀錄。');
      } on FormatException catch (e) {
        if (!mounted) return;
        _showErrorDialog('備份格式錯誤', e.message);
      } catch (e) {
        if (!mounted) return;
        _showErrorDialog('還原失敗', '$e');
      }
    }
    ctrl.dispose();
  }

  Future<bool> _confirmOverwriteDialog(String title, String content) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('確定匯入'),
          ),
        ],
      ),
    );
    return res == true;
  }

  void _showErrorDialog(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('我知道了'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.gymProvider.bodyWeightEntries;
    final latest = widget.gymProvider.latestBodyWeight;
    final settings = widget.gymProvider.settings;
    final target = settings.targetWeightKg;
    final dateFmt = DateFormat('yyyy/MM/dd');

    String targetSummary = '尚未設定目標體重';
    if (target != null && latest != null) {
      final diff = latest.weightKg - target;
      if (diff.abs() < 0.1) {
        targetSummary = '已達成目標體重（$target kg）！';
      } else if (diff > 0) {
        targetSummary = '距離目標 $target kg 還差 ${diff.toStringAsFixed(1)} kg';
      } else {
        targetSummary =
            '距離目標 $target kg 還差 ${(-diff).toStringAsFixed(1)} kg（需增重）';
      }
    } else if (target != null) {
      targetSummary = '目標體重：$target kg（請新增目前體重以計算差距）';
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('身體數據與設定'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. 體重與目標追蹤卡片
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '體重與目標追蹤',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      TextButton.icon(
                        onPressed: _openTargetWeightDialog,
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: const Text('設定目標'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        latest != null
                            ? '${latest.weightKg.toStringAsFixed(1)} kg'
                            : '-- kg',
                        style:
                            Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          targetSummary,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _WeightTrendChart(
                    entries: entries,
                    targetWeightKg: target,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _openAddWeightDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('記錄今日體重'),
                    ),
                  ),
                  if (entries.isNotEmpty) ...[
                    const Divider(height: 24),
                    Text(
                      '近期紀錄',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    for (final entry in entries.take(5))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${entry.weightKg.toStringAsFixed(1)} kg${entry.note.isNotEmpty ? ' • ${entry.note}' : ''}',
                        ),
                        subtitle: Text(dateFmt.format(entry.date)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('刪除體重紀錄？'),
                                content: Text(
                                  '確定要刪除 ${dateFmt.format(entry.date)} 的 ${entry.weightKg.toStringAsFixed(1)} kg 紀錄嗎？',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('取消'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('刪除'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await widget.gymProvider
                                  .deleteBodyWeightEntry(entry.id);
                            }
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 2. 個人偏好設定
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '個人偏好設定',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('預設重量單位'),
                      SegmentedButton<WeightUnit>(
                        segments: const [
                          ButtonSegment(
                            value: WeightUnit.kg,
                            label: Text('kg'),
                          ),
                          ButtonSegment(
                            value: WeightUnit.lbs,
                            label: Text('lbs'),
                          ),
                        ],
                        selected: {settings.defaultUnit},
                        onSelectionChanged: (selection) {
                          widget.gymProvider.updateSettings(
                            settings.copyWith(defaultUnit: selection.first),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('預設組間休息時間'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final sec in const [60, 90, 120, 180])
                        ChoiceChip(
                          label: Text('${sec}s'),
                          selected: settings.defaultRestSeconds == sec,
                          onSelected: (_) {
                            widget.gymProvider.updateSettings(
                              settings.copyWith(defaultRestSeconds: sec),
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('勾選完成一組後自動開始休息倒數'),
                    value: settings.autoStartRestTimer,
                    onChanged: (val) {
                      widget.gymProvider.updateSettings(
                        settings.copyWith(autoStartRestTimer: val),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 3. 雙重 JSON 備份與還原
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '資料備份與還原（純本機離線）',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '重裝 App 或換新手機前，建議先匯出 JSON 備份至「檔案 App」或複製純文字保存。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: _exportJsonFile,
                          icon: const Icon(Icons.upload_file),
                          label: const Text('匯出 .json 檔'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _importJsonFile,
                          icon: const Icon(Icons.file_open_outlined),
                          label: const Text('從檔案匯入'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: _copyJsonText,
                          icon: const Icon(Icons.copy),
                          label: const Text('複製 JSON 文字'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _openPasteJsonDialog,
                          icon: const Icon(Icons.paste),
                          label: const Text('貼上 JSON 還原'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _WeightTrendChart extends StatelessWidget {
  final List<BodyWeightEntry> entries;
  final double? targetWeightKg;

  const _WeightTrendChart({
    required this.entries,
    required this.targetWeightKg,
  });

  @override
  Widget build(BuildContext context) {
    if (entries.length < 2) {
      return Container(
        height: 120,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text('累積 2 筆以上體重紀錄後，將自動顯示變化趨勢圖'),
      );
    }

    final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
    final spots = [
      for (int i = 0; i < sorted.length; i++)
        FlSpot(i.toDouble(), sorted[i].weightKg),
    ];

    double minY = sorted.map((e) => e.weightKg).reduce((a, b) => a < b ? a : b);
    double maxY = sorted.map((e) => e.weightKg).reduce((a, b) => a > b ? a : b);
    if (targetWeightKg != null) {
      if (targetWeightKg! < minY) minY = targetWeightKg!;
      if (targetWeightKg! > maxY) maxY = targetWeightKg!;
    }
    minY = (minY - 2).floorToDouble();
    maxY = (maxY + 2).ceilToDouble();

    final primaryColor = Theme.of(context).colorScheme.primary;
    final dateFmt = DateFormat('M/d');

    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          gridData: const FlGridData(show: true),
          borderData: FlBorderData(show: false),
          extraLinesData: targetWeightKg != null
              ? ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: targetWeightKg!,
                      color: Colors.green,
                      strokeWidth: 1.5,
                      dashArray: [6, 4],
                    ),
                  ],
                )
              : null,
          titlesData: FlTitlesData(
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (value, meta) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    value.toStringAsFixed(0),
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: (sorted.length / 4).ceilToDouble().clamp(1, 30),
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= sorted.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      dateFmt.format(sorted[idx].date),
                      style: const TextStyle(fontSize: 10),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: primaryColor,
              barWidth: 3,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                color: primaryColor.withValues(alpha: 0.15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
