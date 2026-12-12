import 'package:flutter/material.dart';

import '../models/exercise.dart';

/// 器材與動作示範圖元件：
/// - 優先顯示高畫質「起始 ➔ 發力」雙姿勢肌肉高亮示範圖（打包於 assets/exercises/，純離線無版權問題）
/// - 尚未有專屬圖片的動作，改以俐落的肌群顏色徽章呈現，避免誤導
/// - 點擊圖片可放大檢視（支援雙指縮放），並附帶「① 起始姿勢／② 發力操作」步驟說明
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
    this.width = 84,
    this.height = 48,
    this.tappable = true,
  });

  @override
  Widget build(BuildContext context) {
    final guide = _resolveGuide(exerciseName, category);

    final Widget content;
    if (guide.assetPath != null) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Image.asset(
          guide.assetPath!,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _FallbackCategoryBadge(
            category: category,
            color: guide.accentColor,
            width: width,
            height: height,
          ),
        ),
      );
    } else {
      content = _FallbackCategoryBadge(
        category: category,
        color: guide.accentColor,
        width: width,
        height: height,
      );
    }

    final framed = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: guide.accentColor.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: content,
    );

    if (!tappable) return framed;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showExerciseDemoDialog(
        context,
        exerciseName: exerciseName,
        category: category,
      ),
      child: framed,
    );
  }

  /// 開啟放大版動作圖片＋「① 起始姿勢 / ② 發力操作」教學視窗
  static void showExerciseDemoDialog(
    BuildContext context, {
    required String exerciseName,
    required ExerciseCategory category,
  }) {
    final guide = _resolveGuide(exerciseName, category);

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      exerciseName,
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (guide.assetPath != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    color: Colors.white,
                    width: double.infinity,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 3.0,
                        child: Image.asset(
                          guide.assetPath!,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  decoration: BoxDecoration(
                    color: guide.accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.fitness_center,
                        size: 40,
                        color: guide.accentColor,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${category.label}訓練動作',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: guide.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
              if (guide.assetPath != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Center(
                    child: Text(
                      '提示：可雙指縮放圖片（左：起始姿勢 ➔ 右：發力姿勢）',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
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
              const Divider(height: 20),
              Text(
                '① 起始姿勢',
                style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(ctx).colorScheme.primary,
                    ),
              ),
              const SizedBox(height: 4),
              for (final step in guide.startSteps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text('• $step'),
                ),
              const SizedBox(height: 10),
              Text(
                '② 發力操作',
                style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFD94826),
                    ),
              ),
              const SizedBox(height: 4),
              for (final step in guide.actionSteps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text('• $step'),
                ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('開始訓練'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static _ExerciseGuide _resolveGuide(String name, ExerciseCategory category) {
    final lower = name.toLowerCase();
    final color = _categoryColor(category);

    // 1. 精準對應 11 張高畫質器材示範圖（避免任何器材畫錯）
    if (lower.contains('滑輪夾胸') || lower.contains('cable fly')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/cable_fly.jpg',
        accentColor: color,
        startSteps: const [
          '站於雙滑輪龍門架中央，雙腳前後微錯步穩定重心',
          '雙手握住拉柄向兩側展開，手肘微彎固定角度',
        ],
        actionSteps: const [
          '吐氣時用胸肌帶動雙臂往胸前畫圓合攏',
          '頂峰停頓 1 秒感受胸肌擠壓，再緩慢控制回放',
        ],
      );
    }
    if (lower.contains('蝴蝶機') && !lower.contains('反向')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/pec_deck.jpg',
        accentColor: color,
        startSteps: const [
          '調整座椅高度使握把與胸口齊平，背部緊貼椅背',
          '沉肩挺胸，雙手輕握握把、手肘微彎',
        ],
        actionSteps: const [
          '吐氣將雙臂向胸前夾緊，避免聳肩借力',
          '吸氣慢速放回至胸肌有拉伸感即可，不讓配重片撞擊',
        ],
      );
    }
    if (lower.contains('上斜啞鈴') || lower.contains('上斜推胸')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/incline_db_press.jpg',
        accentColor: color,
        startSteps: const [
          '將重訓椅調至約 30°～45° 上斜，肩胛骨收緊貼穩椅背',
          '雙手持啞鈴置於鎖骨兩側，前臂垂直地面',
        ],
        actionSteps: const [
          '吐氣向上推起啞鈴至胸上方，手肘微彎不完全鎖死',
          '吸氣穩定下放至上胸兩側，感受上胸拉伸',
        ],
      );
    }
    if (lower.contains('坐姿推胸') ||
        lower.contains('平板臥推') ||
        lower.contains('史密斯平板')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/chest_machine_press.jpg',
        accentColor: color,
        startSteps: const [
          '調整椅高讓握把對齊胸線中下緣，雙腳踩穩地面',
          '收緊肩胛骨並下壓，保持挺胸不聳肩',
        ],
        actionSteps: const [
          '吐氣將握把往前推出，專注胸大肌發力',
          '吸氣有控制地收回，維持張力不放鬆',
        ],
      );
    }
    if (lower.contains('滑輪下拉') || lower.contains('引體')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/lat_pulldown.jpg',
        accentColor: color,
        startSteps: const [
          '雙腿卡穩護墊，雙手寬握拉桿、手臂向上完全伸展',
          '身體微後傾約 10°～15°，先做沉肩啟動背肌',
        ],
        actionSteps: const [
          '吐氣將手肘往身體兩側下方拉，拉桿靠近上胸鎖骨處',
          '吸氣緩慢往上放回，感受背闊肌充分伸展',
        ],
      );
    }
    if (lower.contains('坐姿滑輪划船') || lower.contains('坐姿划船機')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/seated_cable_row.jpg',
        accentColor: color,
        startSteps: const [
          '雙腳踩穩踏板、膝蓋微彎，背部保持挺直中立',
          '雙手握住握把向前伸直，肩膀自然前送',
        ],
        actionSteps: const [
          '吐氣將手肘貼近身體向後拉至下腹兩側，夾緊肩胛骨',
          '吸氣緩慢控制回放，避免身體大幅前後晃動借力',
        ],
      );
    }
    if (lower.contains('腿推') || lower.contains('哈克')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/leg_press.jpg',
        accentColor: color,
        startSteps: const [
          '下背與臀部全程貼緊椅墊，雙腳與肩同寬踩於踏板中央',
          '腳尖微朝外，解開安全鎖並收緊核心',
        ],
        actionSteps: const [
          '吸氣慢放至膝蓋約 90 度，吐氣用腳掌均勻發力推起',
          '推到頂端時膝蓋保持微彎，切勿完全鎖死',
        ],
      );
    }
    if (lower.contains('腿屈伸')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/leg_extension.jpg',
        accentColor: color,
        startSteps: const [
          '調整椅背讓膝蓋關節對齊機器轉軸，泡棉壓於腳踝上方',
          '雙手握緊座椅兩側把手穩定骨盆',
        ],
        actionSteps: const [
          '吐氣用大腿前側（股四頭肌）發力將雙腿踢直',
          '頂端停頓 1 秒後，吸氣緩慢下放不甩動',
        ],
      );
    }
    if (lower.contains('肩推')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/shoulder_press.jpg',
        accentColor: color,
        startSteps: const [
          '坐姿挺胸靠穩椅背，啞鈴／握把置於耳朵兩側高度',
          '手肘略微內收在身體前側（約 30°），保護肩關節',
        ],
        actionSteps: const [
          '吐氣垂直向上推舉過頭，過程中保持核心收緊不拱腰',
          '吸氣有控制地放回至耳側高度',
        ],
      );
    }
    if (lower.contains('側平舉')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/lateral_raise.jpg',
        accentColor: color,
        startSteps: const [
          '雙腳與肩同寬站穩，雙手持啞鈴自然垂放於身體兩側',
          '手肘保持微彎、肩膀下沉不聳肩',
        ],
        actionSteps: const [
          '吐氣由手肘帶動將雙臂往身體兩側平舉至與肩同高',
          '頂點略停後緩慢控制下放，重量宜輕穩重感受度',
        ],
      );
    }
    if (lower.contains('跑步機') ||
        lower.contains('treadmill') ||
        lower.contains('登階') ||
        lower.contains('樓梯')) {
      return _ExerciseGuide(
        assetPath: 'assets/exercises/treadmill.jpg',
        accentColor: color,
        startSteps: const [
          '站穩跑台兩側邊條再啟動機器，目視前方不低頭看腳',
          '依體能設定面板坡度刻度（0～15）與速度',
        ],
        actionSteps: const [
          '核心微收、雙臂自然擺動，腳步輕盈落地減少膝蓋衝擊',
          '結束前先放慢速度降坡度緩和 2～3 分鐘',
        ],
      );
    }

    // 2. 其他動作使用俐落色塊與精準文字步驟
    return _ExerciseGuide(
      assetPath: null,
      accentColor: color,
      startSteps: const [
        '調整器材座椅與配重至適合身高與體能的位置',
        '收緊核心並保持脊椎中立，雙腳踩穩地面',
      ],
      actionSteps: const [
        '發力時吐氣、專注目標肌群收縮，不聳肩不借力甩動',
        '還原時吸氣並放慢離心控制速度（約 2 秒）',
      ],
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

class _FallbackCategoryBadge extends StatelessWidget {
  final ExerciseCategory category;
  final Color color;
  final double width;
  final double height;

  const _FallbackCategoryBadge({
    required this.category,
    required this.color,
    required this.width,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.fitness_center, size: 18, color: color),
          const SizedBox(height: 2),
          Text(
            category.label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseGuide {
  final String? assetPath;
  final Color accentColor;
  final List<String> startSteps;
  final List<String> actionSteps;

  const _ExerciseGuide({
    required this.assetPath,
    required this.accentColor,
    required this.startSteps,
    required this.actionSteps,
  });
}
