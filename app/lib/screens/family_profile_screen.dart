import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/emergency_info.dart';
import '../models/profile.dart';
import '../services/app_settings.dart';
import '../services/links.dart';
import '../services/profile_service.dart';
import 'emergency_view_screen.dart';
import 'profile_screen.dart';

/// Standalone page.
class FamilyProfileScreen extends StatelessWidget {
  const FamilyProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const FamilyProfileBody(),
      );
}

/// Family side: the elder's profile, medical ID, my own name, other family.
class FamilyProfileBody extends StatefulWidget {
  const FamilyProfileBody({super.key});

  @override
  State<FamilyProfileBody> createState() => _FamilyProfileBodyState();
}

class _FamilyProfileBodyState extends State<FamilyProfileBody> {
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
    return ListView(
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
              return StreamBuilder<ElderProfile?>(
                stream: svc.watchProfile(),
                builder: (context, ps) => EmergencyView(info: e, profile: ps.data),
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
    );
  }
}
