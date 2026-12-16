import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';
import '../services/links.dart';
import '../widgets/location_map.dart';
import '../services/family_service.dart';
import '../models/profile.dart';
import '../services/profile_service.dart';
import '../theme/carewatch_theme.dart';
import 'family_profile_screen.dart';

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
          StreamBuilder<ElderProfile?>(
            stream: ProfileService(context.read<AppSettings>().familyCode).watchProfile(),
            builder: (context, snap) {
              final p = snap.data;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(child: Text(p?.initials ?? '?')),
                  title: Text(p == null || p.name.isEmpty ? 'Elder (profile not set)' : p.name),
                  subtitle: Text(p?.age == null ? 'Profile and family' : 'Age ${p!.age} · Profile and family'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const FamilyProfileScreen())),
                ),
              );
            },
          ),
          Card(
            child: ListTile(
              leading: Icon(Icons.favorite, color: stale ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary),
              title: Text(v == null
                  ? 'Waiting for data…'
                  : stale
                      ? 'No recent data (${_ago(age!)} ago)'
                      : 'Live (updated ${_ago(age!)} ago)'),
              subtitle: f.error == null ? null : Text(f.error!),
            ),
          ),
          if (v != null) ...[
            // Content-sized rows instead of a fixed aspect ratio: no overflow
            // with long GPS text or a large system font.
            _TileRow(
              left: _Tile('Heart rate',
                  v.heartRate == 0 ? '--' : '${v.heartRate} bpm'),
              right: _Tile('Temperature',
                  v.tempC == null ? '--' : '${v.tempC!.toStringAsFixed(1)} °C'),
            ),
            const SizedBox(height: 12),
            _TileRow(
              left: _Tile('SpO2', v.spo2 == 0 ? '--' : '${v.spo2} %'),
              right: _Tile('Steps', v.steps == null ? '--' : '${v.steps}'),
            ),
            const SizedBox(height: 12),
            _TileRow(
              left: _Tile('Watch battery',
                  v.battery == null ? '--' : '${v.battery} %'),
              right: _Tile('Elder phone battery',
                  v.phoneBattery == null ? '--' : '${v.phoneBattery} %'),
            ),
            const SizedBox(height: 12),
            _TileRow(
              left: _Tile('Watch worn', v.worn ? 'Yes' : 'No'),
              right: v.gpsFix
                  ? _Tile(
                      'Location',
                      '${v.lat!.toStringAsFixed(4)}, ${v.lon!.toStringAsFixed(4)}',
                      onTap: () => openInMaps(v.lat!, v.lon!),
                      hint: 'Tap to open in Maps',
                    mono: true)
                  : _Tile('Location', 'No GPS fix'),
            ),
            if (v.gpsFix) ...[
              const SizedBox(height: 12),
              LocationMap(lat: v.lat!, lon: v.lon!),
            ],
          ],
          const SizedBox(height: 16),
          Text('Heart rate, last 30 min',
              style: Theme.of(context).textTheme.titleMedium),
          SizedBox(
            height: 80,
            child: CustomPaint(
              painter: _Spark(f.history.map((p) => p.hr.toDouble()).toList(),
                  Theme.of(context).colorScheme.primary),
              size: Size.infinite,
            ),
          ),
          const SizedBox(height: 16),
          Text('Alerts, last hour', style: Theme.of(context).textTheme.titleMedium),
          if (f.alerts.isEmpty) const Text('None'),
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

  String _ago(Duration d) =>
      d.inMinutes >= 1 ? '${d.inMinutes} min' : '${d.inSeconds} s';
}

class _TileRow extends StatelessWidget {
  const _TileRow({required this.left, required this.right});
  final Widget left, right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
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
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_Spark old) => old.values != values;
}
