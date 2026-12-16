import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/app_settings.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/theme_picker.dart';

/// Elder phone: shows the pairing QR (Stitch "QR pairing").
class PairingScreen extends StatelessWidget {
  const PairingScreen({super.key});

  Future<void> _renew(BuildContext context) async {
    final settings = context.read<AppSettings>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate a new code?'),
        content: const Text(
            'Everyone paired now stops receiving data. Only people who scan the new code will connect.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Generate')),
        ],
      ),
    );
    if (ok == true) {
      await settings.rotateToken(); // old family phones stop receiving data
      if (context.mounted) Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettings>();
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('QR pairing'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(CareWatchTokens.spaceXl),
              child: Column(children: [
                Text('Pair a family phone', style: t.headlineSmall),
                const SizedBox(height: 4),
                Text('Ask your caregiver to scan this code in Family mode.',
                    style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant),
                    textAlign: TextAlign.center),
                const SizedBox(height: CareWatchTokens.spaceLg),
                // Always white with dark modules: cameras need the contrast.
                Container(
                  padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(CareWatchTokens.radiusCard),
                    border: Border.all(color: s.outlineVariant, width: 2),
                  ),
                  child: QrImageView(
                    data: AppSettings.pairUri(settings.familyCode),
                    size: 220,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: CareWatchTokens.spaceLg),
                Text(
                    'Anyone who scans this sees live health data, medical information, medicine reminders and location. Show it only to family.',
                    style: t.bodyMedium,
                    textAlign: TextAlign.center),
              ]),
            ),
          ),
          FilledButton.tonalIcon(
            onPressed: () => _renew(context),
            icon: const Icon(Icons.refresh),
            label: const Text('Generate new code (unpair all)'),
          ),
        ],
      ),
    );
  }
}
