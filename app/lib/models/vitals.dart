import 'dart:typed_data';

/// 17-byte (v1) or 19-byte (v2, adds steps) vitals packet. Layout: docs/BLE_PROTOCOL.md
class Vitals {
  final int heartRate; // bpm, 0 = no reading
  final int spo2; // %, 0 = not measured
  final double? tempC;
  final double? lat;
  final double? lon;
  final bool worn;
  final bool gpsFix;
  final bool fallActive;
  final int? battery; // null = unknown
  final int seq;
  final int? steps; // null = old watch firmware (v1 packet)
  final int? phoneBattery; // elder phone, % (from Firestore, family side)
  final DateTime receivedAt;

  Vitals({
    required this.heartRate,
    required this.spo2,
    required this.tempC,
    required this.lat,
    required this.lon,
    required this.worn,
    required this.gpsFix,
    required this.fallActive,
    required this.battery,
    required this.seq,
    this.steps,
    this.phoneBattery,
    required this.receivedAt,
  });

  static Vitals? parse(List<int> bytes) {
    if (bytes.isEmpty) return null;
    final ver = bytes[0];
    if (ver != 1 && ver != 2) return null;
    if (bytes.length < (ver == 2 ? 19 : 17)) return null;
    final d = ByteData.sublistView(Uint8List.fromList(bytes));
    final flags = d.getUint8(1);
    final temp = d.getInt16(4, Endian.little);
    final gpsFix = flags & 2 != 0;
    final batt = d.getUint8(14);
    return Vitals(
      heartRate: d.getUint8(2),
      spo2: d.getUint8(3),
      tempC: temp == -32768 ? null : temp / 100.0,
      lat: gpsFix ? d.getInt32(6, Endian.little) / 1e6 : null,
      lon: gpsFix ? d.getInt32(10, Endian.little) / 1e6 : null,
      worn: flags & 1 != 0,
      gpsFix: gpsFix,
      fallActive: flags & 4 != 0,
      battery: batt == 255 ? null : batt,
      seq: d.getUint16(15, Endian.little),
      steps: ver == 2 ? d.getUint16(17, Endian.little) : null,
      receivedAt: DateTime.now(),
    );
  }
}

enum AlertType { fall, hrHigh, hrLow, fever, removed, linkLost, missedDose }

class WatchAlert {
  final AlertType type;
  final int value;
  final DateTime at;

  /// Extra text, used by missedDose: "Metformin at 8:00 AM".
  final String label;
  WatchAlert(this.type, this.value, this.at, {this.label = ''});

  /// Rebuilds an alert from its database record.
  static WatchAlert? fromName(String name, int value, DateTime at, {String label = ''}) {
    for (final t in AlertType.values) {
      if (t.name == name) return WatchAlert(t, value, at, label: label);
    }
    return null;
  }

  static WatchAlert? parse(List<int> bytes) {
    if (bytes.length < 3) return null;
    final d = ByteData.sublistView(Uint8List.fromList(bytes));
    const map = {
      1: AlertType.fall,
      2: AlertType.hrHigh,
      3: AlertType.hrLow,
      4: AlertType.fever,
      5: AlertType.removed,
    };
    final t = map[d.getUint8(0)];
    if (t == null) return null;
    return WatchAlert(t, d.getUint16(1, Endian.little), DateTime.now());
  }

  String get title {
    switch (type) {
      case AlertType.fall:
        return 'Possible fall detected';
      case AlertType.hrHigh:
        return 'High heart rate: $value bpm';
      case AlertType.hrLow:
        return 'Low heart rate: $value bpm';
      case AlertType.fever:
        return 'High temperature: ${(value / 10).toStringAsFixed(1)} °C';
      case AlertType.removed:
        return 'Watch was taken off';
      case AlertType.linkLost:
        return 'Watch out of range';
      case AlertType.missedDose:
        return 'Missed dose: $label';
    }
  }
}
