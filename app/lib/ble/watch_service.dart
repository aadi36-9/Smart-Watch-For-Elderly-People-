import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/vitals.dart';
import '../services/app_config.dart';
import '../services/cloud_sink.dart';
import '../services/keepalive_service.dart';
import '../services/notification_service.dart';
import 'ble_uuids.dart';

enum LinkState { idle, scanning, connecting, connected, lost }

/// Talks to the watch over BLE and turns packets into app state.
/// Out-of-range logic follows docs/DECISIONS.md D8.
class WatchService extends ChangeNotifier {
  WatchService(this._notifier, this._cloud);

  final NotificationService _notifier;
  final CloudSink _cloud;

  static const _linkLostAfter = Duration(seconds: 20);

  LinkState link = LinkState.idle;
  Vitals? vitals;
  final List<WatchAlert> alerts = [];

  BluetoothDevice? _device;
  BluetoothCharacteristic? _cmdChar;
  StreamSubscription? _scanSub, _connSub, _adapterSub;
  bool bluetoothOn = true;
  bool _askedTurnOn = false;
  Timer? _lostTimer;
  bool _lostReported = false;

  Future<bool> _requestPermissions() async {
    final res = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse, // needed for BLE scan on Android 11 and below
      Permission.notification,
    ].request();
    return res[Permission.bluetoothScan]?.isGranted == true &&
        res[Permission.bluetoothConnect]?.isGranted == true;
  }

  Future<void> start() async {
    KeepAliveService.start();
    if (!await _requestPermissions()) {
      debugPrint('Bluetooth permissions denied');
      return;
    }
    // Watch the phone's Bluetooth switch. If it is off, ask the user to turn it
    // on (system dialog). When it comes back on, start scanning for the watch.
    _adapterSub = FlutterBluePlus.adapterState.listen((state) {
      final on = state == BluetoothAdapterState.on;
      bluetoothOn = on;
      notifyListeners();
      if (on) {
        _askedTurnOn = false;
        if (_device == null && !demo) _scanAndConnect();
      } else if (!_askedTurnOn && !demo) {
        _askedTurnOn = true;
        requestBluetoothOn();
      }
    });
  }

  /// Shows Android's "Turn on Bluetooth?" dialog. Safe to call again from the banner.
  Future<void> requestBluetoothOn() async {
    try {
      await FlutterBluePlus.turnOn();
    } catch (e) {
      debugPrint('Bluetooth turn-on declined or failed: $e');
    }
  }

  Future<void> _scanAndConnect() async {
    link = LinkState.scanning;
    notifyListeners();
    await _scanSub?.cancel();
    _scanSub = FlutterBluePlus.onScanResults.listen((results) async {
      if (results.isEmpty || _device != null) return;
      _device = results.last.device;
      await FlutterBluePlus.stopScan();
      await _connect(_device!);
    });
    try {
      await FlutterBluePlus.startScan(
        withServices: [Guid(kServiceUuid)],
        timeout: const Duration(seconds: 30),
      );
    } catch (e) {
      debugPrint('Scan failed (Bluetooth off?): $e');
    }
  }

  Future<void> _connect(BluetoothDevice d) async {
    link = LinkState.connecting;
    notifyListeners();
    _connSub = d.connectionState.listen((s) async {
      if (s == BluetoothConnectionState.connected) {
        _onConnected();
        await _subscribe(d);
      } else if (s == BluetoothConnectionState.disconnected) {
        _onDisconnected();
      }
    });
    // autoConnect keeps retrying in the background when the watch returns.
    await d.connect(autoConnect: true, mtu: null);
  }

  void _onConnected() {
    _lostTimer?.cancel();
    _lostReported = false;
    link = LinkState.connected;
    notifyListeners();
  }

  void _onDisconnected() {
    if (link == LinkState.connected) link = LinkState.lost;
    notifyListeners();
    _lostTimer?.cancel();
    _lostTimer = Timer(_linkLostAfter, _reportLinkLost);
  }

  Future<void> _reportLinkLost() async {
    if (_lostReported || link == LinkState.connected) return;
    _lostReported = true;
    final a = WatchAlert(AlertType.linkLost, 0, DateTime.now());
    alerts.insert(0, a);
    notifyListeners();
    // (b) Helps if the elder has the phone but left the watch.
    await _notifier.show(a.title, 'The watch lost contact with this phone.');
    // (a) Tells family; the watch itself is buzzing to alert the elder.
    await _cloud.sendAlert(a, lastVitals: vitals);
  }

  Future<void> _subscribe(BluetoothDevice d) async {
    final services = await d.discoverServices();
    for (final s in services) {
      if (s.uuid != Guid(kServiceUuid)) continue;
      for (final c in s.characteristics) {
        if (c.uuid == Guid(kVitalsUuid)) {
          await c.setNotifyValue(true);
          d.cancelWhenDisconnected(c.onValueReceived.listen(_onVitals));
        } else if (c.uuid == Guid(kAlertUuid)) {
          await c.setNotifyValue(true);
          d.cancelWhenDisconnected(c.onValueReceived.listen(_onAlert));
        } else if (c.uuid == Guid(kCommandUuid)) {
          _cmdChar = c;
        }
      }
    }
  }

  void _onVitals(List<int> bytes) {
    final v = Vitals.parse(bytes);
    if (v != null) _handleVitals(v);
  }

  void _handleVitals(Vitals v) {
    vitals = v;
    notifyListeners();
    _cloud.sendVitals(v);
  }

  Future<void> _onAlert(List<int> bytes) async {
    final a = WatchAlert.parse(bytes);
    if (a != null) await _handleAlert(a);
  }

  Future<void> _handleAlert(WatchAlert a) async {
    alerts.insert(0, a);
    notifyListeners();
    await _notifier.show(a.title, 'From the watch at ${a.at.toLocal()}');
    await _cloud.sendAlert(a, lastVitals: vitals);
  }

  // ---- Demo mode: fake watch, so the whole pipeline can be tested with no hardware ----
  Timer? _demoTimer;
  int _demoTick = 0;
  bool get demo => _demoTimer != null;

  void startDemo() {
    if (!AppConfig.demoEnabled) return; // D29: demo switched off for real-hardware builds
    _demoTimer?.cancel();
    _lostTimer?.cancel();
    link = LinkState.connected;
    _demoTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      final t = _demoTick++;
      _handleVitals(Vitals(
        heartRate: 72 + (8 * sin(t / 8)).round(),
        spo2: 96 + (2 * sin(t / 15)).round(),
        tempC: 36.6 + 0.2 * sin(t / 20),
        lat: 20.5937, // generic demo coordinates
        lon: 78.9629,
        worn: true,
        gpsFix: true,
        fallActive: false,
        battery: null,
        seq: t,
        steps: t * 2,
        receivedAt: DateTime.now(),
      ));
    });
    notifyListeners();
  }

  void stopDemo() {
    _demoTimer?.cancel();
    _demoTimer = null;
    link = LinkState.idle;
    vitals = null;
    notifyListeners();
  }

  Future<void> simulateAlert(AlertType type, {int value = 0}) =>
      _handleAlert(WatchAlert(type, value, DateTime.now()));

  /// 0x01 buzz test, 0x02 silence (docs/BLE_PROTOCOL.md)
  Future<void> buzzTest() async => _cmdChar?.write([0x01]);

  @override
  void dispose() {
    _demoTimer?.cancel();
    _lostTimer?.cancel();
    _scanSub?.cancel();
    _connSub?.cancel();
    _adapterSub?.cancel();
    KeepAliveService.stop();
    super.dispose();
  }
}
