import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';

/// Phone battery level, cached for 60 s so many callers cost one OS call.
class PhoneBattery {
  static final _battery = Battery();
  static DateTime? _at;
  static int? _last;

  static Future<int?> read() async {
    final now = DateTime.now();
    if (_at != null && now.difference(_at!) < const Duration(seconds: 60)) {
      return _last;
    }
    try {
      _last = await _battery.batteryLevel;
      _at = now;
    } catch (e) {
      debugPrint('Battery read failed: $e');
    }
    return _last;
  }
}
