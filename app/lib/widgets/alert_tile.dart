import 'package:flutter/material.dart';

import '../models/vitals.dart';
import '../theme/carewatch_theme.dart';

Tone alertTone(AlertType t) => switch (t) {
      AlertType.fall || AlertType.hrHigh || AlertType.hrLow => Tone.critical,
      AlertType.fever || AlertType.removed || AlertType.missedDose => Tone.warn,
      AlertType.linkLost => Tone.info,
    };

String severityLabel(Tone t) => switch (t) {
      Tone.critical => 'Critical',
      Tone.warn => 'Warning',
      Tone.info => 'Notice',
      _ => '',
    };

/// "Today · 2:14 PM", "Yesterday · 3:30 PM", "Dec 13 · 6:10 AM".
String formatWhen(DateTime t) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(t.year, t.month, t.day);
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final clock = '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  final diff = today.difference(day).inDays;
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final label = diff == 0
      ? 'Today'
      : diff == 1
          ? 'Yesterday'
          : '${months[t.month - 1]} ${t.day}';
  return '$label · $clock';
}

IconData alertIcon(AlertType t) => switch (t) {
      AlertType.fall => Icons.personal_injury,
      AlertType.hrHigh || AlertType.hrLow => Icons.monitor_heart,
      AlertType.fever => Icons.thermostat,
      AlertType.removed => Icons.watch_off,
      AlertType.linkLost => Icons.bluetooth_disabled,
      AlertType.missedDose => Icons.medication,
    };

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return '${d.inSeconds < 0 ? 0 : d.inSeconds} s ago';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  return '${d.inDays} d ago';
}

/// One alert, colour-coded by severity (Stitch alert list).
class AlertTile extends StatelessWidget {
  const AlertTile({super.key, required this.type, required this.title, required this.at, this.detail});
  final AlertType type;
  final String title;
  final DateTime at;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final tone = alertTone(type);
    final c = toneColors(context, tone);
    final t = Theme.of(context).textTheme;
    return Card(
      color: c.bg,
      child: Padding(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(alertIcon(type), color: c.fg, size: 28),
          const SizedBox(width: CareWatchTokens.spaceMd),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(title, style: t.titleLarge?.copyWith(color: c.fg)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: c.fg.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(CareWatchTokens.radiusXl)),
                    child: Text(severityLabel(tone),
                        style: t.labelSmall?.copyWith(color: c.fg)),
                  ),
                ],
              ),
              if (detail != null && detail!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(detail!, style: t.bodyMedium?.copyWith(color: c.fg)),
                ),
              const SizedBox(height: 4),
              Text(formatWhen(at),
                  style: careWatchMono(t.labelSmall?.copyWith(color: c.fg))),
            ]),
          ),
        ]),
      ),
    );
  }
}
