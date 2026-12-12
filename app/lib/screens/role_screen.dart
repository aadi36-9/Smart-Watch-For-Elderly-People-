import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';
import 'scan_screen.dart';

class RoleScreen extends StatelessWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.read<AppSettings>();
    return Scaffold(
      appBar: AppBar(title: const Text('ElderWatch')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Who uses this phone?',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: settings.chooseElder,
            icon: const Icon(Icons.watch),
            label: const Text('The person wearing the watch'),
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ScanScreen())),
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Family member: scan QR code'),
          ),
          const SizedBox(height: 16),
          const Text(
              'The QR code is on the watch wearer\'s phone, under "Pair family".'),
        ],
      ),
    );
  }
}
