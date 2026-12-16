import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../ble/watch_service.dart';
import '../models/vitals.dart';
import '../services/app_config.dart';
import '../services/app_settings.dart';
import '../services/links.dart';
import '../services/phone_battery.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/alert_tile.dart';
import '../widgets/location_map.dart';
import '../widgets/theme_picker.dart';
import '../widgets/vital_tile.dart';
import 'emergency_screen.dart';
import 'profile_screen.dart';

/// Elder mode home. Layout: docs/DECISIONS.md D34.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WatchService>();
    final settings = context.watch<AppSettings>();
    final v = w.vitals;
    final t = Theme.of(context).textTheme;
    final recentFall = v?.fallActive == true ||
        (w.alerts.isNotEmpty &&
            w.alerts.first.type == AlertType.fall &&
            DateTime.now().difference(w.alerts.first.at).inMinutes < 2);
    final name = settings.profile.name.trim();

    return Scaffold(
      appBar: AppBar(
        title: const Text('CareWatch'),
        actions: const [ThemeButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        children: [
          if (recentFall)
            const StatusBanner(
              icon: Icons.personal_injury,
              title: 'Possible fall detected',
              subtitle: 'Family has been alerted.',
            ),
          if (!w.bluetoothOn && !w.demo)
            StatusBanner(
              icon: Icons.bluetooth_disabled,
              tone: Tone.warn,
              title: 'Bluetooth is off',
              subtitle: 'The watch cannot connect until it is on.',
              action: FilledButton(
                  onPressed: w.requestBluetoothOn, child: const Text('Turn on')),
            ),

          // ---- Header: who, connection, batteries
          Card(
            child: Padding(
              padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(CareWatchTokens.radiusMd),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const ElderProfileScreen())),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 28,
                        child: Text(settings.profile.initials, style: t.headlineSmall),
                      ),
                      const SizedBox(width: CareWatchTokens.spaceMd),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name.isEmpty ? 'Set up your profile' : 'Hello, $name',
                              style: t.headlineSmall),
                          Text('Profile and connected family', style: t.bodyMedium),
                        ]),
                      ),
                      const Icon(Icons.chevron_right),
                    ]),
                  ),
                  const SizedBox(height: CareWatchTokens.spaceMd),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _LinkChip(link: w.link),
                    InfoChip(
                      icon: Icons.watch,
                      label: v == null ? 'Watch --' : (v.worn ? 'Worn' : 'Not worn'),
                      tone: v != null && !v.worn ? Tone.warn : Tone.neutral,
                    ),
                    InfoChip(
                        icon: Icons.battery_std,
                        label: v?.battery == null ? 'Watch --' : 'Watch ${v!.battery}%'),
                    FutureBuilder<int?>(
                      future: PhoneBattery.read(),
                      builder: (_, snap) => InfoChip(
                          icon: Icons.smartphone,
                          label: snap.data == null ? 'Phone --' : 'Phone ${snap.data}%'),
                    ),
                  ]),
                ],
              ),
            ),
          ),

          // ---- Emergency information (the important action)
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: ListTile(
              minTileHeight: 72,
              leading: Icon(Icons.medical_information,
                  color: Theme.of(context).colorScheme.onPrimaryContainer, size: 32),
              title: Text('Emergency information',
                  style: t.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimaryContainer)),
              subtitle: Text(
                  settings.emergency.isEmpty
                      ? 'Not set. Tap to add medical ID and contacts.'
                      : 'Medical ID and ${settings.emergency.contacts.length} contact(s)',
                  style: t.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimaryContainer)),
              trailing: Icon(Icons.chevron_right,
                  color: Theme.of(context).colorScheme.onPrimaryContainer),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const EmergencyScreen())),
            ),
          ),

          // ---- Vitals
          const SectionTitle('Vitals'),
          TileRow(
            left: VitalTile(
                icon: Icons.favorite,
                label: 'Heart rate',
                value: v == null || v.heartRate == 0 ? '--' : '${v.heartRate}',
                unit: 'bpm'),
            right: VitalTile(
                icon: Icons.air,
                label: 'SpO2',
                value: v == null || v.spo2 == 0 ? '--' : '${v.spo2}',
                unit: '%'),
          ),
          TileRow(
            left: VitalTile(
                icon: Icons.thermostat,
                label: 'Temperature',
                value: v?.tempC == null ? '--' : v!.tempC!.toStringAsFixed(1),
                unit: '°C'),
            right: VitalTile(
                icon: Icons.directions_walk,
                label: 'Steps',
                value: v?.steps == null ? '--' : '${v!.steps}'),
          ),

          // ---- Location
          const SectionTitle('Location'),
          if (v?.gpsFix == true) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.location_on),
                title: Text(
                    '${v!.lat!.toStringAsFixed(4)}, ${v.lon!.toStringAsFixed(4)}',
                    style: careWatchMono(t.titleMedium)),
                subtitle: const Text('Tap to open in Google Maps'),
                onTap: () => openInMaps(v.lat!, v.lon!),
              ),
            ),
            LocationMap(lat: v.lat!, lon: v.lon!),
          ] else
            const Card(
              child: ListTile(
                leading: Icon(Icons.location_off),
                title: Text('No GPS fix'),
                subtitle: Text('The map appears when the watch finds a signal.'),
              ),
            ),

          // ---- Family
          const SectionTitle('Family'),
          Card(
            child: ListTile(
              minTileHeight: 64,
              leading: const Icon(Icons.qr_code_2),
              title: const Text('Pair family'),
              subtitle: const Text('Show a QR code for family to scan'),
              onTap: () => _showPairing(context),
            ),
          ),

          // ---- Tools
          const SectionTitle('Tools'),
          OutlinedButton.icon(
            onPressed: w.link == LinkState.connected ? w.buzzTest : null,
            icon: const Icon(Icons.vibration),
            label: const Text('Buzz watch (test)'),
          ),
          if (AppConfig.demoEnabled) ...[
            const SizedBox(height: CareWatchTokens.spaceSm),
            OutlinedButton.icon(
              onPressed: w.demo ? w.stopDemo : w.startDemo,
              icon: Icon(w.demo ? Icons.stop : Icons.science),
              label: Text(w.demo ? 'Stop demo' : 'Demo mode (no watch needed)'),
            ),
          ],
          if (AppConfig.demoEnabled && w.demo) ...[
            const SizedBox(height: CareWatchTokens.spaceSm),
            OutlinedButton.icon(
              onPressed: () => w.simulateAlert(AlertType.fall),
              icon: const Icon(Icons.personal_injury),
              label: const Text('Simulate fall alert'),
            ),
          ],

          // ---- Alerts
          const SectionTitle('Alerts'),
          if (w.alerts.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.check_circle_outline),
                title: Text('No alerts yet'),
              ),
            ),
          for (final a in w.alerts) AlertTile(type: a.type, title: a.title, at: a.at),
          const SizedBox(height: CareWatchTokens.space2xl),
        ],
      ),
    );
  }
}

void _showPairing(BuildContext context) {
  final settings = context.read<AppSettings>();
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Family pairing'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(8),
            child: QrImageView(
                data: AppSettings.pairUri(settings.familyCode), size: 220),
          ),
          const SizedBox(height: 12),
          const Text(
              'Anyone who scans this sees live health data, medical information and location. Show it only to family.'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            settings.rotateToken(); // old family phones stop receiving data
            Navigator.of(ctx).pop();
          },
          child: const Text('New code (unpair all)'),
        ),
        TextButton(
            onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
      ],
    ),
  );
}

class _LinkChip extends StatelessWidget {
  const _LinkChip({required this.link});
  final LinkState link;

  @override
  Widget build(BuildContext context) {
    final (label, icon, tone) = switch (link) {
      LinkState.connected => ('Watch connected', Icons.bluetooth_connected, Tone.ok),
      LinkState.scanning => ('Searching…', Icons.bluetooth_searching, Tone.warn),
      LinkState.connecting => ('Connecting…', Icons.bluetooth_searching, Tone.warn),
      LinkState.lost => ('Out of range', Icons.bluetooth_disabled, Tone.critical),
      LinkState.idle => ('Not started', Icons.bluetooth, Tone.neutral),
    };
    return InfoChip(icon: icon, label: label, tone: tone);
  }
}
