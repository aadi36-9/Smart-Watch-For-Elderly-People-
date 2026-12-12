import 'package:flutter_local_notifications/flutter_local_notifications.dart';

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
