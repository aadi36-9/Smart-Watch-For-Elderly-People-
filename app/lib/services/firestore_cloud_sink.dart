import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/vitals.dart';
import 'cloud_sink.dart';
import 'phone_battery.dart';

/// Live vitals for family, in a database that never grows (docs/DECISIONS.md D15).
///
///   rooms/{token}/live/latest   one doc, overwritten every 15 s
///   rooms/{token}/hist/{0..29}  30 docs, one per minute, overwritten on a 30-minute loop
///   rooms/{token}/alerts/{m_type}  alert docs, overwritten on a 60-minute loop
///
/// Nothing is ever deleted. Old data is overwritten, so storage is fixed at
/// about 100 small documents per elder and no cleanup job is needed.
class FirestoreCloudSink implements CloudSink {
  FirestoreCloudSink(this.token);

  final String token;
  static const _liveEvery = Duration(seconds: 15);

  DateTime? _lastLive;
  int _lastHistMinute = -1;
  bool _inFlight = false; // offline: only one write waits, so the queue cannot pile up

  DocumentReference<Map<String, dynamic>> get _root =>
      FirebaseFirestore.instance.collection('rooms').doc(token);

  @override
  Future<void> sendVitals(Vitals v) async {
    final now = DateTime.now();
    if (_inFlight) return;
    if (_lastLive != null && now.difference(_lastLive!) < _liveEvery) return;
    _lastLive = now;
    _inFlight = true;
    try {
      final ms = now.millisecondsSinceEpoch;
      final phoneBatt = await PhoneBattery.read();
      await _root.collection('live').doc('latest').set({
        'hr': v.heartRate,
        'spo2': v.spo2,
        'tempC': v.tempC,
        'lat': v.lat,
        'lon': v.lon,
        'worn': v.worn,
        'gpsFix': v.gpsFix,
        'fall': v.fallActive,
        'battery': v.battery,
        'steps': v.steps,
        'phoneBattery': phoneBatt,
        'at': ms,
      });
      final minute = ms ~/ 60000;
      if (minute != _lastHistMinute) {
        _lastHistMinute = minute;
        await _root.collection('hist').doc('${minute % 30}').set({
          'hr': v.heartRate,
          'tempC': v.tempC,
          'at': ms,
        });
      }
    } catch (e) {
      debugPrint('Firestore vitals write failed: $e');
    } finally {
      _inFlight = false;
    }
  }

  @override
  Future<void> sendAlert(WatchAlert alert, {Vitals? lastVitals}) async {
    try {
      final ms = alert.at.millisecondsSinceEpoch;
      // Two missed medicines in the same minute must not overwrite each other.
      final suffix = alert.label.isEmpty ? '' : '_${alert.label.hashCode.abs() % 1000}';
      await _root.collection('alerts').doc('${(ms ~/ 60000) % 60}_${alert.type.name}$suffix').set({
        'type': alert.type.name,
        'value': alert.value,
        'label': alert.label,
        'hr': lastVitals?.heartRate,
        'tempC': lastVitals?.tempC,
        'lat': lastVitals?.lat,
        'lon': lastVitals?.lon,
        'at': ms,
      });
    } catch (e) {
      debugPrint('Firestore alert write failed: $e');
    }
  }
}
