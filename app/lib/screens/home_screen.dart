import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ble/watch_service.dart';
import '../services/app_settings.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WatchService>();
    final v = w.vitals;
    return Scaffold(
      appBar: AppBar(title: const Text('ElderWatch')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _StatusCard(link: w.link),
          Card(
            child: ListTile(
              leading: const Icon(Icons.family_restroom),
              title: Text('Family code: ${context.read<AppSettings>().familyCode}'),
              subtitle: const Text('Family members enter this in their app'),
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.6,
            children: [
              _Tile('Heart rate',
                  v == null || v.heartRate == 0 ? '--' : '${v.heartRate} bpm'),
              _Tile('Temperature',
                  v?.tempC == null ? '--' : '${v!.tempC!.toStringAsFixed(1)} °C'),
              _Tile('Worn', v == null ? '--' : (v.worn ? 'Yes' : 'No')),
              _Tile(
                  'Location',
                  v?.gpsFix == true
                      ? '${v!.lat!.toStringAsFixed(4)}, ${v.lon!.toStringAsFixed(4)}'
                      : 'No GPS fix'),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: w.link == LinkState.connected ? w.buzzTest : null,
            icon: const Icon(Icons.vibration),
            label: const Text('Buzz watch (test)'),
          ),
          const SizedBox(height: 16),
          Text('Alerts', style: Theme.of(context).textTheme.titleMedium),
          if (w.alerts.isEmpty) const Text('None yet'),
          for (final a in w.alerts)
            ListTile(
              leading: const Icon(Icons.warning_amber),
              title: Text(a.title),
              subtitle: Text(a.at.toLocal().toString()),
            ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.link});
  final LinkState link;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (link) {
      LinkState.connected => ('Watch connected', Colors.green),
      LinkState.scanning => ('Searching for watch…', Colors.orange),
      LinkState.connecting => ('Connecting…', Colors.orange),
      LinkState.lost => ('Watch out of range', Colors.red),
      LinkState.idle => ('Not started', Colors.grey),
    };
    return Card(
      child: ListTile(
        leading: Icon(Icons.watch, color: color),
        title: Text(label),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}
