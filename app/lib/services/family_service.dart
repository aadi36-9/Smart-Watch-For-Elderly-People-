import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../models/vitals.dart';
import 'app_config.dart';
import 'onesignal_cloud_sink.dart';

class FamilyAlert {
  final String title, body;
  final DateTime at;
  final AlertType type;
  FamilyAlert(this.title, this.body, this.at, this.type);
}

class HistPoint {
  final int hr;
  final DateTime at;
  HistPoint(this.hr, this.at);
}

/// Family side. Push (OneSignal) wakes the phone; Firestore supplies the live data.
class FamilyService extends ChangeNotifier {
  Vitals? live;
  List<HistPoint> history = [];
  List<FamilyAlert> alerts = [];
  String? error;
  bool joined = false;

  final _subs = <StreamSubscription>[];

  Future<void> start(String token) async {
    if (AppConfig.osAppId.isNotEmpty) {
      await OneSignal.login(OneSignalCloudSink.externalIdFor(token));
    }
    if (!AppConfig.firebaseReady) {
      error = 'Database not configured. Push alerts only.';
      joined = true;
      notifyListeners();
      return;
    }
    final root = FirebaseFirestore.instance.collection('rooms').doc(token);

    _subs.add(root.collection('live').doc('latest').snapshots().listen((s) {
      final d = s.data();
      if (d == null) return;
      live = Vitals(
        heartRate: (d['hr'] ?? 0) as int,
        spo2: (d['spo2'] ?? 0) as int,
        tempC: (d['tempC'] as num?)?.toDouble(),
        lat: (d['lat'] as num?)?.toDouble(),
        lon: (d['lon'] as num?)?.toDouble(),
        worn: d['worn'] == true,
        gpsFix: d['gpsFix'] == true,
        fallActive: d['fall'] == true,
        battery: d['battery'] as int?,
        seq: 0,
        steps: d['steps'] as int?,
        phoneBattery: d['phoneBattery'] as int?,
        receivedAt: DateTime.fromMillisecondsSinceEpoch((d['at'] ?? 0) as int),
      );
      joined = true;
      notifyListeners();
    }, onError: _onError));

    _subs.add(root.collection('hist').snapshots().listen((s) {
      final cutoff = DateTime.now().subtract(const Duration(minutes: 30));
      history = s.docs
          .map((d) => HistPoint((d['hr'] ?? 0) as int,
              DateTime.fromMillisecondsSinceEpoch((d['at'] ?? 0) as int)))
          .where((p) => p.at.isAfter(cutoff))
          .toList()
        ..sort((a, b) => a.at.compareTo(b.at));
      notifyListeners();
    }, onError: _onError));

    _subs.add(root
        .collection('alerts')
        .orderBy('at', descending: true)
        .limit(20)
        .snapshots()
        .listen((s) {
      final cutoff = DateTime.now().subtract(const Duration(minutes: 60));
      alerts = s.docs
          .map((d) {
            final a = WatchAlert.fromName(
                d['type'] as String, (d['value'] ?? 0) as int,
                DateTime.fromMillisecondsSinceEpoch((d['at'] ?? 0) as int),
                label: '${d['label'] ?? ''}');
            return a == null ? null : FamilyAlert(a.title, _detail(d.data()), a.at, a.type);
          })
          .whereType<FamilyAlert>()
          .where((a) => a.at.isAfter(cutoff))
          .toList();
      notifyListeners();
    }, onError: _onError));
    joined = true;
    notifyListeners();
  }

  String _detail(Map<String, dynamic> d) {
    if (d['type'] == 'missedDose') {
      return 'Not marked as taken within 30 minutes of the scheduled time.';
    }
    final b = StringBuffer();
    if ((d['hr'] ?? 0) > 0) b.write('Heart rate ${d['hr']} bpm. ');
    if (d['lat'] != null) {
      b.write('https://maps.google.com/?q=${d['lat']},${d['lon']}');
    } else {
      b.write('No GPS fix.');
    }
    return b.toString();
  }

  void _onError(Object e) {
    error = 'Database error: $e';
    notifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
