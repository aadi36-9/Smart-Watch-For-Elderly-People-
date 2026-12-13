import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// Keeps the app process alive in the background (docs/DECISIONS.md D9, D20).
/// Android kills idle background apps. A foreground service with a visible
/// notification stops that, so BLE keeps running and fall alerts still go out.
/// No background isolate or task handler is needed: the existing Dart code
/// keeps running in the main isolate.
class KeepAliveService {
  static bool _inited = false;

  static void _init() {
    if (_inited) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'elderwatch_monitor',
        channelName: 'Watch monitoring',
        channelDescription: 'Keeps the watch connection alive in the background',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
      ),
    );
    _inited = true;
  }

  static Future<void> start() async {
    try {
      _init();
      if (await FlutterForegroundTask.isRunningService) return;
      await FlutterForegroundTask.startService(
        serviceId: 4711,
        notificationTitle: 'ElderWatch is monitoring',
        notificationText: 'Watch connection active',
      );
    } catch (e) {
      debugPrint('Foreground service failed: $e'); // never crash the app for this
    }
  }

  static Future<void> stop() async {
    try {
      await FlutterForegroundTask.stopService();
    } catch (e) {
      debugPrint('Foreground service stop failed: $e');
    }
  }
}
