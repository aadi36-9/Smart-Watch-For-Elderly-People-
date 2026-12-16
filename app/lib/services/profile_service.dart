import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/emergency_info.dart';
import '../models/profile.dart';
import 'app_config.dart';

/// Elder profile and family member list, in Firestore (docs/DECISIONS.md D28).
///   rooms/<token>/profile/main      one document, overwritten
///   rooms/<token>/members/<id>      one document per family phone, overwritten
/// No growth, no deletion (same rule as D15).
class ProfileService {
  ProfileService(this.token);
  final String token;

  DocumentReference<Map<String, dynamic>> get _root =>
      FirebaseFirestore.instance.collection('rooms').doc(token);

  Future<void> pushProfile(ElderProfile p) async {
    if (!AppConfig.firebaseReady) return;
    try {
      await _root.collection('profile').doc('main').set({
        'name': p.name,
        'age': p.age,
        'phone': p.phone,
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      debugPrint('Profile write failed: $e');
    }
  }

  Stream<ElderProfile?> watchProfile() {
    if (!AppConfig.firebaseReady) return const Stream.empty();
    return _root.collection('profile').doc('main').snapshots().map((s) {
      final d = s.data();
      return d == null ? null : ElderProfile.fromMap(d);
    });
  }

  /// Medical ID, shared with paired family only (D30). One doc, overwritten.
  Future<void> pushMedical(EmergencyInfo e) async {
    if (!AppConfig.firebaseReady) return;
    try {
      await _root.collection('medical').doc('main').set({
        ...e.toJson(),
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e2) {
      debugPrint('Medical write failed: $e2');
    }
  }

  Stream<EmergencyInfo?> watchMedical() {
    if (!AppConfig.firebaseReady) return const Stream.empty();
    return _root.collection('medical').doc('main').snapshots().map((s) {
      final d = s.data();
      if (d == null) return null;
      return EmergencyInfo.decode(jsonEncode(d));
    });
  }

  /// Called by a family phone. Also refreshes "last seen".
  Future<void> registerMember(String id, String name) async {
    if (!AppConfig.firebaseReady) return;
    try {
      await _root.collection('members').doc(id).set({
        'name': name,
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      debugPrint('Member write failed: $e');
    }
  }

  Stream<List<FamilyMember>> watchMembers() {
    if (!AppConfig.firebaseReady) return const Stream.empty();
    return _root.collection('members').snapshots().map((s) {
      final list = s.docs
          .map((d) => FamilyMember(
                d.id,
                '${d.data()['name'] ?? ''}',
                DateTime.fromMillisecondsSinceEpoch((d.data()['at'] ?? 0) as int),
              ))
          .toList()
        ..sort((a, b) => b.lastSeen.compareTo(a.lastSeen));
      return list;
    });
  }
}
