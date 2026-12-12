import 'package:flutter/material.dart';

import '../models/exercise.dart';

/// 依據動作名稱與肌群分類，繪製「起始姿勢 ➔ 發力姿勢」雙圖示模擬器材與紅橘色肌群高亮示範圖
/// 點擊可放大檢視動作要領與發力肌群說明
class ExerciseEquipmentBadge extends StatelessWidget {
  final String exerciseName;
  final ExerciseCategory category;
  final double width;
  final double height;
  final bool tappable;

  const ExerciseEquipmentBadge({
    super.key,
    required this.exerciseName,
    required this.category,
    this.width = 76,
    this.height = 44,
    this.tappable = true,
  });

  @override
  Widget build(BuildContext context) {
    final style = _resolveStyle(exerciseName, category);

    final widget = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: style.accentColor.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: CustomPaint(
          painter: _DualPoseDemoPainter(
            poseType: style.poseType,
            accentColor: style.accentColor,
            bodyColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );

    if (!tappable) return widget;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showExerciseDemoDialog(
        context,
        exerciseName: exerciseName,
        category: category,
      ),
      child: widget,
    );
  }

  /// 開啟放大版動作姿勢示範視窗
  static void showExerciseDemoDialog(
    BuildContext context, {
    required String exerciseName,
    required ExerciseCategory category,
  }) {
    final style = _resolveStyle(exerciseName, category);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(exerciseName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 260,
              height: 145,
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: style.accentColor.withValues(alpha: 0.35),
                ),
              ),
              child: CustomPaint(
                painter: _DualPoseDemoPainter(
                  poseType: style.poseType,
                  accentColor: style.accentColor,
                  bodyColor: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  showLabels: true,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD94826),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '主要發力肌群：${category.label}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              style.tip,
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('了解'),
          ),
        ],
      ),
    );
  }

  static _DemoStyle _resolveStyle(String name, ExerciseCategory category) {
    final lower = name.toLowerCase();
    final color = _categoryColor(category);

    if (lower.contains('跑步機') ||
        lower.contains('treadmill') ||
        lower.contains('登階') ||
        lower.contains('樓梯')) {
      return _DemoStyle(
        _DemoPoseType.treadmill,
        color,
        '保持核心收緊、目視前方，依坡度／階速與時間調整配速',
      );
    }
    if (lower.contains('飛輪') ||
        lower.contains('健身車') ||
        lower.contains('bike')) {
      return _DemoStyle(
        _DemoPoseType.bike,
        color,
        '調整座墊至與髖部同高，踩踏時膝蓋微彎不鎖死',
      );
    }
    if (lower.contains('滑步') || lower.contains('橢圓')) {
      return _DemoStyle(
        _DemoPoseType.elliptical,
        color,
        '雙手輕扶握把配合下肢流暢踩踏，腳跟貼穩踏板',
      );
    }
    if (lower.contains('划船機') || lower.contains('rowing')) {
      return _DemoStyle(
        _DemoPoseType.rowingMachine,
        color,
        '先腿部蹬推、再核心微後傾、最後雙手拉向肋骨下緣',
      );
    }
    if (lower.contains('下拉') || lower.contains('引體') || lower.contains('下壓')) {
      if (category == ExerciseCategory.triceps) {
        return _DemoStyle(
          _DemoPoseType.armCurl,
          color,
          '上臂夾緊身體兩側固定不動，專注三頭肌下壓伸展',
        );
      }
      return _DemoStyle(
        _DemoPoseType.pulldown,
        color,
        '沉肩挺胸，手肘向下往身體兩側夾背拉下',
      );
    }
    if (lower.contains('划船') || lower.contains('臉拉')) {
      return _DemoStyle(
        _DemoPoseType.seatedRow,
        color,
        '保持脊椎中立，向後拉時感受肩胛骨夾緊',
      );
    }
    if (lower.contains('夾胸') || lower.contains('蝴蝶機')) {
      return _DemoStyle(
        _DemoPoseType.chestFly,
        color,
        '手肘微彎固定角度，用胸肌帶動雙臂往中間合攏',
      );
    }
    if (lower.contains('臥推') ||
        lower.contains('推胸') ||
        lower.contains('雙槓') ||
        lower.contains('伏地挺身') ||
        lower.contains('推牆')) {
      return _DemoStyle(
        _DemoPoseType.benchPress,
        color,
        '肩胛骨穩定控制，推起時吐氣感受胸肌與前鋸肌發力',
      );
    }
    if (lower.contains('腿推') || lower.contains('哈克') || lower.contains('臀推')) {
      return _DemoStyle(
        _DemoPoseType.legPress,
        color,
        '下背與骨盆穩定貼靠，推起時膝蓋不要完全鎖死',
      );
    }
    if (lower.contains('深蹲') || lower.contains('分腿蹲')) {
      return _DemoStyle(
        _DemoPoseType.squat,
        color,
        '核心繃緊，膝蓋對齊腳尖方向下蹲與起身',
      );
    }
    if (lower.contains('腿屈伸') ||
        lower.contains('腿後勾') ||
        lower.contains('提踵') ||
        lower.contains('髖')) {
      return _DemoStyle(
        _DemoPoseType.legMachine,
        color,
        '穩定上半身，控制離心下放速度不借力甩動',
      );
    }
    if (lower.contains('肩推')) {
      return _DemoStyle(
        _DemoPoseType.shoulderPress,
        color,
        '手肘略微內收在身體前側，向上推舉時不聳肩',
      );
    }
    if (lower.contains('側平舉') || lower.contains('反向蝴蝶')) {
      return _DemoStyle(
        _DemoPoseType.lateralRaise,
        color,
        '重量宜輕穩，由手肘帶動往兩側舉起至與肩同高',
      );
    }
    if (category == ExerciseCategory.biceps ||
        category == ExerciseCategory.triceps) {
      return _DemoStyle(
        _DemoPoseType.armCurl,
        color,
        '上臂夾緊身體兩側固定不動，專注前臂彎曲或伸展',
      );
    }
    if (category == ExerciseCategory.core) {
      return _DemoStyle(
        _DemoPoseType.corePlank,
        color,
        '腹部收緊、骨盆保持中立，避免下背塌陷',
      );
    }
    return _DemoStyle(
      _DemoPoseType.benchPress,
      color,
      '保持動作軌跡穩定與呼吸節奏，控制離心下放',
    );
  }

  static Color _categoryColor(ExerciseCategory cat) {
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

enum _DemoPoseType {
  benchPress,
  chestFly,
  pulldown,
  seatedRow,
  squat,
  legPress,
  legMachine,
  shoulderPress,
  lateralRaise,
  armCurl,
  corePlank,
  treadmill,
  bike,
  elliptical,
  rowingMachine,
}

class _DemoStyle {
  final _DemoPoseType poseType;
  final Color accentColor;
  final String tip;

  const _DemoStyle(this.poseType, this.accentColor, this.tip);
}

/// 繪製「左：起始姿勢 ➔ 右：發力姿勢（目標肌群橘紅高亮）」雙圖示
class _DualPoseDemoPainter extends CustomPainter {
  final _DemoPoseType poseType;
  final Color accentColor;
  final Color bodyColor;
  final bool showLabels;

  const _DualPoseDemoPainter({
    required this.poseType,
    required this.accentColor,
    required this.bodyColor,
    this.showLabels = false,
  });

  static const Color _muscleRed = Color(0xFFD94826);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bodyPaint = Paint()
      ..color = bodyColor.withValues(alpha: 0.85)
      ..strokeWidth = showLabels ? 4.2 : 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final headPaint = Paint()
      ..color = bodyColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;

    final equipPaint = Paint()
      ..color = Colors.grey.shade600
      ..strokeWidth = showLabels ? 3.2 : 1.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final musclePaint = Paint()
      ..color = _muscleRed
      ..strokeWidth = showLabels ? 6.0 : 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final muscleFill = Paint()
      ..color = _muscleRed.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;

    // 中間箭頭
    final arrowPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.6)
      ..strokeWidth = showLabels ? 2.0 : 1.1
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.47, h * 0.5),
      Offset(w * 0.53, h * 0.5),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(w * 0.51, h * 0.44),
      Offset(w * 0.53, h * 0.5),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(w * 0.51, h * 0.56),
      Offset(w * 0.53, h * 0.5),
      arrowPaint,
    );

    // 左圖區域 [0.04w .. 0.45w] (起始姿勢)
    _drawPose(
      canvas,
      Rect.fromLTWH(w * 0.04, h * 0.08, w * 0.41, h * 0.84),
      isEndPose: false,
      bodyPaint: bodyPaint,
      headPaint: headPaint,
      equipPaint: equipPaint,
      musclePaint: musclePaint,
      muscleFill: muscleFill,
    );

    // 右圖區域 [0.55w .. 0.96w] (發力姿勢)
    _drawPose(
      canvas,
      Rect.fromLTWH(w * 0.55, h * 0.08, w * 0.41, h * 0.84),
      isEndPose: true,
      bodyPaint: bodyPaint,
      headPaint: headPaint,
      equipPaint: equipPaint,
      musclePaint: musclePaint,
      muscleFill: muscleFill,
    );

    if (showLabels) {
      _drawText(canvas, '起始', Offset(w * 0.19, h * 0.84));
      _drawText(canvas, '發力', Offset(w * 0.70, h * 0.84));
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: bodyColor,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  void _drawPose(
    Canvas canvas,
    Rect box, {
    required bool isEndPose,
    required Paint bodyPaint,
    required Paint headPaint,
    required Paint equipPaint,
    required Paint musclePaint,
    required Paint muscleFill,
  }) {
    final l = box.left;
    final t = box.top;
    final w = box.width;
    final h = box.height;
    final headR = (w < h ? w : h) * 0.095;

    switch (poseType) {
      case _DemoPoseType.benchPress:
      case _DemoPoseType.chestFly:
        // 長椅
        canvas.drawLine(
          Offset(l + w * 0.12, t + h * 0.68),
          Offset(l + w * 0.88, t + h * 0.68),
          equipPaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.25, t + h * 0.68),
          Offset(l + w * 0.25, t + h * 0.88),
          equipPaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.75, t + h * 0.68),
          Offset(l + w * 0.75, t + h * 0.88),
          equipPaint,
        );
        // 仰臥人體
        canvas.drawCircle(Offset(l + w * 0.22, t + h * 0.56), headR, headPaint);
        canvas.drawLine(
          Offset(l + w * 0.28, t + h * 0.62),
          Offset(l + w * 0.68, t + h * 0.62),
          bodyPaint,
        );
        // 胸肌高亮
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(l + w * 0.42, t + h * 0.58),
            width: w * 0.16,
            height: h * 0.1,
          ),
          muscleFill,
        );
        // 腿
        canvas.drawLine(
          Offset(l + w * 0.68, t + h * 0.62),
          Offset(l + w * 0.85, t + h * 0.85),
          bodyPaint,
        );
        // 手臂 + 啞鈴
        final handY = isEndPose ? t + h * 0.22 : t + h * 0.42;
        canvas.drawLine(
          Offset(l + w * 0.4, t + h * 0.58),
          Offset(l + w * 0.4, handY),
          bodyPaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.28, handY),
          Offset(l + w * 0.52, handY),
          equipPaint,
        );
        canvas.drawCircle(Offset(l + w * 0.28, handY), headR * 0.75, headPaint);
        canvas.drawCircle(Offset(l + w * 0.52, handY), headR * 0.75, headPaint);
        break;

      case _DemoPoseType.pulldown:
        // 滑輪下拉桿
        final barY = isEndPose ? t + h * 0.36 : t + h * 0.16;
        canvas.drawLine(
          Offset(l + w * 0.2, barY),
          Offset(l + w * 0.8, barY),
          equipPaint,
        );
        // 坐姿人體
        canvas.drawCircle(Offset(l + w * 0.5, t + h * 0.34), headR, headPaint);
        canvas.drawLine(
          Offset(l + w * 0.5, t + h * 0.42),
          Offset(l + w * 0.5, t + h * 0.74),
          bodyPaint,
        );
        // 背肌高亮
        canvas.drawLine(
          Offset(l + w * 0.46, t + h * 0.46),
          Offset(l + w * 0.54, t + h * 0.62),
          musclePaint,
        );
        // 雙手抓握
        canvas.drawLine(
          Offset(l + w * 0.42, t + h * 0.45),
          Offset(l + w * 0.28, barY),
          bodyPaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.58, t + h * 0.45),
          Offset(l + w * 0.72, barY),
          bodyPaint,
        );
        break;

      case _DemoPoseType.seatedRow:
      case _DemoPoseType.rowingMachine:
        // 坐姿划船
        canvas.drawCircle(Offset(l + w * 0.35, t + h * 0.32), headR, headPaint);
        canvas.drawLine(
          Offset(l + w * 0.35, t + h * 0.4),
          Offset(l + w * 0.35, t + h * 0.72),
          bodyPaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.35, t + h * 0.72),
          Offset(l + w * 0.78, t + h * 0.72),
          bodyPaint,
        );
        // 背肌高亮
        canvas.drawLine(
          Offset(l + w * 0.33, t + h * 0.44),
          Offset(l + w * 0.33, t + h * 0.62),
          musclePaint,
        );
        // 手臂拉握把
        final gripX = isEndPose ? l + w * 0.45 : l + w * 0.74;
        canvas.drawLine(
          Offset(l + w * 0.37, t + h * 0.46),
          Offset(gripX, t + h * 0.5),
          bodyPaint,
        );
        canvas.drawLine(
          Offset(gripX, t + h * 0.44),
          Offset(l + w * 0.9, t + h * 0.5),
          equipPaint,
        );
        break;

      case _DemoPoseType.squat:
      case _DemoPoseType.legPress:
      case _DemoPoseType.legMachine:
        final hipY = isEndPose ? t + h * 0.62 : t + h * 0.46;
        final headY = hipY - h * 0.26;
        canvas.drawCircle(Offset(l + w * 0.46, headY), headR, headPaint);
        // 軀幹
        canvas.drawLine(
          Offset(l + w * 0.46, headY + headR),
          Offset(l + w * 0.42, hipY),
          bodyPaint,
        );
        // 大腿高亮
        canvas.drawLine(
          Offset(l + w * 0.42, hipY),
          Offset(l + w * 0.64, t + h * 0.68),
          musclePaint,
        );
        // 小腿
        canvas.drawLine(
          Offset(l + w * 0.64, t + h * 0.68),
          Offset(l + w * 0.54, t + h * 0.88),
          bodyPaint,
        );
        // 槓鈴
        canvas.drawLine(
          Offset(l + w * 0.22, headY + headR * 1.4),
          Offset(l + w * 0.72, headY + headR * 1.4),
          equipPaint,
        );
        break;

      case _DemoPoseType.shoulderPress:
      case _DemoPoseType.lateralRaise:
        canvas.drawCircle(Offset(l + w * 0.5, t + h * 0.28), headR, headPaint);
        canvas.drawLine(
          Offset(l + w * 0.5, t + h * 0.36),
          Offset(l + w * 0.5, t + h * 0.78),
          bodyPaint,
        );
        // 肩部高亮
        canvas.drawCircle(
          Offset(l + w * 0.4, t + h * 0.4),
          headR * 0.75,
          muscleFill,
        );
        canvas.drawCircle(
          Offset(l + w * 0.6, t + h * 0.4),
          headR * 0.75,
          muscleFill,
        );
        // 手臂動作
        final armEndY = poseType == _DemoPoseType.shoulderPress
            ? (isEndPose ? t + h * 0.14 : t + h * 0.34)
            : (isEndPose ? t + h * 0.38 : t + h * 0.6);
        final armEndXOffset =
            poseType == _DemoPoseType.shoulderPress ? w * 0.18 : w * 0.32;
        canvas.drawLine(
          Offset(l + w * 0.42, t + h * 0.4),
          Offset(l + w * 0.5 - armEndXOffset, armEndY),
          bodyPaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.58, t + h * 0.4),
          Offset(l + w * 0.5 + armEndXOffset, armEndY),
          bodyPaint,
        );
        break;

      case _DemoPoseType.armCurl:
        canvas.drawCircle(Offset(l + w * 0.45, t + h * 0.25), headR, headPaint);
        canvas.drawLine(
          Offset(l + w * 0.45, t + h * 0.34),
          Offset(l + w * 0.45, t + h * 0.78),
          bodyPaint,
        );
        // 上臂高亮
        canvas.drawLine(
          Offset(l + w * 0.47, t + h * 0.38),
          Offset(l + w * 0.5, t + h * 0.55),
          musclePaint,
        );
        // 前臂彎舉
        final handX = isEndPose ? l + w * 0.56 : l + w * 0.52;
        final handY = isEndPose ? t + h * 0.38 : t + h * 0.7;
        canvas.drawLine(
          Offset(l + w * 0.5, t + h * 0.55),
          Offset(handX, handY),
          bodyPaint,
        );
        canvas.drawCircle(Offset(handX, handY), headR * 0.7, equipPaint);
        break;

      case _DemoPoseType.corePlank:
        // 瑜珈墊 + 撐體
        canvas.drawLine(
          Offset(l + w * 0.1, t + h * 0.76),
          Offset(l + w * 0.9, t + h * 0.76),
          equipPaint,
        );
        canvas.drawCircle(Offset(l + w * 0.25, t + h * 0.52), headR, headPaint);
        canvas.drawLine(
          Offset(l + w * 0.32, t + h * 0.56),
          Offset(l + w * 0.78, t + h * 0.68),
          musclePaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.32, t + h * 0.56),
          Offset(l + w * 0.28, t + h * 0.74),
          bodyPaint,
        );
        break;

      case _DemoPoseType.treadmill:
      case _DemoPoseType.bike:
      case _DemoPoseType.elliptical:
        // 跑步機跑台（發力圖呈現坡度抬升）
        final slopeLift = isEndPose ? h * 0.12 : 0.0;
        canvas.drawLine(
          Offset(l + w * 0.15, t + h * 0.8),
          Offset(l + w * 0.82, t + h * 0.76 - slopeLift),
          equipPaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.76, t + h * 0.76 - slopeLift),
          Offset(l + w * 0.84, t + h * 0.32),
          equipPaint,
        );
        canvas.drawCircle(Offset(l + w * 0.48, t + h * 0.26), headR, headPaint);
        canvas.drawLine(
          Offset(l + w * 0.48, t + h * 0.35),
          Offset(l + w * 0.46, t + h * 0.56),
          bodyPaint,
        );
        // 腿部跑步動作高亮
        canvas.drawLine(
          Offset(l + w * 0.46, t + h * 0.56),
          Offset(l + w * (isEndPose ? 0.62 : 0.34), t + h * 0.74),
          musclePaint,
        );
        canvas.drawLine(
          Offset(l + w * 0.46, t + h * 0.56),
          Offset(l + w * (isEndPose ? 0.32 : 0.58), t + h * 0.75),
          bodyPaint,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _DualPoseDemoPainter oldDelegate) =>
      oldDelegate.poseType != poseType ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.showLabels != showLabels;
}
