import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/profile.dart';
import '../models/vitals.dart';
import '../services/app_settings.dart';
import '../services/family_service.dart';
import '../services/links.dart';
import '../services/profile_service.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/alert_tile.dart';
import '../widgets/location_map.dart';
import '../widgets/theme_picker.dart';
import '../widgets/vital_tile.dart';
import 'family_profile_screen.dart';

/// Family mode home. Layout: docs/DECISIONS.md D34.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Re-draw every 5 s so "updated X s ago" stays correct.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FamilyService>();
    final v = f.live;
    final age = v == null ? null : DateTime.now().difference(v.receivedAt);
    final stale = age == null || age.inSeconds > 60;
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final recentFall = (v?.fallActive == true && !stale) ||
        f.alerts.any((a) =>
            a.type == AlertType.fall && DateTime.now().difference(a.at).inMinutes < 10);

    return Scaffold(
      appBar: AppBar(
        title: const Text('CareWatch · Family'),
        actions: [
          const ThemeButton(),
          IconButton(
            tooltip: 'Leave',
            icon: const Icon(Icons.logout),
            onPressed: context.read<AppSettings>().reset,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        children: [
          if (recentFall)
            const StatusBanner(
              icon: Icons.personal_injury,
              title: 'Possible fall detected',
              subtitle: 'See the alert list below and call to check in.',
            ),

          // ---- Header: elder, live state
          StreamBuilder<ElderProfile?>(
            stream: ProfileService(context.read<AppSettings>().familyCode).watchProfile(),
            builder: (context, snap) {
              final p = snap.data;
              final name = p == null || p.name.isEmpty ? 'Elder (profile not set)' : p.name;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(CareWatchTokens.radiusMd),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => const FamilyProfileScreen())),
                        child: Row(children: [
                          CircleAvatar(
                              radius: 28,
                              child: Text(p?.initials ?? '?', style: t.headlineSmall)),
                          const SizedBox(width: CareWatchTokens.spaceMd),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(name, style: t.headlineSmall),
                              Text(
                                  p?.age == null
                                      ? 'Profile and medical information'
                                      : 'Age ${p!.age} · Profile and medical information',
                                  style: t.bodyMedium),
                            ]),
                          ),
                          const Icon(Icons.chevron_right),
                        ]),
                      ),
                      const SizedBox(height: CareWatchTokens.spaceMd),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        InfoChip(
                          icon: stale ? Icons.cloud_off : Icons.sensors,
                          tone: stale ? Tone.critical : Tone.ok,
                          label: v == null
                              ? 'Waiting for data'
                              : stale
                                  ? 'No data for ${_ago(age!)}'
                                  : 'Live · ${_ago(age!)} ago',
                        ),
                        if (v != null)
                          InfoChip(
                            icon: Icons.watch,
                            label: v.worn ? 'Watch worn' : 'Watch not worn',
                            tone: v.worn ? Tone.neutral : Tone.warn,
                          ),
                        if (v != null)
                          InfoChip(
                              icon: Icons.battery_std,
                              label: v.battery == null ? 'Watch --' : 'Watch ${v.battery}%'),
                        if (v != null)
                          InfoChip(
                              icon: Icons.smartphone,
                              label: v.phoneBattery == null
                                  ? 'Phone --'
                                  : 'Phone ${v.phoneBattery}%'),
                      ]),
                      if (f.error != null) ...[
                        const SizedBox(height: CareWatchTokens.spaceSm),
                        Text(f.error!, style: t.bodyMedium?.copyWith(color: scheme.error)),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),

          // ---- Vitals
          if (v != null) ...[
            const SectionTitle('Vitals'),
            TileRow(
              left: VitalTile(
                  icon: Icons.favorite,
                  label: 'Heart rate',
                  value: v.heartRate == 0 ? '--' : '${v.heartRate}',
                  unit: 'bpm'),
              right: VitalTile(
                  icon: Icons.air,
                  label: 'SpO2',
                  value: v.spo2 == 0 ? '--' : '${v.spo2}',
                  unit: '%'),
            ),
            TileRow(
              left: VitalTile(
                  icon: Icons.thermostat,
                  label: 'Temperature',
                  value: v.tempC == null ? '--' : v.tempC!.toStringAsFixed(1),
                  unit: '°C'),
              right: VitalTile(
                  icon: Icons.directions_walk,
                  label: 'Steps',
                  value: v.steps == null ? '--' : '${v.steps}'),
            ),
          ],

          // ---- Heart rate trend
          const SectionTitle('Heart rate, last 30 min'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
              child: SizedBox(
                height: 100,
                child: f.history.where((p) => p.hr > 0).length < 2
                    ? Center(child: Text('Not enough data yet', style: t.bodyMedium))
                    : CustomPaint(
                        painter: _Spark(
                            f.history.map((p) => p.hr.toDouble()).toList(), scheme.primary),
                        size: Size.infinite,
                      ),
              ),
            ),
          ),

          // ---- Location
          if (v != null) ...[
            const SectionTitle('Location'),
            if (v.gpsFix) ...[
              Card(
                child: ListTile(
                  leading: const Icon(Icons.location_on),
                  title: Text('${v.lat!.toStringAsFixed(4)}, ${v.lon!.toStringAsFixed(4)}',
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
                ),
              ),
          ],

          // ---- Alerts
          const SectionTitle('Alerts, last hour'),
          if (f.alerts.isEmpty)
            const Card(
              child: ListTile(
                leading: Icon(Icons.check_circle_outline),
                title: Text('No alerts in the last hour'),
              ),
            ),
          for (final a in f.alerts)
            AlertTile(type: a.type, title: a.title, at: a.at, detail: a.body),
          const SizedBox(height: CareWatchTokens.space2xl),
        ],
      ),
    );
  }

  String _ago(Duration d) =>
      d.inMinutes >= 1 ? '${d.inMinutes} min' : '${d.inSeconds} s';
}

class _Spark extends CustomPainter {
  _Spark(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = values.where((v) => v > 0).toList();
    if (pts.length < 2) return;
    final lo = pts.reduce((a, b) => a < b ? a : b) - 5;
    final hi = pts.reduce((a, b) => a > b ? a : b) + 5;
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = size.width * i / (pts.length - 1);
      final y = size.height * (1 - (pts[i] - lo) / (hi - lo));
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(_Spark old) => old.values != values;
}
