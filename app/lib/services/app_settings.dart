import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/emergency_info.dart';
import '../models/profile.dart';

enum AppRole { none, elder, family }

/// Remembers who uses this phone and the pairing token.
/// The token is 128 random bits (32 hex chars). It is shared only through a QR code.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs)
      : role = AppRole.values.firstWhere(
          (r) => r.name == _prefs.getString('role'),
          orElse: () => AppRole.none,
        ),
        familyCode = _prefs.getString('familyCode') ?? '',
        emergency = EmergencyInfo.decode(_prefs.getString('emergency')),
        profile = ElderProfile.decode(_prefs.getString('profile')),
        familyName = _prefs.getString('familyName') ?? '',
        themeMode = ThemeMode.values.firstWhere(
          (m) => m.name == _prefs.getString('themeMode'),
          orElse: () => ThemeMode.system,
        ),
        memberId = _prefs.getString('memberId') ?? _newMemberId(_prefs);

  final SharedPreferences _prefs;
  AppRole role;

  /// The pairing token (kept under the old field name).
  String familyCode;

  /// Medical ID and contacts. Stored on this phone only (D22).
  EmergencyInfo emergency;

  /// Elder's identity (name, age, phone). Shared with paired family (D28).
  ElderProfile profile;

  /// Family phone: the name shown to the elder, and a random id for this phone.
  String familyName;

  /// App theme: follow the phone, always light, or always dark (D34).
  ThemeMode themeMode;
  final String memberId;

  static String _newMemberId(SharedPreferences prefs) {
    final r = Random.secure();
    final id = List.generate(8, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    prefs.setString('memberId', id);
    return id;
  }

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  static String _newToken() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
  }

  static String pairUri(String token) => 'elderwatch://pair/$token';

  /// Returns the token if [raw] is a valid pairing QR payload, else null.
  static String? parsePairUri(String raw) =>
      RegExp(r'^elderwatch://pair/([0-9a-f]{32})$').firstMatch(raw.trim())?.group(1);

  Future<void> chooseElder() async {
    role = AppRole.elder;
    if (familyCode.isEmpty) familyCode = _newToken();
    await _save();
  }

  Future<void> chooseFamily(String token) async {
    role = AppRole.family;
    familyCode = token;
    await _save();
  }

  /// Elder side: makes a new token. Everyone paired before stops receiving data.
  Future<void> rotateToken() async {
    familyCode = _newToken();
    await _save();
  }

  Future<void> saveEmergency(EmergencyInfo info) async {
    emergency = info;
    await _prefs.setString('emergency', info.encode());
    notifyListeners();
  }

  Future<void> saveProfile(ElderProfile p) async {
    profile = p;
    await _prefs.setString('profile', p.encode());
    notifyListeners();
  }

  Future<void> saveThemeMode(ThemeMode m) async {
    themeMode = m;
    await _prefs.setString('themeMode', m.name);
    notifyListeners();
  }

  Future<void> saveFamilyName(String name) async {
    familyName = name;
    await _prefs.setString('familyName', name);
    notifyListeners();
  }

  Future<void> reset() async {
    role = AppRole.none;
    familyCode = '';
    await _save();
  }

  Future<void> _save() async {
    await _prefs.setString('role', role.name);
    await _prefs.setString('familyCode', familyCode);
    notifyListeners();
  }
}
