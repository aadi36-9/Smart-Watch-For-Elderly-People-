import 'package:flutter/material.dart';

import '../theme/carewatch_theme.dart';

/// Two tiles side by side, same height. Sized by content, never a fixed ratio,
/// so large system fonts do not overflow.
class TileRow extends StatelessWidget {
  const TileRow({super.key, required this.left, required this.right});
  final Widget left, right;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: CareWatchTokens.spaceSm),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: left),
              const SizedBox(width: CareWatchTokens.spaceSm),
              Expanded(child: right),
            ],
          ),
        ),
      );
}

/// Big reading with an icon: heart rate, SpO2, temperature, steps.
class VitalTile extends StatelessWidget {
  const VitalTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.unit,
    this.tone = Tone.neutral,
  });
  final IconData icon;
  final String label, value;
  final String? unit; // hidden when there is no reading
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = toneColors(context, tone);
    final noReading = value == '--';
    return Card(
      margin: EdgeInsets.zero,
      color: c.bg,
      child: Padding(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, color: c.fg, size: 22),
              const SizedBox(width: CareWatchTokens.spaceSm),
              Flexible(child: Text(label, style: t.labelLarge?.copyWith(color: c.fg))),
            ]),
            const SizedBox(height: CareWatchTokens.spaceSm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: t.headlineLarge?.copyWith(color: c.fg)),
                if (unit != null && !noReading) ...[
                  const SizedBox(width: 4),
                  Text(unit!, style: t.bodyMedium?.copyWith(color: c.fg)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Small pill: battery levels, worn state.
class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.icon, required this.label, this.tone = Tone.neutral});
  final IconData icon;
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = toneColors(context, tone);
    final s = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: tone == Tone.neutral ? s.surfaceContainerHigh : c.bg,
        borderRadius: BorderRadius.circular(CareWatchTokens.radiusXl),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18, color: tone == Tone.neutral ? s.onSurfaceVariant : c.fg),
        const SizedBox(width: 6),
        Text(label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: tone == Tone.neutral ? s.onSurface : c.fg)),
      ]),
    );
  }
}

/// Full-width message strip: fall alert, Bluetooth off.
class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = Tone.critical,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = toneColors(context, tone);
    final t = Theme.of(context).textTheme;
    return Card(
      color: c.bg,
      child: Padding(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        child: Row(children: [
          Icon(icon, color: c.fg, size: 32),
          const SizedBox(width: CareWatchTokens.spaceMd),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t.titleMedium?.copyWith(color: c.fg)),
              if (subtitle != null)
                Text(subtitle!, style: t.bodyMedium?.copyWith(color: c.fg)),
            ]),
          ),
          if (action != null) action!,
        ]),
      ),
    );
  }
}

/// Section heading.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(
            top: CareWatchTokens.spaceLg, bottom: CareWatchTokens.spaceSm),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}
