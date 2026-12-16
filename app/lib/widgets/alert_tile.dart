import 'package:flutter/material.dart';

import '../models/vitals.dart';
import '../theme/carewatch_theme.dart';

Tone alertTone(AlertType t) => switch (t) {
      AlertType.fall || AlertType.hrHigh || AlertType.hrLow => Tone.critical,
      AlertType.fever || AlertType.removed || AlertType.linkLost => Tone.warn,
    };

IconData alertIcon(AlertType t) => switch (t) {
      AlertType.fall => Icons.personal_injury,
      AlertType.hrHigh || AlertType.hrLow => Icons.monitor_heart,
      AlertType.fever => Icons.thermostat,
      AlertType.removed => Icons.watch_off,
      AlertType.linkLost => Icons.bluetooth_disabled,
    };

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return '${d.inSeconds < 0 ? 0 : d.inSeconds} s ago';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  return '${d.inDays} d ago';
}

/// One alert, colour-coded by severity: red = urgent, amber = check.
class AlertTile extends StatelessWidget {
  const AlertTile({super.key, required this.type, required this.title, required this.at, this.detail});
  final AlertType type;
  final String title;
  final DateTime at;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final c = toneColors(context, alertTone(type));
    final t = Theme.of(context).textTheme;
    return Card(
      color: c.bg,
      child: Padding(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(alertIcon(type), color: c.fg),
          const SizedBox(width: CareWatchTokens.spaceMd),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.titleMedium?.copyWith(color: c.fg)),
              Text(timeAgo(at), style: t.labelMedium?.copyWith(color: c.fg)),
              if (detail != null && detail!.isNotEmpty)
                Text(detail!, style: t.bodyMedium?.copyWith(color: c.fg)),
            ]),
          ),
        ]),
      ),
    );
  }
}
