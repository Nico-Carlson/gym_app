// lib/widgets/kpi_card.dart
import 'package:flutter/material.dart';

/// A change versus the previous period, shown next to a KPI value.
///
/// [direction] is 1 (up), -1 (down) or 0 (flat) and picks the arrow and color.
class KpiDelta {
  const KpiDelta(this.text, this.direction);

  final String text;
  final int direction;

  /// Percent change from [prev] to [cur].
  ///
  /// Returns null when there is nothing to compare: no previous period
  /// ("All"), or both values are zero. A rise from zero shows as "new".
  static KpiDelta? percent(num cur, num? prev) {
    if (prev == null) return null;
    if (prev == 0) return cur == 0 ? null : const KpiDelta('new', 1);
    final pct = (cur - prev) / prev * 100;
    if (pct.abs() < 0.5) return const KpiDelta('0%', 0);
    final sign = pct > 0 ? '+' : '';
    return KpiDelta('$sign${pct.round()}%', pct > 0 ? 1 : -1);
  }
}

/// A KPI tile: small uppercase label, large value, and an optional delta
/// and caption underneath. Used by the Metrics dashboard.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.delta,
  });

  /// What is being measured ("Sessions").
  final String label;

  /// The headline number, already formatted.
  final String value;

  /// Small grey text after the delta ("target 4", "kg").
  final String? caption;

  /// Change versus the previous period, if known.
  final KpiDelta? delta;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final d = delta;

    // Arrow and color follow the direction of the change.
    final Color? deltaColor = d == null
        ? null
        : d.direction > 0
        ? scheme.primary
        : d.direction < 0
        ? scheme.error
        : scheme.onSurfaceVariant;
    final IconData? deltaIcon = d == null
        ? null
        : d.direction > 0
        ? Icons.arrow_upward
        : d.direction < 0
        ? Icons.arrow_downward
        : Icons.remove;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(value, style: textTheme.headlineSmall),
            if (d != null || caption != null) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (d != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(deltaIcon, size: 14, color: deltaColor),
                        const SizedBox(width: 2),
                        Text(
                          d.text,
                          style: textTheme.bodySmall?.copyWith(
                            color: deltaColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  if (caption != null)
                    Text(
                      caption!,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
