import '../models/exercise.dart';
import '../models/routine.dart';
import '../models/weight_unit.dart';

/// 內建預設動作庫與「推／拉／腿（Push / Pull / Legs）」範例課表
class DefaultData {
  DefaultData._();

  /// 內建完整台灣常用重訓與有氧動作庫
  static List<Exercise> get defaultExercises => const [
        // 胸部 Chest
        Exercise(
          id: 'ex_chest_bench_press',
          name: '槓鈴平板臥推',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_chest_incline_db_press',
          name: '上斜啞鈴臥推',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_chest_machine_press',
          name: '器械坐姿推胸',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_chest_cable_fly',
          name: '滑輪夾胸（Cable Fly）',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_chest_pec_deck',
          name: '蝴蝶機夾胸',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_chest_dips',
          name: '雙槓撐體（胸主導）',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_chest_wall_pushup',
          name: '徒手牆壁推牆（前鋸肌訓練）',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
          notes: '雙手撐牆與肩同寬，手臂保持伸直將肩胛骨向前推開',
        ),
        Exercise(
          id: 'ex_chest_incline_machine_press',
          name: '器械上斜推胸（Hammer）',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_chest_smith_bench_press',
          name: '史密斯平板／上斜臥推',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_chest_push_up',
          name: '標準伏地挺身（徒手）',
          category: ExerciseCategory.chest,
          defaultUnit: WeightUnit.kg,
        ),

        // 背部 Back
        Exercise(
          id: 'ex_back_lat_pulldown',
          name: '滑輪下拉（寬握）',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_pull_up',
          name: '引體向上',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_barbell_row',
          name: '槓鈴俯身划船',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_seated_cable_row',
          name: '坐姿滑輪划船',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_db_row',
          name: '單臂啞鈴划船',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_deadlift',
          name: '傳統硬舉',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_machine_row',
          name: '器械坐姿划船機',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_assisted_pull_up',
          name: '輔助引體向上機',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_straight_arm_pulldown',
          name: '直臂滑輪下壓',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_back_extension',
          name: '山羊挺身（羅馬椅下背）',
          category: ExerciseCategory.back,
          defaultUnit: WeightUnit.kg,
        ),

        // 腿部 Legs
        Exercise(
          id: 'ex_legs_squat',
          name: '槓鈴深蹲',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_leg_press',
          name: '腿推機（Leg Press）',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_rdl',
          name: '羅馬尼亞硬舉（RDL）',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_leg_extension',
          name: '坐姿腿屈伸',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_leg_curl',
          name: '俯臥／坐姿腿後勾',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_bulgarian_split_squat',
          name: '保加利亞分腿蹲',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_calf_raise',
          name: '站姿／坐姿提踵',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_hack_squat',
          name: '哈克深蹲機（Hack Squat）',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_smith_squat',
          name: '史密斯深蹲',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_hip_thrust',
          name: '器械／槓鈴臀推',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_legs_hip_abduction',
          name: '坐姿髖外展／內收（開合腿機）',
          category: ExerciseCategory.legs,
          defaultUnit: WeightUnit.kg,
        ),

        // 肩部 Shoulders
        Exercise(
          id: 'ex_shoulders_ohp',
          name: '槓鈴／啞鈴肩推',
          category: ExerciseCategory.shoulders,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_shoulders_lateral_raise',
          name: '啞鈴側平舉',
          category: ExerciseCategory.shoulders,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_shoulders_face_pull',
          name: '繩索臉拉（Face Pull）',
          category: ExerciseCategory.shoulders,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_shoulders_reverse_pec_deck',
          name: '反向蝴蝶機（後三角）',
          category: ExerciseCategory.shoulders,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_shoulders_machine_press',
          name: '器械坐姿肩推機',
          category: ExerciseCategory.shoulders,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_shoulders_cable_lateral_raise',
          name: '滑輪單臂側平舉',
          category: ExerciseCategory.shoulders,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_shoulders_front_raise',
          name: '啞鈴／槓片前平舉',
          category: ExerciseCategory.shoulders,
          defaultUnit: WeightUnit.kg,
        ),

        // 二頭肌 Biceps
        Exercise(
          id: 'ex_biceps_barbell_curl',
          name: '槓鈴／W槓彎舉',
          category: ExerciseCategory.biceps,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_biceps_db_curl',
          name: '啞鈴二頭彎舉',
          category: ExerciseCategory.biceps,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_biceps_hammer_curl',
          name: '啞鈴錘式彎舉',
          category: ExerciseCategory.biceps,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_biceps_cable_curl',
          name: '滑輪二頭彎舉',
          category: ExerciseCategory.biceps,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_biceps_preacher_curl',
          name: '牧師椅／器械二頭彎舉',
          category: ExerciseCategory.biceps,
          defaultUnit: WeightUnit.kg,
        ),

        // 三頭肌 Triceps
        Exercise(
          id: 'ex_triceps_rope_pushdown',
          name: '繩索三頭下壓',
          category: ExerciseCategory.triceps,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_triceps_overhead_extension',
          name: '過頭繩索／啞鈴三頭伸展',
          category: ExerciseCategory.triceps,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_triceps_skull_crusher',
          name: '仰臥槓鈴臂屈伸（碎顱者）',
          category: ExerciseCategory.triceps,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_triceps_machine_dip',
          name: '器械坐姿三頭下壓機',
          category: ExerciseCategory.triceps,
          defaultUnit: WeightUnit.kg,
        ),

        // 核心 Core
        Exercise(
          id: 'ex_core_plank',
          name: '棒式支撐（Plank）',
          category: ExerciseCategory.core,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_core_hanging_leg_raise',
          name: '懸垂舉腿',
          category: ExerciseCategory.core,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_core_cable_crunch',
          name: '跪姿繩索捲腹',
          category: ExerciseCategory.core,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_core_ab_machine',
          name: '器械捲腹機（Ab Crunch）',
          category: ExerciseCategory.core,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_core_russian_twist',
          name: '俄羅斯轉體（徒手／藥球）',
          category: ExerciseCategory.core,
          defaultUnit: WeightUnit.kg,
        ),

        // 有氧 Cardio
        Exercise(
          id: 'ex_cardio_treadmill',
          name: '跑步機（Treadmill）',
          category: ExerciseCategory.cardio,
          defaultUnit: WeightUnit.kg,
          notes: '可搭配「紀錄與工具」分頁的坡度與速度熱量估算使用',
        ),
        Exercise(
          id: 'ex_cardio_stationary_bike',
          name: '室內飛輪／健身車',
          category: ExerciseCategory.cardio,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_cardio_elliptical',
          name: '滑步機（橢圓機）',
          category: ExerciseCategory.cardio,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_cardio_rowing_machine',
          name: '划船機（Rowing Machine）',
          category: ExerciseCategory.cardio,
          defaultUnit: WeightUnit.kg,
        ),
        Exercise(
          id: 'ex_cardio_stairmaster',
          name: '登階機／樓梯機（StairMaster）',
          category: ExerciseCategory.cardio,
          defaultUnit: WeightUnit.kg,
        ),
      ];

  /// 內建四大部位基本器材課表（胸／背／腿／肩）
  static List<Routine> get defaultRoutines => const [
        Routine(
          id: 'routine_chest_basic',
          name: '胸部基本器材（3~4 組 × 12 下）',
          notes: '固定器械優先建立胸肌發力感，安全好上手',
          items: [
            RoutineItem(exerciseId: 'ex_chest_machine_press', targetSets: 4),
            RoutineItem(exerciseId: 'ex_chest_incline_db_press', targetSets: 3),
            RoutineItem(exerciseId: 'ex_chest_pec_deck', targetSets: 3),
            RoutineItem(exerciseId: 'ex_chest_cable_fly', targetSets: 3),
          ],
        ),
        Routine(
          id: 'routine_back_basic',
          name: '背部基本器材（3~4 組 × 12 下）',
          notes: '垂直下拉與水平划船搭配，強化背闊肌與改善駝背',
          items: [
            RoutineItem(exerciseId: 'ex_back_lat_pulldown', targetSets: 4),
            RoutineItem(exerciseId: 'ex_back_seated_cable_row', targetSets: 4),
            RoutineItem(exerciseId: 'ex_back_db_row', targetSets: 3),
            RoutineItem(exerciseId: 'ex_shoulders_face_pull', targetSets: 3),
          ],
        ),
        Routine(
          id: 'routine_legs_basic',
          name: '腿部基本器材（3~4 組 × 12~15 下）',
          notes: '以腿推機與固定器械為主，安全強化下肢肌群',
          items: [
            RoutineItem(exerciseId: 'ex_legs_leg_press', targetSets: 4),
            RoutineItem(exerciseId: 'ex_legs_leg_extension', targetSets: 3),
            RoutineItem(exerciseId: 'ex_legs_leg_curl', targetSets: 3),
            RoutineItem(exerciseId: 'ex_legs_calf_raise', targetSets: 3),
          ],
        ),
        Routine(
          id: 'routine_shoulders_basic',
          name: '肩部基本器材（3~4 組 × 12~15 下）',
          notes: '涵蓋前、中、後三角肌完整立體感，側平舉重量宜輕穩',
          items: [
            RoutineItem(exerciseId: 'ex_shoulders_ohp', targetSets: 4),
            RoutineItem(exerciseId: 'ex_shoulders_lateral_raise', targetSets: 4),
            RoutineItem(
              exerciseId: 'ex_shoulders_reverse_pec_deck',
              targetSets: 3,
            ),
            RoutineItem(exerciseId: 'ex_shoulders_face_pull', targetSets: 3),
          ],
        ),
      ];
}
