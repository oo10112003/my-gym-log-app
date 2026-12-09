import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 組間休息倒數計時器底部彈窗
class RestTimerSheet extends StatefulWidget {
  final int initialSeconds;

  const RestTimerSheet({
    super.key,
    required this.initialSeconds,
  });

  @override
  State<RestTimerSheet> createState() => _RestTimerSheetState();
}

class _RestTimerSheetState extends State<RestTimerSheet> {
  late int _totalSeconds;
  late int _remainingSeconds;
  Timer? _timer;
  bool _isRunning = false;

  @override
  void initState() {
    super.initState();
    _totalSeconds = widget.initialSeconds > 0 ? widget.initialSeconds : 90;
    _remainingSeconds = _totalSeconds;
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    if (_remainingSeconds <= 0) {
      _remainingSeconds = _totalSeconds;
    }
    setState(() {
      _isRunning = true;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
        });
        HapticFeedback.heavyImpact();
      } else {
        setState(() {
          _remainingSeconds--;
        });
      }
    });
  }

  void _pauseTimer() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
    });
  }

  void _resetTimer([int? newSeconds]) {
    _timer?.cancel();
    setState(() {
      if (newSeconds != null) {
        _totalSeconds = newSeconds;
      }
      _remainingSeconds = _totalSeconds;
      _isRunning = false;
    });
  }

  void _adjustSeconds(int delta) {
    setState(() {
      final next = _remainingSeconds + delta;
      _remainingSeconds = next < 0 ? 0 : next;
      if (_remainingSeconds > _totalSeconds) {
        _totalSeconds = _remainingSeconds;
      }
    });
  }

  String _formatTime(int seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final progress = _totalSeconds > 0 ? _remainingSeconds / _totalSeconds : 0.0;
    final isDone = _remainingSeconds == 0;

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
            isDone ? '休息時間到！準備下一組' : '組間休息倒數',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: isDone ? colorScheme.primary : null,
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 10,
                  backgroundColor: colorScheme.surfaceContainerHighest,
                ),
                Center(
                  child: Text(
                    _formatTime(_remainingSeconds),
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontFeatures: const [FontFeature.tabularFigures()],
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
              for (final preset in const [60, 90, 120])
                ChoiceChip(
                  label: Text('${preset}s'),
                  selected: _totalSeconds == preset,
                  onSelected: (_) {
                    _resetTimer(preset);
                    _startTimer();
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(
                onPressed: () => _adjustSeconds(-15),
                child: const Text('-15s'),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _isRunning ? _pauseTimer : _startTimer,
                icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
                label: Text(_isRunning ? '暫停' : (isDone ? '重新開始' : '繼續')),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: () => _adjustSeconds(15),
                child: const Text('+15s'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _resetTimer(),
            child: const Text('重設時間'),
          ),
        ],
      ),
    );
  }
}
