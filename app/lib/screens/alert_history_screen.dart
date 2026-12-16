import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/family_service.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/alert_tile.dart';

/// Family tab: alerts with All / Critical / Warning filter (Stitch "Alert history").
/// [Certain] Only the last hour exists: the database overwrites itself (D15).
class AlertHistoryBody extends StatefulWidget {
  const AlertHistoryBody({super.key});

  @override
  State<AlertHistoryBody> createState() => _AlertHistoryBodyState();
}

class _AlertHistoryBodyState extends State<AlertHistoryBody> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FamilyService>();
    final all = f.alerts;
    bool isCritical(FamilyAlert a) => alertTone(a.type) == Tone.critical;
    final critical = all.where(isCritical).length;
    final other = all.length - critical;
    final shown = switch (_filter) {
      'critical' => all.where(isCritical).toList(),
      'warning' => all.where((a) => !isCritical(a)).toList(),
      _ => all,
    };
    return ListView(
      padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
      children: [
        Text('Last hour · newest first',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: CareWatchTokens.spaceMd),
        Wrap(spacing: 8, children: [
          ChoiceChip(
              label: Text('All (${all.length})'),
              selected: _filter == 'all',
              onSelected: (_) => setState(() => _filter = 'all')),
          ChoiceChip(
              label: Text('Critical ($critical)'),
              selected: _filter == 'critical',
              onSelected: (_) => setState(() => _filter = 'critical')),
          ChoiceChip(
              label: Text('Warning ($other)'),
              selected: _filter == 'warning',
              onSelected: (_) => setState(() => _filter = 'warning')),
        ]),
        const SizedBox(height: CareWatchTokens.spaceMd),
        if (shown.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.check_circle_outline),
              title: Text('No alerts'),
            ),
          ),
        for (final a in shown)
          AlertTile(type: a.type, title: a.title, at: a.at, detail: a.body),
        const SizedBox(height: CareWatchTokens.space2xl),
      ],
    );
  }
}
