import 'dart:convert';

class EmergencyContact {
  final String name;
  final String phone;
  const EmergencyContact(this.name, this.phone);

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};
  static EmergencyContact fromJson(Map<String, dynamic> j) =>
      EmergencyContact('${j['name'] ?? ''}', '${j['phone'] ?? ''}');
  bool get isEmpty => name.trim().isEmpty && phone.trim().isEmpty;
}

/// Medical ID and contacts for emergencies. Stored on the elder's phone only
/// (docs/DECISIONS.md D22).
class EmergencyInfo {
  final String name;
  final String bloodGroup;
  final String conditions;
  final String allergies;
  final String medications;
  final String notes;
  final List<EmergencyContact> contacts;

  const EmergencyInfo({
    this.name = '',
    this.bloodGroup = '',
    this.conditions = '',
    this.allergies = '',
    this.medications = '',
    this.notes = '',
    this.contacts = const [],
  });

  bool get isEmpty =>
      name.trim().isEmpty &&
      bloodGroup.trim().isEmpty &&
      conditions.trim().isEmpty &&
      allergies.trim().isEmpty &&
      medications.trim().isEmpty &&
      notes.trim().isEmpty &&
      contacts.every((c) => c.isEmpty);

  Map<String, dynamic> toJson() => {
        'name': name,
        'bloodGroup': bloodGroup,
        'conditions': conditions,
        'allergies': allergies,
        'medications': medications,
        'notes': notes,
        'contacts': contacts.map((c) => c.toJson()).toList(),
      };

  String encode() => jsonEncode(toJson());

  static EmergencyInfo decode(String? raw) {
    if (raw == null || raw.isEmpty) return const EmergencyInfo();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return EmergencyInfo(
        name: '${j['name'] ?? ''}',
        bloodGroup: '${j['bloodGroup'] ?? ''}',
        conditions: '${j['conditions'] ?? ''}',
        allergies: '${j['allergies'] ?? ''}',
        medications: '${j['medications'] ?? ''}',
        notes: '${j['notes'] ?? ''}',
        contacts: [
          for (final c in (j['contacts'] as List? ?? const []))
            EmergencyContact.fromJson(c as Map<String, dynamic>),
        ],
      );
    } catch (_) {
      return const EmergencyInfo();
    }
  }
}
