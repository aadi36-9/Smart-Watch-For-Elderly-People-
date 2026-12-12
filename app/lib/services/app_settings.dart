import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppRole { none, elder, family }

/// Remembers who is using this phone (elder or family) and the family code.
class AppSettings extends ChangeNotifier {
  AppSettings._(this._prefs)
      : role = AppRole.values.firstWhere(
          (r) => r.name == _prefs.getString('role'),
          orElse: () => AppRole.none,
        ),
        familyCode = _prefs.getString('familyCode') ?? '';

  final SharedPreferences _prefs;
  AppRole role;
  String familyCode;

  static Future<AppSettings> load() async =>
      AppSettings._(await SharedPreferences.getInstance());

  static String _newCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no look-alike 0/O/1/I
    final r = Random.secure();
    return List.generate(6, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> chooseElder() async {
    role = AppRole.elder;
    if (familyCode.isEmpty) familyCode = _newCode();
    await _save();
  }

  Future<void> chooseFamily(String code) async {
    role = AppRole.family;
    familyCode = code.trim().toUpperCase();
    await _save();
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
