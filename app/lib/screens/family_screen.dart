import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/profile.dart';
import '../models/vitals.dart';
import '../services/app_settings.dart';
import '../services/family_service.dart';
import '../services/profile_service.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/alert_tile.dart';
import '../widgets/location_map.dart';
import '../widgets/theme_picker.dart';
import '../widgets/vital_tile.dart';
import 'alert_history_screen.dart';
import 'family_profile_screen.dart';
import 'medications_screen.dart';

/// Family mode: Stitch "Family Home" with a bottom bar
/// (Overview / Alerts / Medicines / Profile). D35.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  Timer? _tick;
  int _tab = 0;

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

  static const _titles = ['CareWatch · Family', 'Alerts', 'Medicines', 'Profile'];

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FamilyService>();
    final criticalCount = f.alerts.where((a) => alertTone(a.type) == Tone.critical).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_tab]),
        actions: [
          const ThemeButton(),
          IconButton(
            tooltip: 'Leave',
            icon: const Icon(Icons.logout),
            onPressed: context.read<AppSettings>().reset,
          ),
        ],
      ),
      body: IndexedStack(index: _tab, children: [
        _Overview(onSeeAlerts: () => setState(() => _tab = 1)),
        const AlertHistoryBody(),
        const MedicationsBody(),
        const FamilyProfileBody(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.monitoring), label: 'Overview'),
          NavigationDestination(
            icon: Badge(
                isLabelVisible: criticalCount > 0,
                label: Text('$criticalCount'),
                child: const Icon(Icons.notifications)),
            label: 'Alerts',
          ),
          const NavigationDestination(icon: Icon(Icons.medication), label: 'Medicines'),
          const NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.onSeeAlerts});
  final VoidCallback onSeeAlerts;

  String _ago(Duration d) =>
      d.inMinutes >= 1 ? '${d.inMinutes} min' : '${d.inSeconds} s';

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FamilyService>();
    final v = f.live;
    final age = v == null ? null : DateTime.now().difference(v.receivedAt);
    final stale = age == null || age.inSeconds > 60;
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    final warn = Theme.of(context).extension<WarningColors>()!;
    final recentFall = (v?.fallActive == true && !stale) ||
        f.alerts.any((a) =>
            a.type == AlertType.fall && DateTime.now().difference(a.at).inMinutes < 10);
    final hr = f.history.where((p) => p.hr > 0).map((p) => p.hr).toList();

    return ListView(
      padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
      children: [
        if (recentFall)
          const StatusBanner(
            icon: Icons.warning_amber,
            title: 'Possible fall detected',
            subtitle: 'See Alerts, and call to check in.',
          ),

        // ---- Header: elder, worn badge, last update, batteries
        StreamBuilder<ElderProfile?>(
          stream: ProfileService(context.read<AppSettings>().familyCode).watchProfile(),
          builder: (context, snap) {
            final p = snap.data;
            final name = p == null || p.name.isEmpty ? 'Elder (profile not set)' : p.name;
            return Padding(
              padding: const EdgeInsets.only(bottom: CareWatchTokens.spaceMd),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(name, style: t.headlineMedium),
                    if (v != null)
                      InfoChip(
                        icon: v.worn ? Icons.watch : Icons.watch_off,
                        label: v.worn ? 'Watch worn' : 'Not worn',
                        tone: v.worn ? Tone.ok : Tone.warn,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  v == null
                      ? 'Waiting for data…'
                      : stale
                          ? 'No data for ${_ago(age!)}'
                          : 'Last updated ${_ago(age!)} ago · Watch ${v.battery == null ? '--' : '${v.battery}%'} · Phone ${v.phoneBattery == null ? '--' : '${v.phoneBattery}%'}',
                  style: t.bodyMedium?.copyWith(
                      color: stale && v != null ? s.error : s.onSurfaceVariant),
                ),
                if (f.error != null)
                  Text(f.error!, style: t.bodyMedium?.copyWith(color: s.error)),
              ]),
            );
          },
        ),

        // ---- Vitals
        if (v != null) ...[
          TileRow(
            left: VitalTile(
                icon: Icons.favorite,
                iconColor: s.error,
                label: 'Heart rate',
                value: v.heartRate == 0 ? '--' : '${v.heartRate}',
                unit: 'bpm'),
            right: VitalTile(
                icon: Icons.air,
                iconColor: s.primary,
                label: 'SpO2',
                value: v.spo2 == 0 ? '--' : '${v.spo2}',
                unit: '%'),
          ),
          TileRow(
            left: VitalTile(
                icon: Icons.thermostat,
                iconColor: warn.warning,
                label: 'Temp',
                value: v.tempC == null ? '--' : v.tempC!.toStringAsFixed(1),
                unit: '°C'),
            right: VitalTile(
                icon: Icons.directions_walk,
                iconColor: s.tertiary,
                label: 'Steps',
                value: v.steps == null ? '--' : '${v.steps}'),
          ),
        ],

        // ---- Heart rate chart
        Card(
          child: Padding(
            padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Heart rate · last 30 min', style: t.titleLarge),
                    Text(
                        hr.length < 2
                            ? 'Not enough data yet'
                            : 'Range ${hr.reduce((a, b) => a < b ? a : b)}–${hr.reduce((a, b) => a > b ? a : b)} bpm',
                        style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant)),
                  ]),
                ),
                if (hr.isNotEmpty)
                  Text('${hr.last} bpm', style: t.headlineSmall?.copyWith(color: s.primary)),
              ]),
              const SizedBox(height: CareWatchTokens.spaceMd),
              SizedBox(
                height: 96,
                child: hr.length < 2
                    ? const SizedBox.shrink()
                    : CustomPaint(
                        painter: _Spark(hr.map((e) => e.toDouble()).toList(), s.primary,
                            s.onSurface.withValues(alpha: 0.12)),
                        size: Size.infinite,
                      ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final l in ['-30m', '-20m', '-10m', 'Now'])
                    Text(l, style: careWatchMono(t.labelSmall?.copyWith(color: s.onSurfaceVariant))),
                ],
              ),
            ]),
          ),
        ),

        // ---- Recent alerts
        Row(children: [
          Expanded(child: SectionTitle('Recent alerts')),
          TextButton(onPressed: onSeeAlerts, child: const Text('View all')),
        ]),
        if (f.alerts.isEmpty)
          const Card(child: ListTile(leading: Icon(Icons.check_circle_outline), title: Text('No alerts in the last hour'))),
        for (final a in f.alerts.take(2))
          AlertTile(type: a.type, title: a.title, at: a.at, detail: a.body),

        // ---- Location
        const SectionTitle('Location'),
        if (v != null && v.gpsFix)
          LocationCard(lat: v.lat!, lon: v.lon!, updatedAt: v.receivedAt)
        else
          const Card(child: ListTile(leading: Icon(Icons.location_off), title: Text('No GPS fix'))),
        const SizedBox(height: CareWatchTokens.space2xl),
      ],
    );
  }
}

class _Spark extends CustomPainter {
  _Spark(this.values, this.color, this.grid);
  final List<double> values;
  final Color color, grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final lo = values.reduce((a, b) => a < b ? a : b) - 5;
    final hi = values.reduce((a, b) => a > b ? a : b) + 5;
    // dashed-looking grid
    final gp = Paint()..color = grid..strokeWidth = 1;
    for (final fy in [0.15, 0.5, 0.85]) {
      final y = size.height * fy;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(x + 4, y), gp);
      }
    }
    final pts = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(size.width * i / (values.length - 1),
            size.height * (1 - (values[i] - lo) / (hi - lo))),
    ];
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = color.withValues(alpha: 0.15));
    canvas.drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 3);
    canvas.drawCircle(pts.last, 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Spark old) => old.values != values || old.color != color;
}
