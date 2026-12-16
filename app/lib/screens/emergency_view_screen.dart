import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/emergency_info.dart';
import '../models/profile.dart';
import '../services/app_settings.dart';
import '../services/links.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/vital_tile.dart';
import 'emergency_screen.dart';

List<String> _splitList(String raw) => raw
    .split(RegExp(r'[,;\n]'))
    .map((e) => e.trim())
    .where((e) => e.isNotEmpty)
    .toList();

/// Read-only medical ID (Stitch "Emergency info"): blood group, allergies,
/// medicines, contacts with call buttons. Used on both phones.
class EmergencyView extends StatelessWidget {
  const EmergencyView({super.key, required this.info, this.profile});
  final EmergencyInfo info;
  final ElderProfile? profile;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    final w = Theme.of(context).extension<WarningColors>()!;
    final name = info.name.trim().isNotEmpty ? info.name.trim() : (profile?.name.trim() ?? '');
    final age = profile?.age;
    final allergies = _splitList(info.allergies);
    final meds = _splitList(info.medications);
    final conditions = _splitList(info.conditions);
    final contacts = info.contacts.where((c) => !c.isEmpty).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: s.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(CareWatchTokens.spaceXl),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                      'Medical ID${name.isEmpty ? '' : ' · $name'}${age == null ? '' : ' ($age)'}',
                      style: t.labelMedium?.copyWith(color: s.onErrorContainer)),
                  Text(
                      info.bloodGroup.trim().isEmpty
                          ? 'Blood group not set'
                          : 'Blood: ${info.bloodGroup.trim()}',
                      style: t.displayLarge?.copyWith(color: s.onErrorContainer)),
                ]),
              ),
              Icon(Icons.bloodtype, size: 40, color: s.onErrorContainer),
            ]),
          ),
        ),
        if (allergies.isNotEmpty) ...[
          const SectionTitle('Allergies'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in allergies)
              Chip(
                avatar: Icon(Icons.warning_amber, size: 18, color: w.onWarningContainer),
                label: Text(a, style: t.labelLarge?.copyWith(color: w.onWarningContainer)),
                backgroundColor: w.warningContainer,
                side: BorderSide.none,
                materialTapTargetSize: MaterialTapTargetSize.padded,
              ),
          ]),
        ],
        if (conditions.isNotEmpty) ...[
          const SectionTitle('Conditions'),
          for (final c in conditions)
            Card(child: ListTile(leading: const Icon(Icons.healing), title: Text(c))),
        ],
        if (meds.isNotEmpty) ...[
          const SectionTitle('Daily medicines'),
          for (final m in meds)
            Card(child: ListTile(leading: Icon(Icons.medication, color: s.primary), title: Text(m))),
        ],
        if (info.notes.trim().isNotEmpty) ...[
          const SectionTitle('Notes'),
          Card(child: ListTile(title: Text(info.notes.trim()))),
        ],
        const SectionTitle('Emergency contacts'),
        if (contacts.isEmpty)
          const Card(child: ListTile(leading: Icon(Icons.info_outline), title: Text('No contacts added yet'))),
        for (final c in contacts)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.name.isEmpty ? c.phone : c.name, style: t.titleLarge),
                    if (c.name.isNotEmpty)
                      Text(c.phone, style: careWatchMono(t.bodyMedium?.copyWith(color: s.onSurfaceVariant))),
                  ]),
                ),
                FilledButton.icon(
                  onPressed: () => dialNumber(c.phone),
                  icon: const Icon(Icons.call),
                  label: const Text('Call'),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}

/// Elder phone: read view with an Edit button.
class EmergencyViewScreen extends StatelessWidget {
  const EmergencyViewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppSettings>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency info'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const EmergencyScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        children: [
          if (s.emergency.isEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('Nothing added yet'),
                subtitle: const Text('Tap to add blood group, allergies, medicines and contacts.'),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => const EmergencyScreen())),
              ),
            )
          else
            EmergencyView(info: s.emergency, profile: s.profile),
          const SizedBox(height: CareWatchTokens.space2xl),
        ],
      ),
    );
  }
}
