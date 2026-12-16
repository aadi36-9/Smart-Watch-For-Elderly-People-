import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/medication.dart';
import '../services/medication_service.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/vital_tile.dart';

/// Medicine reminders: same list on the elder and family phones (D36).
class MedicationsBody extends StatelessWidget {
  const MedicationsBody({super.key});

  Future<void> _edit(BuildContext context, [Medication? existing]) async {
    final svc = context.read<MedicationService>();
    final result = await showModalBottomSheet<Medication>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _MedicationForm(existing: existing),
    );
    if (result != null) await svc.upsert(result);
  }

  Future<void> _confirmDelete(BuildContext context, Medication m) async {
    final svc = context.read<MedicationService>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${m.name}?'),
        content: const Text('Its reminders are removed on both phones.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await svc.remove(m.id);
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<MedicationService>();
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    final next = nextDose(svc.items, DateTime.now());
    String when(DateTime at) {
      final d = at.difference(DateTime.now());
      if (d.inMinutes < 60) return 'in ${d.inMinutes < 1 ? 1 : d.inMinutes} min';
      if (d.inHours < 24) return 'in ${d.inHours} h';
      return 'tomorrow';
    }

    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(
              CareWatchTokens.spaceLg, CareWatchTokens.spaceLg, CareWatchTokens.spaceLg, 96),
          children: [
            StatusBanner(
              icon: Icons.alarm,
              tone: next == null ? Tone.neutral : Tone.ok,
              title: next == null
                  ? 'No reminders yet'
                  : 'Next: ${next.med.name} ${Medication.timeText(next.at.hour * 60 + next.at.minute)}',
              subtitle: next == null
                  ? 'Tap Add medicine to set one.'
                  : when(next.at) + (next.med.dose.isEmpty ? '' : ' · ${next.med.dose}'),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: CareWatchTokens.spaceSm),
              child: Text(
                  svc.ring
                      ? 'Reminders ring on this phone, even without internet.'
                      : 'Reminders ring on the elder\'s phone. You can add or change them here.',
                  style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
            ),
            if (svc.error != null)
              Text(svc.error!, style: t.bodyMedium?.copyWith(color: s.error)),
            if (svc.todayDoses().isNotEmpty) ...[
              const SectionTitle('Today'),
              Card(
                child: Column(children: [
                  for (final d in svc.todayDoses())
                    _DoseRow(dose: d, onTaken: () => svc.markTaken(d.med, d.minutes)),
                ]),
              ),
              if (svc.ring)
                Padding(
                  padding: const EdgeInsets.only(bottom: CareWatchTokens.spaceSm),
                  child: Text(
                      'If a dose is not marked taken within 30 minutes, your family gets an alert.',
                      style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
                ),
              const SectionTitle('All medicines'),
            ],
            for (final m in svc.items)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(Icons.medication, color: s.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m.name, style: t.titleLarge),
                          if (m.dose.isNotEmpty)
                            Text(m.dose, style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
                        ]),
                      ),
                      IconButton(
                          tooltip: 'Edit',
                          icon: const Icon(Icons.edit),
                          onPressed: () => _edit(context, m)),
                      IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmDelete(context, m)),
                    ]),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final time in m.times)
                        InfoChip(icon: Icons.alarm, label: Medication.timeText(time)),
                      if (m.times.isEmpty)
                        Text('No times set', style: t.bodyMedium),
                    ]),
                    if (m.note.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(m.note, style: t.bodyMedium),
                    ],
                  ]),
                ),
              ),
          ],
        ),
        Positioned(
          right: CareWatchTokens.spaceLg,
          bottom: CareWatchTokens.spaceLg,
          child: FloatingActionButton.extended(
            onPressed: () => _edit(context),
            icon: const Icon(Icons.add),
            label: const Text('Add medicine'),
          ),
        ),
      ],
    );
  }
}

/// Standalone page (elder opens it from home).
class MedicationsScreen extends StatelessWidget {
  const MedicationsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Medicine reminders')),
        body: const MedicationsBody(),
      );
}

class _MedicationForm extends StatefulWidget {
  const _MedicationForm({this.existing});
  final Medication? existing;

  @override
  State<_MedicationForm> createState() => _MedicationFormState();
}

class _MedicationFormState extends State<_MedicationForm> {
  late final TextEditingController _name, _dose, _note;
  late List<int> _times;
  String? _err;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _dose = TextEditingController(text: e?.dose ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _times = [...?e?.times];
  }

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 8, minute: 0));
    if (picked == null) return;
    final v = picked.hour * 60 + picked.minute;
    setState(() {
      if (!_times.contains(v)) _times = [..._times, v]..sort();
    });
  }

  void _save() {
    if (_name.text.trim().isEmpty) {
      setState(() => _err = 'Enter the medicine name');
      return;
    }
    if (_times.isEmpty) {
      setState(() => _err = 'Add at least one time');
      return;
    }
    final base = widget.existing ??
        Medication(id: DateTime.now().microsecondsSinceEpoch.toString(), name: '');
    Navigator.of(context).pop(base.copyWith(
      name: _name.text.trim(),
      dose: _dose.text.trim(),
      note: _note.text.trim(),
      times: _times,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(CareWatchTokens.spaceLg, 0, CareWatchTokens.spaceLg,
          MediaQuery.of(context).viewInsets.bottom + CareWatchTokens.spaceLg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.existing == null ? 'Add medicine' : 'Edit medicine',
                style: t.headlineSmall),
            const SizedBox(height: CareWatchTokens.spaceLg),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Medicine name'),
            ),
            const SizedBox(height: CareWatchTokens.spaceMd),
            TextField(
              controller: _dose,
              decoration: const InputDecoration(labelText: 'Dose (for example 10 mg, 1 tablet)'),
            ),
            const SizedBox(height: CareWatchTokens.spaceMd),
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note (for example with food)'),
            ),
            const SizedBox(height: CareWatchTokens.spaceLg),
            Text('Times every day', style: t.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final time in _times)
                InputChip(
                  label: Text(Medication.timeText(time)),
                  onDeleted: () => setState(() => _times = _times.where((x) => x != time).toList()),
                ),
              ActionChip(
                avatar: const Icon(Icons.add_alarm),
                label: const Text('Add time'),
                onPressed: _addTime,
              ),
            ]),
            if (_err != null) ...[
              const SizedBox(height: 8),
              Text(_err!, style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: CareWatchTokens.spaceLg),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ),
    );
  }
}

class _DoseRow extends StatelessWidget {
  const _DoseRow({required this.dose, required this.onTaken});
  final Dose dose;
  final VoidCallback onTaken;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (label, tone) = switch (dose.state) {
      DoseState.taken => ('Taken', Tone.ok),
      DoseState.due => ('Due now', Tone.warn),
      DoseState.missed => ('Missed', Tone.critical),
      DoseState.upcoming => ('Upcoming', Tone.neutral),
      DoseState.past => ('Earlier', Tone.neutral),
    };
    final canMark = dose.state == DoseState.due || dose.state == DoseState.missed;
    return ListTile(
      minTileHeight: 64,
      leading: Icon(
          dose.state == DoseState.taken ? Icons.check_circle : Icons.alarm,
          color: toneColors(context, tone == Tone.neutral ? Tone.ok : tone).fg),
      title: Text(dose.med.name, style: t.titleMedium),
      subtitle: Text(
          '${Medication.timeText(dose.minutes)}${dose.med.dose.isEmpty ? '' : ' · ${dose.med.dose}'}'),
      trailing: canMark
          ? FilledButton(onPressed: onTaken, child: const Text('Taken'))
          : InfoChip(icon: Icons.circle, label: label, tone: tone),
    );
  }
}
