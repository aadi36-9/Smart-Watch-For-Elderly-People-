import 'dart:convert';

/// Elder's non-medical identity. Shared with paired family (docs/DECISIONS.md D28).
/// Medical data stays in EmergencyInfo and never leaves the phone (D22).
class ElderProfile {
  final String name;
  final int? age;
  final String phone;
  const ElderProfile({this.name = '', this.age, this.phone = ''});

  bool get isEmpty => name.trim().isEmpty && age == null && phone.trim().isEmpty;

  /// Letters for the avatar circle. No photo: photos need storage (cost, privacy).
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Map<String, dynamic> toJson() => {'name': name, 'age': age, 'phone': phone};
  String encode() => jsonEncode(toJson());

  static ElderProfile fromMap(Map<String, dynamic> j) => ElderProfile(
        name: '${j['name'] ?? ''}',
        age: (j['age'] as num?)?.toInt(),
        phone: '${j['phone'] ?? ''}',
      );

  static ElderProfile decode(String? raw) {
    if (raw == null || raw.isEmpty) return const ElderProfile();
    try {
      return fromMap(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ElderProfile();
    }
  }
}

/// A family phone that has joined the room.
class FamilyMember {
  final String id;
  final String name;
  final DateTime lastSeen;
  const FamilyMember(this.id, this.name, this.lastSeen);
}
