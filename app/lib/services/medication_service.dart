import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/medication.dart';
import '../models/vitals.dart';
import 'app_config.dart';
import 'cloud_sink.dart';
import 'notification_service.dart';

/// Where a dose stands today.
enum DoseState { upcoming, due, missed, taken, past }

class Dose {
  final Medication med;
  final int minutes; // minutes after midnight
  final DoseState state;
  const Dose(this.med, this.minutes, this.state);
}

/// Medicine reminders, taken confirmations and missed-dose alerts (D36, D37).
///   Firestore: rooms/<token>/meds/main  { items: [...], taken: [...], at }
///   Phone cache: SharedPreferences, so it works offline.
/// Elder phone ([ring] = true): schedules notifications and, once a dose is
/// [grace] late and not marked taken, sends a "missed dose" alert to family.
/// Family phones show and edit the same list and can mark a dose taken.
class MedicationService extends ChangeNotifier {
  MedicationService(this.token, this.notifier, {required this.ring, this.sink});

  final String token;
  final NotificationService notifier;
  final bool ring;
  final CloudSink? sink; // elder phone only: where the missed-dose alert goes

  List<Medication> items = [];

  /// Doses marked taken today. Key: "yyyy-mm-dd|<medicine id>|<minutes>".
  Set<String> taken = {};
  String? error;

  SharedPreferences? _prefs;
  StreamSubscription? _sub;
  Timer? _timer, _missTimer;
  final Set<String> _notified = {}; // missed alerts already sent today

  static const grace = Duration(minutes: 30);
  static const _missWindow = Duration(hours: 6); // no alert for ancient doses
  static const _daysAhead = 14;
  static const _maxScheduled = 400;

  DocumentReference<Map<String, dynamic>> get _doc => FirebaseFirestore.instance
      .collection('rooms')
      .doc(token)
      .collection('meds')
      .doc('main');

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String doseKey(Medication m, int minutes, [DateTime? day]) =>
      '${_day(day ?? DateTime.now())}|${m.id}|$minutes';

  Future<void> start() async {
    _prefs = await SharedPreferences.getInstance();
    items = _decode(_prefs!.getString('meds_$token'));
    taken = _todayOnly(_prefs!.getStringList('taken_$token') ?? const []);
    _notified.addAll(_todayOnly(_prefs!.getStringList('missed_$token') ?? const []));
    notifyListeners();
    if (ring) {
      await _reschedule();
      // Re-plan every 6 h so the 14-day window never runs dry.
      _timer = Timer.periodic(const Duration(hours: 6), (_) => _reschedule());
      _missTimer = Timer.periodic(const Duration(minutes: 1), (_) => _checkMissed());
      _checkMissed();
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
        taken = _todayOnly([for (final k in (d['taken'] as List? ?? const [])) '$k']);
        _cache();
        notifyListeners();
        if (ring) {
          _reschedule();
          _checkMissed();
        }
      }, onError: (Object e) {
        error = 'Reminders sync error: $e';
        notifyListeners();
      });
    }
  }

  Set<String> _todayOnly(Iterable<String> keys) {
    final p = '${_day(DateTime.now())}|';
    return keys.where((k) => k.startsWith(p)).toSet();
  }

  // ---------- edit the list

  Future<void> upsert(Medication m) async {
    final stamped = m.copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch);
    final i = items.indexWhere((x) => x.id == m.id);
    items = [...items];
    i < 0 ? items.add(stamped) : items[i] = stamped;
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

  // ---------- today's doses and "taken"

  DoseState stateOf(Medication m, int minutes, DateTime now) {
    if (taken.contains(doseKey(m, minutes, now))) return DoseState.taken;
    final due = DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
    if (due.millisecondsSinceEpoch <= m.updatedAt) return DoseState.past;
    if (now.isBefore(due)) return DoseState.upcoming;
    return now.difference(due) < grace ? DoseState.due : DoseState.missed;
  }

  List<Dose> todayDoses([DateTime? at]) {
    final now = at ?? DateTime.now();
    final list = <Dose>[
      for (final m in items)
        for (final t in m.times) Dose(m, t, stateOf(m, t, now)),
    ]..sort((a, b) => a.minutes.compareTo(b.minutes));
    return list;
  }

  Future<void> markTaken(Medication m, int minutes) async {
    taken = {...taken, doseKey(m, minutes)};
    await _prefs?.setStringList('taken_$token', taken.toList());
    notifyListeners();
    if (!AppConfig.firebaseReady) return;
    try {
      await _doc.set({
        'taken': taken.toList(),
        'at': DateTime.now().millisecondsSinceEpoch,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Taken write failed: $e');
    }
  }

  // ---------- missed-dose alert (elder phone)

  Future<void> _checkMissed() async {
    final s = sink;
    if (!ring || s == null) return;
    final now = DateTime.now();
    for (final m in items) {
      for (final t in m.times) {
        final due = DateTime(now.year, now.month, now.day, t ~/ 60, t % 60);
        if (due.millisecondsSinceEpoch <= m.updatedAt) continue;
        final late = now.difference(due);
        if (late < grace || late > _missWindow) continue;
        final key = doseKey(m, t, now);
        if (taken.contains(key) || _notified.contains(key)) continue;
        _notified.add(key);
        await _prefs?.setStringList('missed_$token', _notified.toList());
        try {
          await s.sendAlert(WatchAlert(AlertType.missedDose, t, now,
              label: '${m.name} at ${Medication.timeText(t)}'));
        } catch (e) {
          debugPrint('Missed-dose alert failed: $e');
        }
      }
    }
  }

  // ---------- storage and scheduling

  Future<void> _push() async {
    if (!AppConfig.firebaseReady) return;
    try {
      await _doc.set({
        'items': items.map((m) => m.toMap()).toList(),
        'at': DateTime.now().millisecondsSinceEpoch,
      }, SetOptions(merge: true));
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
    _missTimer?.cancel();
    super.dispose();
  }
}
