// lib/widgets/app_drawer.dart
import 'package:flutter/material.dart';

/// Navigation drawer for the main menu: app branding at the top, then one
/// entry per area of the app.
///
/// The drawer is purely presentational. The screen that owns it decides what
/// each entry opens through the callbacks, so the menu cards and the drawer
/// always lead to the same places.
class AppDrawer extends StatelessWidget {
  const AppDrawer({
    super.key,
    required this.onWorkouts,
    required this.onPastWorkouts,
    required this.onExercises,
    required this.onMetrics,
    required this.onSettings,
    required this.onAbout,
  });

  /// Opens the workout flow (start, resume or log a workout).
  final VoidCallback onWorkouts;

  /// Opens the list of past workouts.
  final VoidCallback onPastWorkouts;

  /// Opens the exercise manager.
  final VoidCallback onExercises;

  /// Opens the metrics / records area.
  final VoidCallback onMetrics;

  /// Opens the Settings page (units, appearance, training target).
  final VoidCallback onSettings;

  /// Opens the About page.
  final VoidCallback onAbout;

  /// Closes the drawer first, so the next screen's back button returns to the
  /// menu rather than to an open drawer, then runs [action].
  void _go(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  /// One tappable drawer entry.
  Widget _item(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback action,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      onTap: () => _go(context, action),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // Branding header: logo, app name and tagline.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/logo.png',
                    width: 56,
                    height: 56,
                    semanticLabel: 'Overload logo',
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Overload', style: textTheme.titleLarge),
                        Text(
                          'Progressive overload tracker',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            _item(context, Icons.fitness_center, 'Workouts', onWorkouts),
            _item(context, Icons.history, 'Past workouts', onPastWorkouts),
            _item(context, Icons.list_alt, 'Exercises', onExercises),
            _item(context, Icons.insights, 'Metrics', onMetrics),
            const Divider(),
            _item(context, Icons.settings_outlined, 'Settings', onSettings),
            _item(context, Icons.info_outline, 'About', onAbout),
          ],
        ),
      ),
    );
  }
}
