import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  int _id = 0;

  Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(const InitializationSettings(android: android));
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  static const _medBase = 100000; // ids from here up are medicine reminders

  /// Removes every scheduled medicine reminder.
  Future<void> cancelMedicineReminders() async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= _medBase) await _plugin.cancel(p.id);
    }
  }

  /// One reminder at an exact moment. Inexact alarm: no special permission, but
  /// Android may deliver it a few minutes late in battery saver (D36).
  Future<void> scheduleMedicine(int index, String title, String body, DateTime when) async {
    const details = AndroidNotificationDetails(
      'elderwatch_meds',
      'Medicine reminders',
      channelDescription: 'Reminders to take medicine',
      importance: Importance.max,
      priority: Priority.high,
    );
    // Absolute instant, so no timezone database is needed.
    final at = tz.TZDateTime.from(when, tz.UTC);
    await _plugin.zonedSchedule(
      _medBase + index,
      title,
      body,
      at,
      const NotificationDetails(android: details),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> show(String title, String body) async {
    const details = AndroidNotificationDetails(
      'elderwatch_alerts',
      'Watch alerts',
      channelDescription: 'Falls, vitals and connection alerts',
      importance: Importance.max,
      priority: Priority.high,
    );
    await _plugin.show(
        _id++, title, body, const NotificationDetails(android: details));
  }
}
