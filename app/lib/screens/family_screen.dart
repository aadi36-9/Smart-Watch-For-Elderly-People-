import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';
import '../services/family_service.dart';

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FamilyService>();
    final code = context.read<AppSettings>().familyCode;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ElderWatch · Family'),
        actions: [
          IconButton(
            tooltip: 'Leave',
            icon: const Icon(Icons.logout),
            onPressed: context.read<AppSettings>().reset,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: Icon(Icons.notifications_active,
                  color: f.joined ? Colors.green : Colors.orange),
              title: Text(f.joined ? 'Receiving alerts' : 'Connecting…'),
              subtitle: Text('Family code $code'),
            ),
          ),
          const SizedBox(height: 16),
          Text('Alerts', style: Theme.of(context).textTheme.titleMedium),
          if (f.alerts.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                  'Alerts appear as notifications. This list fills while the app is open or when you tap a notification.'),
            ),
          for (final a in f.alerts)
            ListTile(
              leading: const Icon(Icons.warning_amber),
              title: Text(a.title),
              subtitle: Text('${a.body}\n${a.at.toLocal()}'),
              isThreeLine: true,
            ),
        ],
      ),
    );
  }
}
