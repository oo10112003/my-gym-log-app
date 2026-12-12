import 'package:flutter/material.dart';

import '../models/exercise.dart';

/// 依據動作名稱與肌群分類，繪製直覺好辨認的「模擬器材動作」小圖示
class ExerciseEquipmentBadge extends StatelessWidget {
  final String exerciseName;
  final ExerciseCategory category;
  final double size;

  const ExerciseEquipmentBadge({
    super.key,
    required this.exerciseName,
    required this.category,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final style = _resolveEquipmentStyle(exerciseName, category);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: style.color.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: CustomPaint(
        painter: _EquipmentPainter(
          type: style.type,
          color: style.color,
        ),
      ),
    );
  }

  _EquipmentStyle _resolveEquipmentStyle(
    String name,
    ExerciseCategory category,
  ) {
    final lower = name.toLowerCase();
    final color = _categoryColor(category);

    if (lower.contains('跑步機') || lower.contains('treadmill')) {
      return _EquipmentStyle(_EquipmentType.treadmill, color);
    }
    if (lower.contains('飛輪') ||
        lower.contains('健身車') ||
        lower.contains('bike')) {
      return _EquipmentStyle(_EquipmentType.bike, color);
    }
    if (lower.contains('滑步') || lower.contains('橢圓')) {
      return _EquipmentStyle(_EquipmentType.elliptical, color);
    }
    if (lower.contains('划船機') || lower.contains('rowing')) {
      return _EquipmentStyle(_EquipmentType.rowingMachine, color);
    }
    if (lower.contains('滑輪') ||
        lower.contains('cable') ||
        lower.contains('繩索') ||
        lower.contains('下拉')) {
      return _EquipmentStyle(_EquipmentType.cable, color);
    }
    if (lower.contains('引體') ||
        lower.contains('雙槓') ||
        lower.contains('懸垂')) {
      return _EquipmentStyle(_EquipmentType.pullUpBar, color);
    }
    if (lower.contains('深蹲') || lower.contains('硬舉')) {
      return _EquipmentStyle(_EquipmentType.barbellRack, color);
    }
    if (lower.contains('腿推') ||
        lower.contains('腿屈伸') ||
        lower.contains('腿後勾') ||
        lower.contains('蝴蝶機') ||
        lower.contains('器械')) {
      return _EquipmentStyle(_EquipmentType.machine, color);
    }
    if (lower.contains('啞鈴')) {
      return _EquipmentStyle(_EquipmentType.dumbbell, color);
    }
    if (lower.contains('槓鈴') || lower.contains('w槓') || lower.contains('臥推')) {
      return _EquipmentStyle(_EquipmentType.barbell, color);
    }
    if (category == ExerciseCategory.core) {
      return _EquipmentStyle(_EquipmentType.coreMat, color);
    }
    if (category == ExerciseCategory.cardio) {
      return _EquipmentStyle(_EquipmentType.treadmill, color);
    }
    return _EquipmentStyle(_EquipmentType.dumbbell, color);
  }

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
        return Colors.amber.shade800;
      case ExerciseCategory.cardio:
        return Colors.green;
    }
  }
}

enum _EquipmentType {
  barbell,
  barbellRack,
  dumbbell,
  cable,
  machine,
  pullUpBar,
  treadmill,
  bike,
  elliptical,
  rowingMachine,
  coreMat,
}

class _EquipmentStyle {
  final _EquipmentType type;
  final Color color;

  const _EquipmentStyle(this.type, this.color);
}

class _EquipmentPainter extends CustomPainter {
  final _EquipmentType type;
  final Color color;

  const _EquipmentPainter({
    required this.type,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    switch (type) {
      case _EquipmentType.barbell:
        // 槓鈴與槓片
        canvas.drawLine(Offset(w * 0.16, h * 0.5), Offset(w * 0.84, h * 0.5), stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.2, h * 0.3, w * 0.1, h * 0.4),
            const Radius.circular(2),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.7, h * 0.3, w * 0.1, h * 0.4),
            const Radius.circular(2),
          ),
          fill,
        );
        break;

      case _EquipmentType.barbellRack:
        // 深蹲架 + 槓鈴
        canvas.drawLine(Offset(w * 0.25, h * 0.24), Offset(w * 0.25, h * 0.8), stroke);
        canvas.drawLine(Offset(w * 0.75, h * 0.24), Offset(w * 0.75, h * 0.8), stroke);
        canvas.drawLine(Offset(w * 0.15, h * 0.38), Offset(w * 0.85, h * 0.38), stroke);
        canvas.drawCircle(Offset(w * 0.17, h * 0.38), w * 0.06, fill);
        canvas.drawCircle(Offset(w * 0.83, h * 0.38), w * 0.06, fill);
        break;

      case _EquipmentType.dumbbell:
        // 斜向啞鈴
        canvas.drawLine(Offset(w * 0.3, h * 0.7), Offset(w * 0.7, h * 0.3), stroke);
        canvas.drawCircle(Offset(w * 0.28, h * 0.72), w * 0.1, fill);
        canvas.drawCircle(Offset(w * 0.72, h * 0.28), w * 0.1, fill);
        break;

      case _EquipmentType.cable:
        // 滑輪機框架與拉柄
        canvas.drawLine(Offset(w * 0.26, h * 0.2), Offset(w * 0.74, h * 0.2), stroke);
        canvas.drawLine(Offset(w * 0.26, h * 0.2), Offset(w * 0.26, h * 0.8), stroke);
        canvas.drawLine(Offset(w * 0.5, h * 0.2), Offset(w * 0.5, h * 0.58), stroke);
        canvas.drawLine(Offset(w * 0.38, h * 0.58), Offset(w * 0.62, h * 0.58), stroke);
        canvas.drawRect(Rect.fromLTWH(w * 0.64, h * 0.45, w * 0.14, h * 0.32), fill);
        break;

      case _EquipmentType.machine:
        // 固定器械座椅與配重塊
        canvas.drawLine(Offset(w * 0.24, h * 0.76), Offset(w * 0.76, h * 0.76), stroke);
        canvas.drawLine(Offset(w * 0.32, h * 0.42), Offset(w * 0.32, h * 0.76), stroke);
        canvas.drawLine(Offset(w * 0.32, h * 0.6), Offset(w * 0.54, h * 0.6), stroke);
        canvas.drawRect(Rect.fromLTWH(w * 0.6, h * 0.28, w * 0.16, h * 0.42), fill);
        break;

      case _EquipmentType.pullUpBar:
        // 單槓／雙槓
        canvas.drawLine(Offset(w * 0.2, h * 0.28), Offset(w * 0.8, h * 0.28), stroke);
        canvas.drawLine(Offset(w * 0.25, h * 0.28), Offset(w * 0.25, h * 0.8), stroke);
        canvas.drawLine(Offset(w * 0.75, h * 0.28), Offset(w * 0.75, h * 0.8), stroke);
        canvas.drawCircle(Offset(w * 0.5, h * 0.44), w * 0.07, fill);
        canvas.drawLine(Offset(w * 0.38, h * 0.28), Offset(w * 0.45, h * 0.52), stroke);
        canvas.drawLine(Offset(w * 0.62, h * 0.28), Offset(w * 0.55, h * 0.52), stroke);
        break;

      case _EquipmentType.treadmill:
        // 跑步機跑台與扶手
        canvas.drawLine(Offset(w * 0.2, h * 0.74), Offset(w * 0.78, h * 0.62), stroke);
        canvas.drawLine(Offset(w * 0.72, h * 0.64), Offset(w * 0.78, h * 0.28), stroke);
        canvas.drawLine(Offset(w * 0.64, h * 0.28), Offset(w * 0.78, h * 0.28), stroke);
        canvas.drawCircle(Offset(w * 0.44, h * 0.34), w * 0.07, fill);
        canvas.drawLine(Offset(w * 0.44, h * 0.42), Offset(w * 0.38, h * 0.62), stroke);
        break;

      case _EquipmentType.bike:
        // 飛輪／健身車
        canvas.drawCircle(Offset(w * 0.68, h * 0.65), w * 0.13, stroke);
        canvas.drawLine(Offset(w * 0.26, h * 0.76), Offset(w * 0.76, h * 0.76), stroke);
        canvas.drawLine(Offset(w * 0.34, h * 0.46), Offset(w * 0.42, h * 0.74), stroke);
        canvas.drawLine(Offset(w * 0.28, h * 0.46), Offset(w * 0.4, h * 0.46), stroke);
        canvas.drawLine(Offset(w * 0.64, h * 0.3), Offset(w * 0.68, h * 0.65), stroke);
        break;

      case _EquipmentType.elliptical:
        // 滑步機
        canvas.drawLine(Offset(w * 0.2, h * 0.76), Offset(w * 0.8, h * 0.76), stroke);
        canvas.drawLine(Offset(w * 0.32, h * 0.26), Offset(w * 0.4, h * 0.74), stroke);
        canvas.drawLine(Offset(w * 0.68, h * 0.26), Offset(w * 0.6, h * 0.74), stroke);
        canvas.drawCircle(Offset(w * 0.5, h * 0.62), w * 0.08, fill);
        break;

      case _EquipmentType.rowingMachine:
        // 划船機
        canvas.drawLine(Offset(w * 0.18, h * 0.72), Offset(w * 0.82, h * 0.72), stroke);
        canvas.drawCircle(Offset(w * 0.28, h * 0.62), w * 0.1, stroke);
        canvas.drawRect(Rect.fromLTWH(w * 0.52, h * 0.6, w * 0.16, h * 0.08), fill);
        break;

      case _EquipmentType.coreMat:
        // 核心訓練瑜珈墊
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.18, h * 0.64, w * 0.64, h * 0.14),
            const Radius.circular(4),
          ),
          stroke,
        );
        canvas.drawCircle(Offset(w * 0.34, h * 0.38), w * 0.07, fill);
        canvas.drawLine(Offset(w * 0.34, h * 0.48), Offset(w * 0.66, h * 0.54), stroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _EquipmentPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}
