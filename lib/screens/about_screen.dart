// lib/screens/about_screen.dart
import 'package:flutter/material.dart';

import '../theme.dart';

/// Name shown in the credits. Change this to personalise the page.
const String _kAuthor = 'Nico Carlson';

/// Version shown under the app name. Keep in sync with `pubspec.yaml`.
const String _kVersion = '1.0.0';

/// About page: explains what the app is for, how it works and what it is
/// built with.
///
/// The feature list below describes what the app does today (logging,
/// templates, overload suggestions, the metrics dashboard and settings).
/// Update it whenever a feature lands or changes.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // Hero artwork, clipped to the app's corner radius.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(kRadius),
              child: AspectRatio(
                aspectRatio: 1000 / 560,
                child: Image.asset(
                  'assets/images/about_hero.jpg',
                  fit: BoxFit.cover,
                  semanticLabel: 'A progress chart trending upward',
                ),
              ),
            ),
          ),

          // Name, version and purpose statement.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/images/logo.png',
                      width: 48,
                      height: 48,
                      semanticLabel: 'Overload logo',
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Overload', style: textTheme.headlineSmall),
                        Text(
                          'Version $_kVersion',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Overload is a gym tracker built around one idea: '
                  'progressive overload. Add a little more weight, a rep or '
                  'a set over time and your body keeps adapting. Log every '
                  'set, see what you did last time, and let your own data '
                  'show whether you are progressing, stalling or slipping.',
                  style: textTheme.bodyLarge?.copyWith(height: 1.45),
                ),
              ],
            ),
          ),

          const SectionHeader('Train'),
          const _AboutPoint(
            icon: Icons.edit_note,
            title: 'Log every set',
            body:
                'Enter weight and reps with large +/- steppers made for '
                'one-handed use between sets. Optionally log reps in reserve '
                '(RIR) to record how hard each set was.',
          ),
          const _AboutPoint(
            icon: Icons.trending_up,
            title: 'Know what to beat',
            body:
                'Picking an exercise shows your last session and suggests '
                'your next target with double progression: add reps up to '
                'the top of the exercise\'s rep range, then add weight and '
                'start again at the bottom.',
          ),
          const _AboutPoint(
            icon: Icons.checklist,
            title: 'Templates',
            body:
            'Save a workout as a template, or build one from scratch with the '
                'same flow as logging: pick an exercise, adjust the prefilled '
                'weight and reps, tap add. Start it later as a plan, then tick sets '
                'off as you do them or edit the weight and reps you actually lifted. '
                'Unticked sets are dropped when you finish, so plans never count as '
                'performed work.',
          ),
          const _AboutPoint(
            icon: Icons.emoji_events_outlined,
            title: 'Track your records',
            body:
                'Heaviest weight and estimated one-rep max for every '
                'exercise (Epley: weight × (1 + reps ÷ 30)), plus volume per '
                'session.',
          ),

          const SectionHeader('Analyse'),
          const _AboutPoint(
            icon: Icons.dashboard_outlined,
            title: 'A dashboard for your training',
            body:
                'The Metrics screen treats you like a customer in a CRM: '
                'training frequency (sessions per week against your target), '
                'consistency (weeks with a session and your streaks), activity '
                'status (days since your last session) and all-time volume. '
                'Choose 7 days, 30 days, 90 days, a year or all time and '
                'every card compares against the previous period.',
          ),
          const _AboutPoint(
            icon: Icons.show_chart,
            title: 'Performance and trends',
            body:
                'See PRs, the best estimated 1RM per lift and whether each '
                'lift is progressing, stalled or regressing. Charts show '
                'weekly volume, estimated 1RM over time and a calendar '
                'heatmap of the weeks you trained.',
          ),
          const _AboutPoint(
            icon: Icons.table_chart_outlined,
            title: 'Explore your data',
            body:
                'Search and filter every logged set by exercise, split '
                'and date, sort it, browse your sessions as a timeline and '
                'copy the results as CSV.',
          ),

          const SectionHeader('Your way'),
          const _AboutPoint(
            icon: Icons.tune,
            title: 'Settings',
            body:
                'Pick pounds or kilograms (your whole history converts '
                'automatically), light or dark mode, a weekly session '
                'target and the default rep range for new exercises.',
          ),
          const _AboutPoint(
            icon: Icons.lock_outline,
            title: 'Your data stays on your device',
            body:
                'Everything is stored in a local SQLite database. Nothing '
                'is sent anywhere, and you can copy a backup or restore one '
                'from Settings.',
          ),

          const SectionHeader('Built with'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text('Flutter')),
                Chip(label: Text('Material 3')),
                Chip(label: Text('SQLite (sqflite)')),
                Chip(label: Text('Provider')),
                Chip(label: Text('fl_chart')),
              ],
            ),
          ),

          const SectionHeader('Credits'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Created by $_kAuthor as a final project for Mobile Apps.',
              style: textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// One feature row on the About page: tinted icon badge, bold title and a
/// short description.
class _AboutPoint extends StatelessWidget {
  const _AboutPoint({
    required this.icon,
    required this.title,
    required this.body,
  });

  /// Icon shown in the badge at the start of the row.
  final IconData icon;

  /// Short headline for the feature.
  final String title;

  /// One or two sentences describing the feature.
  final String body;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: IconBadge(icon, size: 40),
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      subtitle: Text(body),
    );
  }
}
