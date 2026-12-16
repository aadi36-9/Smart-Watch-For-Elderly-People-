import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/theme_picker.dart';
import 'scan_screen.dart';

/// Stitch "Role picker".
class RoleScreen extends StatelessWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.read<AppSettings>();
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(CareWatchTokens.spaceXl),
          children: [
            Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                    color: s.primary, borderRadius: BorderRadius.circular(CareWatchTokens.radiusCard)),
                child: Icon(Icons.watch, color: s.onPrimary, size: 28),
              ),
              const SizedBox(width: CareWatchTokens.spaceSm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('CareWatch', style: t.titleLarge),
                  Text('Smartwatch companion',
                      style: t.labelSmall?.copyWith(color: s.onSurfaceVariant)),
                ]),
              ),
              const ThemeButton(),
            ]),
            const SizedBox(height: CareWatchTokens.space3xl),
            Text('Who is using this phone?', style: t.headlineLarge),
            const SizedBox(height: CareWatchTokens.spaceSm),
            Text('Choose a mode. You can switch later from the home screen.',
                style: t.bodyLarge?.copyWith(color: s.onSurfaceVariant)),
            const SizedBox(height: CareWatchTokens.space2xl),
            _RoleCard(
              primary: true,
              icon: Icons.elderly,
              iconBg: s.primaryContainer,
              iconFg: s.onPrimaryContainer,
              title: 'Elder mode',
              body: 'Vitals, location, medicine reminders and one-tap emergency info.',
              onTap: settings.chooseElder,
            ),
            const SizedBox(height: CareWatchTokens.spaceLg),
            _RoleCard(
              icon: Icons.diversity_1,
              iconBg: s.tertiaryContainer,
              iconFg: s.onTertiaryContainer,
              title: 'Family mode',
              body: 'Caregiver dashboard with heart rate trends, alerts and medicines. Scan the elder\'s QR code.',
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const ScanScreen())),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.body,
    required this.onTap,
    this.primary = false,
  });
  final IconData icon;
  final Color iconBg, iconFg;
  final String title, body;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CareWatchTokens.radiusCard),
        side: BorderSide(color: primary ? s.primary : s.outlineVariant, width: primary ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(CareWatchTokens.spaceXl),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                  color: iconBg, borderRadius: BorderRadius.circular(CareWatchTokens.radiusCard)),
              child: Icon(icon, color: iconFg, size: 32),
            ),
            const SizedBox(width: CareWatchTokens.spaceLg),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: t.headlineSmall),
                const SizedBox(height: 4),
                Text(body, style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
              ]),
            ),
            Icon(Icons.chevron_right, size: 28, color: primary ? s.primary : s.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}
