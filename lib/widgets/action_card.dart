// lib/widgets/action_card.dart
import 'package:flutter/material.dart';

import '../theme.dart';

/// A large tappable card: icon badge, title, subtitle and a trailing widget
/// (a chevron by default).
///
/// Shared by the main menu and the Workouts hub so both look identical.
/// [highlight] tints the card with the accent color (used for the "resume
/// workout" shortcut).
class ActionCard extends StatelessWidget {
  const ActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlight = false,
    this.trailing,
  });

  /// Icon shown in the badge at the start of the card.
  final IconData icon;

  /// Main label.
  final String title;

  /// Secondary line, usually a live summary.
  final String subtitle;

  /// Called when the card is tapped.
  final VoidCallback onTap;

  /// Whether to tint the card with the accent color.
  final bool highlight;

  /// Widget at the end of the card. Defaults to a chevron.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: highlight ? scheme.primary.withValues(alpha: 0.10) : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              IconBadge(icon, size: 52),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: textTheme.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              trailing ??
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
