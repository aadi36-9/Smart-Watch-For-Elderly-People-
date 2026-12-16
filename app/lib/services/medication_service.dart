import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/medication.dart';
import 'app_config.dart';
import 'notification_service.dart';

/// Medicine reminders (docs/DECISIONS.md D36).
///   Firestore: rooms/<token>/meds/main  { items: [...], at }   one doc, overwritten
///   Phone cache: SharedPreferences 'meds_<token>' so it works offline.
/// Elder phone ([ring] = true) turns the list into scheduled notifications.
/// Family phones show and edit the same list; they do not ring.
class MedicationService extends ChangeNotifier {
  MedicationService(this.token, this.notifier, {required this.ring});

  final String token;
  final NotificationService notifier;
  final bool ring;

  List<Medication> items = [];
  String? error;

  SharedPreferences? _prefs;
  StreamSubscription? _sub;
  Timer? _timer;

  static const _daysAhead = 14;
  static const _maxScheduled = 400;

  DocumentReference<Map<String, dynamic>> get _doc => FirebaseFirestore.instance
      .collection('rooms')
      .doc(token)
      .collection('meds')
      .doc('main');

  Future<void> start() async {
    _prefs = await SharedPreferences.getInstance();
    items = _decode(_prefs!.getString('meds_$token'));
    notifyListeners();
    if (ring) {
      await _reschedule();
      // Re-plan every 6 h so the 14-day window never runs dry.
      _timer = Timer.periodic(const Duration(hours: 6), (_) => _reschedule());
    }
    if (AppConfig.firebaseReady) {
      _sub = _doc.snapshots().listen((s) {
        final d = s.data();
        if (d == null) {
          // New room (first run, or after "New code"): the elder phone's list wins.
          if (ring && items.isNotEmpty) _push();
          return;
        }
        items = _fromList(d['items']);
        _cache();
        notifyListeners();
        if (ring) _reschedule();
      }, onError: (Object e) {
        error = 'Reminders sync error: $e';
        notifyListeners();
      });
    }
  }

  Future<void> upsert(Medication m) async {
    final i = items.indexWhere((x) => x.id == m.id);
    items = [...items];
    i < 0 ? items.add(m) : items[i] = m;
    await _changed();
  }

  Future<void> remove(String id) async {
    items = items.where((x) => x.id != id).toList();
    await _changed();
  }

  Future<void> _changed() async {
    await _cache();
    notifyListeners();
    if (ring) await _reschedule();
    await _push();
  }

  Future<void> _push() async {
    if (!AppConfig.firebaseReady) return;
    try {
      await _doc.set({
        'items': items.map((m) => m.toMap()).toList(),
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      debugPrint('Meds write failed: $e');
    }
  }

  Future<void> _cache() async => _prefs?.setString(
      'meds_$token', jsonEncode(items.map((m) => m.toMap()).toList()));

  Future<void> _reschedule() async {
    try {
      await notifier.cancelMedicineReminders();
      final now = DateTime.now();
      var n = 0;
      for (var day = 0; day < _daysAhead; day++) {
        for (final m in items) {
          for (final t in m.times) {
            final at = DateTime(now.year, now.month, now.day + day, t ~/ 60, t % 60);
            if (!at.isAfter(now) || n >= _maxScheduled) continue;
            await notifier.scheduleMedicine(
              n++,
              'Time for your medicine',
              m.dose.isEmpty ? m.name : '${m.name} · ${m.dose}',
              at,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Scheduling reminders failed: $e');
    }
  }

  static List<Medication> _fromList(Object? raw) => [
        for (final o in (raw as List? ?? const []))
          if (Medication.fromMap(o) != null) Medication.fromMap(o)!,
      ];

  static List<Medication> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      return _fromList(jsonDecode(raw));
    } catch (_) {
      return [];
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timer?.cancel();
    super.dispose();
  }
}
