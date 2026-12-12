import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import 'onesignal_cloud_sink.dart';

class FamilyAlert {
  final String title, body;
  final DateTime at;
  FamilyAlert(this.title, this.body, this.at);
}

/// Family side: joins the elder's code and collects alerts shown on this phone.
/// Pushes that arrive while the app is closed show in the notification tray
/// but are not stored (no backend, see docs/DECISIONS.md D5).
class FamilyService extends ChangeNotifier {
  final List<FamilyAlert> alerts = [];
  bool joined = false;

  Future<void> start(String code) async {
    await OneSignal.login(OneSignalCloudSink.externalIdFor(code));
    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      _add(event.notification);
    });
    OneSignal.Notifications.addClickListener((event) {
      _add(event.notification);
    });
    joined = true;
    notifyListeners();
  }

  void _add(OSNotification n) {
    final key = '${n.title}|${n.body}';
    if (alerts.isNotEmpty && '${alerts.first.title}|${alerts.first.body}' == key) {
      return; // same push seen via both listeners
    }
    alerts.insert(0, FamilyAlert(n.title ?? 'Alert', n.body ?? '', DateTime.now()));
    notifyListeners();
  }
}
