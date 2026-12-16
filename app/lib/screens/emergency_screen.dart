import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/emergency_info.dart';
import '../services/app_settings.dart';
import '../services/links.dart';
import '../services/profile_service.dart';

/// Edit and view the elder's medical ID and emergency contacts.
class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key});

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  static const _slots = 3;
  late final TextEditingController _name, _blood, _cond, _allergy, _meds, _notes;
  late final List<TextEditingController> _cName, _cPhone;

  @override
  void initState() {
    super.initState();
    final e = context.read<AppSettings>().emergency;
    _name = TextEditingController(text: e.name);
    _blood = TextEditingController(text: e.bloodGroup);
    _cond = TextEditingController(text: e.conditions);
    _allergy = TextEditingController(text: e.allergies);
    _meds = TextEditingController(text: e.medications);
    _notes = TextEditingController(text: e.notes);
    _cName = List.generate(
        _slots, (i) => TextEditingController(text: i < e.contacts.length ? e.contacts[i].name : ''));
    _cPhone = List.generate(
        _slots, (i) => TextEditingController(text: i < e.contacts.length ? e.contacts[i].phone : ''));
  }

  @override
  void dispose() {
    for (final c in [_name, _blood, _cond, _allergy, _meds, _notes, ..._cName, ..._cPhone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final info = EmergencyInfo(
      name: _name.text.trim(),
      bloodGroup: _blood.text.trim(),
      conditions: _cond.text.trim(),
      allergies: _allergy.text.trim(),
      medications: _meds.text.trim(),
      notes: _notes.text.trim(),
      contacts: [
        for (var i = 0; i < _slots; i++)
          if (!EmergencyContact(_cName[i].text, _cPhone[i].text).isEmpty)
            EmergencyContact(_cName[i].text.trim(), _cPhone[i].text.trim()),
      ],
    );
    final settings = context.read<AppSettings>();
    await settings.saveEmergency(info);
    await ProfileService(settings.familyCode).pushMedical(info);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Emergency info saved')));
    Navigator.of(context).pop();
  }

  Widget _field(TextEditingController c, String label, {int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: lines,
          maxLines: lines + 2,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emergency information')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
              'Saved on this phone and shared with the family members you paired. Nobody else is meant to see it. Use it for a medical ID and people to call in an emergency.'),
          const SizedBox(height: 16),
          _field(_name, 'Full name'),
          _field(_blood, 'Blood group'),
          _field(_cond, 'Medical conditions', lines: 2),
          _field(_allergy, 'Allergies'),
          _field(_meds, 'Medications', lines: 2),
          _field(_notes, 'Other notes (doctor, hospital)', lines: 2),
          Text('Emergency contacts', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (var i = 0; i < _slots; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _cName[i],
                      decoration: InputDecoration(
                          labelText: 'Contact ${i + 1} name',
                          border: const OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _cPhone[i],
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                          labelText: 'Phone', border: OutlineInputBorder()),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Call',
                    icon: const Icon(Icons.call),
                    onPressed: () => dialNumber(_cPhone[i].text),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
    );
  }
}
