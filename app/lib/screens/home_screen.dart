import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ble/watch_service.dart';
import '../models/medication.dart';
import '../models/vitals.dart';
import '../services/app_config.dart';
import '../services/app_settings.dart';
import '../services/medication_service.dart';
import '../services/phone_battery.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/alert_tile.dart';
import '../widgets/location_map.dart';
import '../widgets/theme_picker.dart';
import '../widgets/vital_tile.dart';
import 'emergency_view_screen.dart';
import 'medications_screen.dart';
import 'pairing_screen.dart';
import 'profile_screen.dart';

/// Elder mode home, following the Stitch "Elder Home" screen. D34, D35.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _fallDismissed = false;

  // Pushed routes sit above the providers made in _ElderRoot, so hand the
  // services across explicitly (this caused the MedicationService error).
  void _push(Widget page) {
    final meds = context.read<MedicationService>();
    final watch = context.read<WatchService>();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MultiProvider(
        providers: [
          ChangeNotifierProvider<MedicationService>.value(value: meds),
          ChangeNotifierProvider<WatchService>.value(value: watch),
        ],
        child: page,
      ),
    ));
  }

  Future<void> _switchRole() async {
    final settings = context.read<AppSettings>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Switch mode?'),
        content: const Text('This phone goes back to the first screen. Your saved details stay on this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Switch')),
        ],
      ),
    );
    if (ok == true) await settings.reset();
  }

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WatchService>();
    final settings = context.watch<AppSettings>();
    final meds = context.watch<MedicationService>();
    final v = w.vitals;
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    final warn = Theme.of(context).extension<WarningColors>()!;
    final name = settings.profile.name.trim();

    final recentFall = v?.fallActive == true ||
        (w.alerts.isNotEmpty &&
            w.alerts.first.type == AlertType.fall &&
            DateTime.now().difference(w.alerts.first.at).inMinutes < 2);
    if (!recentFall) _fallDismissed = false;

    // Connection banner (Stitch: connected / searching / Bluetooth off)
    final synced = v == null ? null : DateTime.now().difference(v.receivedAt);
    final (connTone, connIcon, connTitle, connDesc) = (!w.bluetoothOn && !w.demo)
        ? (Tone.critical, Icons.bluetooth_disabled, 'Bluetooth is off', 'Turn on Bluetooth to reconnect')
        : switch (w.link) {
            LinkState.connected => (
                Tone.ok,
                Icons.watch,
                'Watch connected',
                synced == null ? 'Waiting for data' : 'Synced ${timeAgo(v!.receivedAt)}'
              ),
            LinkState.scanning || LinkState.connecting => (
                Tone.warn,
                Icons.bluetooth_searching,
                'Searching for watch',
                'Keep the watch nearby'
              ),
            LinkState.lost => (Tone.critical, Icons.bluetooth_disabled, 'Watch out of range', 'Move closer to reconnect'),
            LinkState.idle => (Tone.neutral, Icons.bluetooth, 'Not started', ''),
          };

    final next = nextDose(meds.items, DateTime.now());
    final dueNow = meds.todayDoses().where((d) => d.state == DoseState.due || d.state == DoseState.missed).toList();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name.isEmpty ? 'Hello' : 'Hello, $name', style: t.headlineMedium),
          FutureBuilderBattery(watch: v?.battery),
        ]),
        actions: const [ThemeButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        children: [
          StatusBanner(
            icon: connIcon,
            tone: connTone,
            title: connTitle,
            subtitle: connDesc.isEmpty ? null : connDesc,
            action: (!w.bluetoothOn && !w.demo)
                ? FilledButton(onPressed: w.requestBluetoothOn, child: const Text('Turn on'))
                : null,
          ),

          // ---- Medicine due: tap Taken so family is not alerted
          for (final d in dueNow.take(2))
            StatusBanner(
              icon: Icons.medication,
              tone: d.state == DoseState.missed ? Tone.critical : Tone.warn,
              title: d.state == DoseState.missed
                  ? 'Missed: ${d.med.name}'
                  : 'Time for ${d.med.name}',
              subtitle:
                  '${Medication.timeText(d.minutes)}${d.med.dose.isEmpty ? '' : ' · ${d.med.dose}'}',
              action: FilledButton(
                  onPressed: () => meds.markTaken(d.med, d.minutes),
                  child: const Text('Taken')),
            ),

          // ---- Fall alert: solid red with two actions
          if (recentFall && !_fallDismissed)
            Card(
              color: s.error,
              child: Padding(
                padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.warning_amber, color: s.onError, size: 32),
                    const SizedBox(width: CareWatchTokens.spaceMd),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Possible fall detected',
                            style: t.headlineSmall?.copyWith(color: s.onError)),
                        Text('Family has been alerted.',
                            style: t.bodyMedium?.copyWith(color: s.onError)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: CareWatchTokens.spaceMd),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: s.onError, foregroundColor: s.error),
                        onPressed: () => _push(const EmergencyViewScreen()),
                        icon: const Icon(Icons.call),
                        label: const Text('Call help'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: s.onError, side: BorderSide(color: s.onError, width: 2)),
                        onPressed: () => setState(() => _fallDismissed = true),
                        child: const Text("I'm okay"),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),

          // ---- Emergency info: prominent
          Card(
            color: s.errorContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CareWatchTokens.radiusCard),
              side: BorderSide(color: s.error, width: 2),
            ),
            child: ListTile(
              minTileHeight: 80,
              leading: Icon(Icons.medical_services, size: 30, color: s.onErrorContainer),
              title: Text('Emergency info', style: t.titleLarge?.copyWith(color: s.onErrorContainer)),
              subtitle: Text(
                  settings.emergency.isEmpty
                      ? 'Not set. Tap to add blood group, allergies and contacts.'
                      : 'Blood group, allergies & ${settings.emergency.contacts.where((c) => !c.isEmpty).length} contact(s)',
                  style: t.bodyMedium?.copyWith(color: s.onErrorContainer)),
              trailing: Icon(Icons.chevron_right, size: 28, color: s.onErrorContainer),
              onTap: () => _push(const EmergencyViewScreen()),
            ),
          ),

          // ---- Medicine reminders
          Card(
            child: ListTile(
              minTileHeight: 72,
              leading: Icon(Icons.alarm, color: s.primary, size: 28),
              title: Text('Medicine reminders', style: t.titleMedium),
              subtitle: Text(next == null
                  ? 'No reminders yet. Tap to add.'
                  : 'Next: ${next.med.name} at ${Medication.timeText(next.at.hour * 60 + next.at.minute)}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _push(const MedicationsScreen()),
            ),
          ),

          // ---- Vitals
          const SectionTitle('Your vitals'),
          TileRow(
            left: VitalTile(
                icon: Icons.favorite,
                iconColor: s.error,
                label: 'Heart rate',
                value: v == null || v.heartRate == 0 ? '--' : '${v.heartRate}',
                unit: 'bpm'),
            right: VitalTile(
                icon: Icons.air,
                iconColor: s.primary,
                label: 'SpO2',
                value: v == null || v.spo2 == 0 ? '--' : '${v.spo2}',
                unit: '%'),
          ),
          TileRow(
            left: VitalTile(
                icon: Icons.thermostat,
                iconColor: warn.warning,
                label: 'Temp',
                value: v?.tempC == null ? '--' : v!.tempC!.toStringAsFixed(1),
                unit: '°C'),
            right: VitalTile(
                icon: Icons.directions_walk,
                iconColor: s.tertiary,
                label: 'Steps',
                value: v?.steps == null ? '--' : '${v!.steps}'),
          ),

          // ---- Location
          const SectionTitle('Location'),
          if (v?.gpsFix == true)
            LocationCard(
              lat: v!.lat!,
              lon: v.lon!,
              updatedAt: v.receivedAt,
              onEmergency: () => _push(const EmergencyViewScreen()),
            )
          else
            const Card(
              child: ListTile(
                leading: Icon(Icons.location_off),
                title: Text('No GPS fix'),
                subtitle: Text('The map appears when the watch finds a signal.'),
              ),
            ),

          // ---- Settings
          const SectionTitle('Settings'),
          Card(
            child: Column(children: [
              ListTile(
                minTileHeight: 64,
                leading: Icon(Icons.account_circle, color: s.primary),
                title: const Text('My profile and connected family'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(const ElderProfileScreen()),
              ),
              ListTile(
                minTileHeight: 64,
                leading: Icon(Icons.qr_code_2, color: s.primary),
                title: const Text('Show pairing QR code'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _push(const PairingScreen()),
              ),
              ListTile(
                minTileHeight: 64,
                leading: Icon(Icons.swap_horiz, color: s.primary),
                title: const Text('Switch to Family mode'),
                trailing: const Icon(Icons.chevron_right),
                onTap: _switchRole,
              ),
            ]),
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
            const Card(child: ListTile(leading: Icon(Icons.check_circle_outline), title: Text('No alerts yet'))),
          for (final a in w.alerts) AlertTile(type: a.type, title: a.title, at: a.at),
          const SizedBox(height: CareWatchTokens.space2xl),
        ],
      ),
    );
  }
}

/// "Phone 80% · Watch 84%" under the greeting.
class FutureBuilderBattery extends StatelessWidget {
  const FutureBuilderBattery({super.key, required this.watch});
  final int? watch;

  @override
  Widget build(BuildContext context) => FutureBuilder<int?>(
        future: PhoneBattery.read(),
        builder: (context, snap) => Text(
          'Phone ${snap.data == null ? '--' : '${snap.data}%'} · Watch ${watch == null ? '--' : '$watch%'}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}
