import 'package:flutter/material.dart';

import '../providers/gym_provider.dart';

/// 組間休息倒數計時器底部彈窗（直接綁定 GymProvider，關閉彈窗仍持續背景倒數）
class RestTimerSheet extends StatelessWidget {
  final GymProvider gymProvider;

  const RestTimerSheet({
    super.key,
    required this.gymProvider,
  });

  String _formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: gymProvider,
      builder: (context, _) {
        final colorScheme = Theme.of(context).colorScheme;
        final total = gymProvider.restTotalSeconds;
        final remaining = gymProvider.restRemainingSeconds;
        final isRunning = gymProvider.isRestTimerRunning;
        final progress = total > 0 ? remaining / total : 0.0;
        final isDone = remaining == 0 && !isRunning;
        final isLastFive = isRunning && remaining > 0 && remaining <= 5;
        final activeExId = gymProvider.activeRestExerciseId;
        final activeExName = activeExId != null
            ? gymProvider.findExerciseById(activeExId)?.name
            : null;

        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isDone
                    ? '休息時間到！準備下一組'
                    : (isLastFive
                        ? '即將結束！最後 $remaining 秒'
                        : (activeExName != null
                            ? '$activeExName • 休息倒數'
                            : '組間休息倒數（支援背景提醒）')),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: isLastFive
                          ? colorScheme.error
                          : (isDone ? colorScheme.primary : null),
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 150,
                height: 150,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 10,
                      color: isLastFive ? colorScheme.error : null,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                    ),
                    Center(
                      child: Text(
                        _formatTime(remaining),
                        style:
                            Theme.of(context).textTheme.displaySmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: isLastFive ? colorScheme.error : null,
                                ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                children: [
                  for (final preset in const [60, 90, 120, 180])
                    ChoiceChip(
                      label: Text('${preset}s'),
                      selected: total == preset,
                      onSelected: (_) {
                        if (activeExId != null) {
                          gymProvider.setExerciseRestSeconds(
                            activeExId,
                            preset,
                          );
                        }
                        gymProvider.startRestTimer(preset, activeExId);
                      },
                    ),
                ],
              ),
              if (activeExName != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '點選秒數會自動記憶為「$activeExName」的專屬休息時間',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () => gymProvider.adjustRestTimer(-15),
                    child: const Text('-15s'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: isRunning
                        ? gymProvider.pauseRestTimer
                        : (remaining > 0
                            ? gymProvider.resumeRestTimer
                            : () => gymProvider.startRestTimer(total)),
                    icon: Icon(isRunning ? Icons.pause : Icons.play_arrow),
                    label: Text(
                      isRunning ? '暫停' : (isDone ? '重新開始' : '繼續'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () => gymProvider.adjustRestTimer(15),
                    child: const Text('+15s'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: () {
                      gymProvider.stopRestTimer();
                      Navigator.of(context).pop();
                    },
                    child: const Text('結束計時'),
                  ),
                  const SizedBox(width: 16),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('縮小到背景繼續'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
