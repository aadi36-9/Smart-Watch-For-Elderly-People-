import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/theme_picker.dart';
import 'scan_screen.dart';

class RoleScreen extends StatelessWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.read<AppSettings>();
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('CareWatch'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(CareWatchTokens.space2xl),
        children: [
          Icon(Icons.favorite, size: 56, color: scheme.primary),
          const SizedBox(height: CareWatchTokens.spaceLg),
          Text('Who uses this phone?', style: t.headlineMedium),
          const SizedBox(height: CareWatchTokens.spaceSm),
          Text('Pick one. You can change it later.', style: t.bodyLarge),
          const SizedBox(height: CareWatchTokens.space2xl),
          Card(
            color: scheme.primaryContainer,
            child: ListTile(
              minTileHeight: 88,
              leading: Icon(Icons.watch, size: 36, color: scheme.onPrimaryContainer),
              title: Text('I wear the watch',
                  style: t.titleLarge?.copyWith(color: scheme.onPrimaryContainer)),
              subtitle: Text('See my health readings and pair my family.',
                  style: t.bodyMedium?.copyWith(color: scheme.onPrimaryContainer)),
              onTap: settings.chooseElder,
            ),
          ),
          Card(
            child: ListTile(
              minTileHeight: 88,
              leading: Icon(Icons.qr_code_scanner, size: 36, color: scheme.primary),
              title: Text('I am family', style: t.titleLarge),
              subtitle: Text('Scan the QR code on the watch wearer\'s phone, under "Pair family".',
                  style: t.bodyMedium),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const ScanScreen())),
            ),
          ),
        ],
      ),
    );
  }
}
