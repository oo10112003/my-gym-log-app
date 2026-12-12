import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/backup_bundle.dart';
import '../models/body_weight_entry.dart';
import '../models/exercise.dart';
import '../models/personal_record.dart';
import '../models/routine.dart';
import '../models/workout_session.dart';
import 'default_data.dart';

/// 本機離線儲存與雙重 JSON 備份還原服務（使用 shared_preferences）
class StorageService {
  static const String _keyInitialized = 'mygymlog_initialized_v1';
  static const String _keyRoutinesSeededV4 = 'mygymlog_routines_seeded_v4';
  static const String _keyExercisesSeededV3 = 'mygymlog_exercises_seeded_v3';
  static const String _keyExercises = 'mygymlog_exercises';
  static const String _keyRoutines = 'mygymlog_routines';
  static const String _keySessions = 'mygymlog_workout_sessions';
  static const String _keyRecords = 'mygymlog_personal_records';
  static const String _keyBodyWeights = 'mygymlog_body_weights';
  static const String _keySettings = 'mygymlog_settings';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  /// 取得 StorageService 實例，並在首次啟動時寫入預設動作庫與推／拉／腿課表
  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    final service = StorageService(prefs);
    await service._ensureInitialized();
    return service;
  }

  Future<void> _ensureInitialized() async {
    final initialized = _prefs.getBool(_keyInitialized) ?? false;
    if (!initialized) {
      await saveExercises(DefaultData.defaultExercises);
      await saveRoutines(DefaultData.defaultRoutines);
      await saveSettings(const AppSettings());
      await _prefs.setBool(_keyInitialized, true);
      await _prefs.setBool(_keyRoutinesSeededV4, true);
      await _prefs.setBool(_keyExercisesSeededV3, true);
      return;
    }

    // 舊版升級時自動補齊新增的預設動作（不覆蓋原有自訂動作）
    final exSeededV3 = _prefs.getBool(_keyExercisesSeededV3) ?? false;
    if (!exSeededV3) {
      final existingEx = loadExercises();
      final existingExIds = existingEx.map((e) => e.id).toSet();
      final missingEx = DefaultData.defaultExercises
          .where((e) => !existingExIds.contains(e.id))
          .toList();
      if (missingEx.isNotEmpty) {
        await saveExercises([...existingEx, ...missingEx]);
      }
      await _prefs.setBool(_keyExercisesSeededV3, true);
    }

    // 舊版升級時精簡預設課表名稱（不覆蓋使用者自訂課表）
    final seededV4 = _prefs.getBool(_keyRoutinesSeededV4) ?? false;
    if (!seededV4) {
      const removedIds = {
        'routine_beginner_fullbody_a',
        'routine_beginner_fullbody_b',
      };
      final defaultById = {
        for (final r in DefaultData.defaultRoutines) r.id: r,
      };
      final existing = loadRoutines()
          .where((r) => !removedIds.contains(r.id))
          .map((r) {
        final def = defaultById[r.id];
        return def != null ? r.copyWith(name: def.name, notes: '') : r;
      }).toList();
      final existingIds = existing.map((r) => r.id).toSet();
      final missing = DefaultData.defaultRoutines
          .where((r) => !existingIds.contains(r.id))
          .toList();
      await saveRoutines([...existing, ...missing]);
      await _prefs.setBool(_keyRoutinesSeededV4, true);
    }
  }

  // -------------------- 讀取資料 --------------------

  List<Exercise> loadExercises() {
    return _readJsonList(_keyExercises, Exercise.fromJson);
  }

  List<Routine> loadRoutines() {
    return _readJsonList(_keyRoutines, Routine.fromJson);
  }

  List<WorkoutSession> loadWorkoutSessions() {
    return _readJsonList(_keySessions, WorkoutSession.fromJson);
  }

  List<PersonalRecord> loadPersonalRecords() {
    return _readJsonList(_keyRecords, PersonalRecord.fromJson);
  }

  List<BodyWeightEntry> loadBodyWeightEntries() {
    return _readJsonList(_keyBodyWeights, BodyWeightEntry.fromJson);
  }

  AppSettings loadSettings() {
    final raw = _prefs.getString(_keySettings);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
    } catch (_) {
      // 若設定損毀則安全退回預設值
    }
    return const AppSettings();
  }

  // -------------------- 寫入資料 --------------------

  Future<void> saveExercises(List<Exercise> items) async {
    await _writeJsonList(_keyExercises, items.map((e) => e.toJson()).toList());
  }

  Future<void> saveRoutines(List<Routine> items) async {
    await _writeJsonList(_keyRoutines, items.map((e) => e.toJson()).toList());
  }

  Future<void> saveWorkoutSessions(List<WorkoutSession> items) async {
    await _writeJsonList(_keySessions, items.map((e) => e.toJson()).toList());
  }

  Future<void> savePersonalRecords(List<PersonalRecord> items) async {
    await _writeJsonList(_keyRecords, items.map((e) => e.toJson()).toList());
  }

  Future<void> saveBodyWeightEntries(List<BodyWeightEntry> items) async {
    await _writeJsonList(
      _keyBodyWeights,
      items.map((e) => e.toJson()).toList(),
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(_keySettings, jsonEncode(settings.toJson()));
  }

  // -------------------- 雙重 JSON 備份與還原 --------------------

  /// 打包目前所有本機資料成為 BackupBundle
  BackupBundle buildCurrentBackupBundle() {
    return BackupBundle(
      exportedAt: DateTime.now(),
      exercises: loadExercises(),
      routines: loadRoutines(),
      workoutSessions: loadWorkoutSessions(),
      personalRecords: loadPersonalRecords(),
      bodyWeightEntries: loadBodyWeightEntries(),
      settings: loadSettings(),
    );
  }

  /// 【純文字備份】一鍵產生格式化的 JSON 純文字字串（方便直接複製貼上備份）
  String exportBackupJsonString() {
    final bundle = buildCurrentBackupBundle();
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(bundle.toJson());
  }

  /// 【格式檢查防呆】解析並嚴格驗證 JSON 字串是否為合法的 MyGymLog 備份
  /// 若格式錯誤或欄位缺失，會拋出包含明確中文原因的 FormatException，絕不覆蓋現有資料。
  BackupBundle validateAndParseBackupJson(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('備份內容為空白，請貼上完整的 JSON 備份文字或選擇有效檔案。');
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw const FormatException('JSON 格式不正確，請確認內容是否完整（可能缺少大括號或引號）。');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('備份資料結構錯誤：最外層必須是 JSON 物件。');
    }

    final version = decoded['schemaVersion'];
    if (version is! num || version.toInt() < 1) {
      throw const FormatException('找不到有效的備份版本號（schemaVersion），這可能不是 MyGymLog 的備份資料。');
    }
    if (version.toInt() > BackupBundle.currentSchemaVersion) {
      throw FormatException(
        '此備份檔版本（v${version.toInt()}）高於目前 App 支援的版本（v${BackupBundle.currentSchemaVersion}），請先更新 App 後再匯入。',
      );
    }

    const requiredListKeys = [
      'exercises',
      'routines',
      'workoutSessions',
      'personalRecords',
      'bodyWeightEntries',
    ];
    for (final key in requiredListKeys) {
      if (decoded[key] is! List) {
        throw FormatException('備份資料缺少必要欄位「$key」或格式不正確，已取消匯入以保護現有紀錄。');
      }
    }

    if (decoded['settings'] is! Map<String, dynamic>) {
      throw const FormatException('備份資料缺少「settings」設定欄位，已取消匯入以保護現有紀錄。');
    }

    try {
      return BackupBundle.fromJson(decoded);
    } catch (e) {
      throw FormatException('解析備份資料失敗：$e');
    }
  }

  /// 【寫入還原】將已通過驗證的 BackupBundle 寫入本機儲存
  Future<void> restoreFromBackupBundle(BackupBundle bundle) async {
    await saveExercises(bundle.exercises);
    await saveRoutines(bundle.routines);
    await saveWorkoutSessions(bundle.workoutSessions);
    await savePersonalRecords(bundle.personalRecords);
    await saveBodyWeightEntries(bundle.bodyWeightEntries);
    await saveSettings(bundle.settings);
    await _prefs.setBool(_keyInitialized, true);
  }

  /// 【純文字還原】驗證純文字 JSON 並寫入本機（驗證失敗時不改動任何既有資料）
  Future<BackupBundle> importBackupFromJsonString(String rawJson) async {
    final bundle = validateAndParseBackupJson(rawJson);
    await restoreFromBackupBundle(bundle);
    return bundle;
  }

  /// 【檔案備份】一鍵匯出為 .json 檔案並開啟 iOS 原生分享面板
  Future<void> exportBackupToFile() async {
    final jsonString = exportBackupJsonString();
    final tempDir = await getTemporaryDirectory();
    final now = DateTime.now();
    final fileName =
        'MyGymLog_backup_${now.year}${_twoDigits(now.month)}${_twoDigits(now.day)}.json';
    final file = File('${tempDir.path}/$fileName');
    await file.writeAsString(jsonString, flush: true);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'MyGymLog 訓練紀錄備份',
    );
  }

  /// 【檔案還原】從 iPhone「檔案 App」選擇 .json 備份檔並驗證解析
  /// 若使用者取消選擇，回傳 null；若檔案格式錯誤，拋出 FormatException。
  Future<BackupBundle?> pickAndImportBackupFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final picked = result.files.first;
    String rawJson;
    if (picked.bytes != null) {
      rawJson = utf8.decode(picked.bytes!);
    } else if (picked.path != null) {
      rawJson = await File(picked.path!).readAsString();
    } else {
      throw const FormatException('無法讀取所選檔案的內容。');
    }

    return importBackupFromJsonString(rawJson);
  }

  // -------------------- 內部小工具 --------------------

  List<T> _readJsonList<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(fromJson)
            .toList();
      }
    } catch (_) {
      // 若單一清單損毀則回傳空清單避免閃退
    }
    return [];
  }

  Future<void> _writeJsonList(
    String key,
    List<Map<String, dynamic>> list,
  ) async {
    await _prefs.setString(key, jsonEncode(list));
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');
}
