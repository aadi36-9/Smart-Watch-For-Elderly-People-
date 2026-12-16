import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/profile.dart';
import '../services/app_config.dart';
import '../services/app_settings.dart';
import '../services/profile_service.dart';

String lastSeenText(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 2) return 'active now';
  if (d.inHours < 1) return 'seen ${d.inMinutes} min ago';
  if (d.inDays < 1) return 'seen ${d.inHours} h ago';
  return 'seen ${d.inDays} d ago';
}

class MemberList extends StatelessWidget {
  const MemberList({super.key, required this.stream, this.hideId});
  final Stream<List<FamilyMember>> stream;
  final String? hideId; // family side: hide this phone from the list

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<FamilyMember>>(
      stream: stream,
      builder: (context, snap) {
        final all = (snap.data ?? const <FamilyMember>[])
            .where((m) => m.id != hideId)
            .toList();
        if (!AppConfig.firebaseReady) {
          return const Text('Database not configured.');
        }
        if (all.isEmpty) return const Text('Nobody else connected yet.');
        return Column(
          children: [
            for (final m in all)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                    child: Text(ElderProfile(name: m.name).initials)),
                title: Text(m.name),
                subtitle: Text(lastSeenText(m.lastSeen)),
              ),
          ],
        );
      },
    );
  }
}

/// Elder side: edit own profile, see who is connected.
class ElderProfileScreen extends StatefulWidget {
  const ElderProfileScreen({super.key});

  @override
  State<ElderProfileScreen> createState() => _ElderProfileScreenState();
}

class _ElderProfileScreenState extends State<ElderProfileScreen> {
  late final TextEditingController _name, _age, _phone;

  @override
  void initState() {
    super.initState();
    final p = context.read<AppSettings>().profile;
    _name = TextEditingController(text: p.name);
    _age = TextEditingController(text: p.age?.toString() ?? '');
    _phone = TextEditingController(text: p.phone);
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final settings = context.read<AppSettings>();
    final age = int.tryParse(_age.text.trim());
    final p = ElderProfile(
      name: _name.text.trim(),
      age: (age != null && age > 0 && age < 130) ? age : null,
      phone: _phone.text.trim(),
    );
    await settings.saveProfile(p);
    await ProfileService(settings.familyCode).pushProfile(p);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Profile saved')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final token = context.read<AppSettings>().familyCode;
    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _name,
              builder: (_, v, __) => CircleAvatar(
                radius: 36,
                child: Text(ElderProfile(name: v.text).initials,
                    style: const TextStyle(fontSize: 28)),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _age,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Age', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
                labelText: 'Phone number (optional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          const Text(
              'Name, age and phone are shown to paired family. Medical details are not shared; they stay on this phone.'),
          const SizedBox(height: 12),
          FilledButton(onPressed: _save, child: const Text('Save')),
          const SizedBox(height: 24),
          Text('Connected family', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          MemberList(stream: ProfileService(token).watchMembers()),
          const SizedBox(height: 8),
          const Text(
              'To remove someone, use "New code (unpair all)" in Pair family, then let only the people you trust scan again.'),
        ],
      ),
    );
  }
}
