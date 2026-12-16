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
import '../widgets/location_map.dart';
import 'emergency_screen.dart';
import 'profile_screen.dart';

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
          if (!w.bluetoothOn && !w.demo)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.bluetooth_disabled),
                title: const Text('Bluetooth is off'),
                subtitle: const Text('The watch cannot connect until it is on.'),
                trailing: FilledButton(
                  onPressed: w.requestBluetoothOn,
                  child: const Text('Turn on'),
                ),
              ),
            ),
          _StatusCard(link: w.link),
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_circle),
              title: Text(context.watch<AppSettings>().profile.isEmpty
                  ? 'My profile'
                  : context.watch<AppSettings>().profile.name),
              subtitle: const Text('Profile and connected family'),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const ElderProfileScreen())),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: const Text('Pair family'),
              subtitle: const Text('Show a QR code for family to scan'),
              onTap: () => _showPairing(context),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.medical_information),
              title: const Text('Emergency information'),
              subtitle: Text(context.watch<AppSettings>().emergency.isEmpty
                  ? 'Not set. Tap to add medical ID and contacts.'
                  : 'Medical ID and ${context.watch<AppSettings>().emergency.contacts.length} contact(s)'),
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const EmergencyScreen())),
            ),
          ),
          const SizedBox(height: 12),
          // Rows sized by content, not a fixed aspect ratio, so long text
          // (GPS coordinates, large system font) never overflows.
          _TileRow(
            left: _Tile('Heart rate',
                v == null || v.heartRate == 0 ? '--' : '${v.heartRate} bpm'),
            right: _Tile('Temperature',
                v?.tempC == null ? '--' : '${v!.tempC!.toStringAsFixed(1)} °C'),
          ),
          const SizedBox(height: 12),
          _TileRow(
            left: _Tile('SpO2',
                v == null || v.spo2 == 0 ? '--' : '${v.spo2} %'),
            right: _Tile('Steps', v?.steps == null ? '--' : '${v!.steps}'),
          ),
          const SizedBox(height: 12),
          FutureBuilder<int?>(
            future: PhoneBattery.read(),
            builder: (context, snap) => _TileRow(
              left: _Tile('Watch battery',
                  v?.battery == null ? '--' : '${v!.battery} %'),
              right: _Tile('Phone battery',
                  snap.data == null ? '--' : '${snap.data} %'),
            ),
          ),
          const SizedBox(height: 12),
          _TileRow(
            left: _Tile('Worn', v == null ? '--' : (v.worn ? 'Yes' : 'No')),
            right: v?.gpsFix == true
                ? _Tile(
                    'Location',
                    '${v!.lat!.toStringAsFixed(4)}, ${v.lon!.toStringAsFixed(4)}',
                    onTap: () => openInMaps(v.lat!, v.lon!),
                    hint: 'Tap to open in Maps',
                    mono: true)
                : _Tile('Location', 'No GPS fix'),
          ),
          if (v?.gpsFix == true) ...[
            const SizedBox(height: 12),
            LocationMap(lat: v!.lat!, lon: v.lon!),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: w.link == LinkState.connected ? w.buzzTest : null,
            icon: const Icon(Icons.vibration),
            label: const Text('Buzz watch (test)'),
          ),
          if (AppConfig.demoEnabled)
          OutlinedButton.icon(
            onPressed: w.demo ? w.stopDemo : w.startDemo,
            icon: Icon(w.demo ? Icons.stop : Icons.science),
            label: Text(w.demo ? 'Stop demo' : 'Demo mode (no watch needed)'),
          ),
          if (AppConfig.demoEnabled && w.demo)
            OutlinedButton.icon(
              onPressed: () => w.simulateAlert(AlertType.fall),
              icon: const Icon(Icons.personal_injury),
              label: const Text('Simulate fall alert'),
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
              'Anyone who scans this sees live health data and location. Show it only to family.'),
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

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.link});
  final LinkState link;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warn = Theme.of(context).extension<WarningColors>()!.warning;
    final (label, color) = switch (link) {
      LinkState.connected => ('Watch connected', scheme.primary),
      LinkState.scanning => ('Searching for watch…', warn),
      LinkState.connecting => ('Connecting…', warn),
      LinkState.lost => ('Watch out of range', scheme.error),
      LinkState.idle => ('Not started', scheme.outline),
    };
    return Card(
      child: ListTile(
        leading: Icon(Icons.watch, color: color),
        title: Text(label),
      ),
    );
  }
}

class _TileRow extends StatelessWidget {
  const _TileRow({required this.left, required this.right});
  final Widget left, right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, {this.onTap, this.hint, this.mono = false});
  final String label, value;
  final bool mono;
  final VoidCallback? onTap;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(value,
                  style: mono
                      ? careWatchMono(theme.textTheme.titleMedium)
                      : theme.textTheme.titleLarge),
              if (onTap != null && hint != null) ...[
                const SizedBox(height: 4),
                Text(hint!,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: theme.colorScheme.primary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
