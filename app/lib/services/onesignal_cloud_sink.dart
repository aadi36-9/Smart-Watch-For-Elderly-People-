import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/vitals.dart';
import 'cloud_sink.dart';

/// Sends alerts to every family phone that joined with [familyCode],
/// using the OneSignal REST API. See docs/DECISIONS.md D5.
///
/// Credentials come from --dart-define (never committed):
///   --dart-define=ONESIGNAL_APP_ID=... --dart-define=ONESIGNAL_REST_KEY=...
class OneSignalCloudSink implements CloudSink {
  OneSignalCloudSink({
    required this.appId,
    required this.restKey,
    required this.familyCode,
  });

  final String appId;
  final String restKey;
  final String familyCode;
  final List<Map<String, dynamic>> _queue = []; // failed sends (phone offline)

  /// Family phones log in to OneSignal with this id.
  static String externalIdFor(String code) => 'family-$code';

  @override
  Future<void> sendAlert(WatchAlert alert, {Vitals? lastVitals}) async {
    final b = StringBuffer();
    if (lastVitals != null) {
      if (lastVitals.heartRate > 0) b.write('Heart rate ${lastVitals.heartRate} bpm. ');
      if (lastVitals.tempC != null) {
        b.write('Temp ${lastVitals.tempC!.toStringAsFixed(1)} °C. ');
      }
      b.write(lastVitals.gpsFix
          ? 'Location: https://maps.google.com/?q=${lastVitals.lat},${lastVitals.lon}'
          : 'Location unavailable (no GPS fix).');
    }
    _queue.add({
      'app_id': appId,
      'target_channel': 'push',
      'include_aliases': {
        'external_id': [externalIdFor(familyCode)]
      },
      'headings': {'en': alert.title},
      'contents': {
        'en': alert.type == AlertType.missedDose
            ? 'Not marked as taken within 30 minutes of the scheduled time.'
            : (b.isEmpty ? 'Open the app for details.' : b.toString())
      },
      'priority': 10,
      'data': {
        'type': alert.type.name,
        'at': alert.at.toIso8601String(),
        if (lastVitals?.gpsFix == true) 'lat': lastVitals!.lat,
        if (lastVitals?.gpsFix == true) 'lon': lastVitals!.lon,
      },
    });
    await _flush();
  }

  /// Alerts only. Streaming vitals through push would hit rate limits.
  @override
  Future<void> sendVitals(Vitals vitals) async {}

  Future<void> _flush() async {
    while (_queue.isNotEmpty) {
      if (!await _post(_queue.first)) return; // retry on next alert
      _queue.removeAt(0);
    }
  }

  Future<bool> _post(Map<String, dynamic> body) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req =
          await client.postUrl(Uri.https('api.onesignal.com', '/notifications'));
      req.headers.contentType = ContentType.json;
      req.headers.set('Authorization', 'Key $restKey');
      req.write(jsonEncode(body));
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) debugPrint('OneSignal ${res.statusCode}: $text');
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('OneSignal send failed: $e');
      return false;
    } finally {
      client.close();
    }
  }
}
