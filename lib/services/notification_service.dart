import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// 本機離線通知服務（用於組間休息背景倒數結束提醒）
/// 純本機排程，不需網路也不需付費 Apple Developer 推播權限
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  static const int _restTimerNotificationId = 1001;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings(iOS: darwinSettings);
      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (_) {
      // 測試環境或無原生支援時安全略過
    }
  }

  /// 排程組間休息結束的本機通知
  Future<void> scheduleRestTimerDone(DateTime endTime) async {
    if (!_initialized || kIsWeb) return;
    final now = DateTime.now();
    if (!endTime.isAfter(now)) return;

    try {
      await cancelRestTimerNotification();
      final scheduledUtc = tz.TZDateTime.from(endTime.toUtc(), tz.UTC);
      const details = NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBanner: true,
        ),
      );
      await _plugin.zonedSchedule(
        _restTimerNotificationId,
        '休息時間到！',
        '準備開始下一組訓練 💪',
        scheduledUtc,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (_) {
      // 安全略過不影響主要訓練流程
    }
  }

  /// 取消尚未觸發的組間休息通知
  Future<void> cancelRestTimerNotification() async {
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.cancel(_restTimerNotificationId);
    } catch (_) {
      // 安全略過
    }
  }
}
