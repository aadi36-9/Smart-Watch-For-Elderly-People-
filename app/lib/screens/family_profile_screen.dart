import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/emergency_info.dart';
import '../models/profile.dart';
import '../services/app_settings.dart';
import '../services/links.dart';
import '../services/profile_service.dart';
import 'profile_screen.dart';

/// Family side: the elder's profile (read only), my own name, other family.
class FamilyProfileScreen extends StatefulWidget {
  const FamilyProfileScreen({super.key});

  @override
  State<FamilyProfileScreen> createState() => _FamilyProfileScreenState();
}

class _FamilyProfileScreenState extends State<FamilyProfileScreen> {
  late final TextEditingController _me;

  @override
  void initState() {
    super.initState();
    _me = TextEditingController(text: context.read<AppSettings>().familyName);
  }

  @override
  void dispose() {
    _me.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final s = context.read<AppSettings>();
    final name = _me.text.trim();
    if (name.isEmpty) return;
    await s.saveFamilyName(name);
    await ProfileService(s.familyCode).registerMember(s.memberId, name);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Name saved')));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppSettings>();
    final svc = ProfileService(s.familyCode);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StreamBuilder<ElderProfile?>(
            stream: svc.watchProfile(),
            builder: (context, snap) {
              final p = snap.data;
              if (p == null || p.isEmpty) {
                return const Card(
                  child: ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Elder has not set a profile yet'),
                  ),
                );
              }
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      CircleAvatar(
                          radius: 36,
                          child: Text(p.initials, style: const TextStyle(fontSize: 28))),
                      const SizedBox(height: 12),
                      Text(p.name.isEmpty ? 'Unnamed' : p.name,
                          style: Theme.of(context).textTheme.headlineSmall),
                      if (p.age != null) Text('Age ${p.age}'),
                      if (p.phone.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => dialNumber(p.phone),
                          icon: const Icon(Icons.call),
                          label: Text(p.phone),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text('Medical information', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          StreamBuilder<EmergencyInfo?>(
            stream: svc.watchMedical(),
            builder: (context, snap) {
              final e = snap.data;
              if (e == null || e.isEmpty) {
                return const Card(
                  child: ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Elder has not added medical information yet'),
                  ),
                );
              }
              Widget row(String label, String value) => value.trim().isEmpty
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: Theme.of(context).textTheme.labelMedium),
                          Text(value),
                        ],
                      ),
                    );
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      row('Blood group', e.bloodGroup),
                      row('Conditions', e.conditions),
                      row('Allergies', e.allergies),
                      row('Medications', e.medications),
                      row('Notes', e.notes),
                      for (final c in e.contacts.where((c) => !c.isEmpty))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(c.name.isEmpty ? c.phone : c.name),
                          subtitle: Text(c.phone),
                          trailing: IconButton(
                            icon: const Icon(Icons.call),
                            tooltip: 'Call',
                            onPressed: () => dialNumber(c.phone),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Text('My name', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _me,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Shown to the elder and other family',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _saveName, child: const Text('Save name')),
          const SizedBox(height: 24),
          Text('Other connected family',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          MemberList(stream: svc.watchMembers(), hideId: s.memberId),
        ],
      ),
    );
  }
}
