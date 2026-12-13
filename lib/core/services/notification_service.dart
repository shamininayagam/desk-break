import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Local-only notification scheduler for focus-block completion and
/// 5-minute periodic posture check-ins.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int _focusEndId = 1001;
  static const int _postureBaseId = 2000;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: false,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );
      await _plugin.initialize(settings);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  Future<void> scheduleFocusSession({
    required int durationSeconds,
    required bool schedulePostureCheckIns,
    int postureIntervalSeconds = 300,
  }) async {
    if (!_initialized || durationSeconds <= 0) return;
    await cancelAll();

    final now = tz.TZDateTime.now(tz.local);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'desk_break_focus',
        'Focus & Posture Nudges',
        channelDescription:
            'Alerts when a focus block ends or a posture check-in is due.',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );

    try {
      await _plugin.zonedSchedule(
        _focusEndId,
        'Focus Block Complete!',
        'Time for a 1-minute DeskBreak to undo hunching.',
        now.add(Duration(seconds: durationSeconds)),
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

      if (schedulePostureCheckIns && postureIntervalSeconds > 0) {
        var offset = postureIntervalSeconds;
        var index = 0;
        // Schedule up to 12 periodic check-ins within the focus block.
        while (offset < durationSeconds && index < 12) {
          await _plugin.zonedSchedule(
            _postureBaseId + index,
            'Quick Posture Check',
            'Roll your shoulders back and tap for a 10s alignment check.',
            now.add(Duration(seconds: offset)),
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
          offset += postureIntervalSeconds;
          index++;
        }
      }
    } catch (e) {
      debugPrint('Failed to schedule focus notifications: $e');
    }
  }

  Future<void> showImmediateNudge({
    required String title,
    required String body,
  }) async {
    if (!_initialized) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'desk_break_focus',
        'Focus & Posture Nudges',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    );
    try {
      await _plugin.show(_focusEndId, title, body, details);
    } catch (e) {
      debugPrint('Failed to show notification: $e');
    }
  }

  Future<void> cancelAll() async {
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Failed to cancel notifications: $e');
    }
  }
}
