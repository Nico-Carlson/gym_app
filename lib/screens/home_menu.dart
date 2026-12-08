// lib/screens/home_menu.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../state/workout_provider.dart';
import '../theme.dart';
import '../widgets/action_card.dart';
import '../widgets/app_drawer.dart';
import '../widgets/body_estimate_dialog.dart';
import 'about_screen.dart';
import 'body_screen.dart';
import 'exercises_screen.dart';
import 'metrics_screen.dart';
import 'session_screen.dart';
import 'workouts_hub.dart';
import 'settings_screen.dart';

/// Main menu and entry point of the app.
///
/// A banner and a "resume workout" shortcut sit above one card per area. The
/// same destinations are reachable from the navigation drawer:
/// - Workouts -> [WorkoutsHub] (Start / Templates / History tabs)
/// - Exercises -> [ExercisesScreen]
/// - Metrics -> [MetricsScreen] (Overview / Trends / Data dashboard)
///
/// The Body card opens [BodyScreen] (the body weight log). It is stateful so
/// the one-time body weight estimate question is only opened once.
class HomeMenu extends StatefulWidget {
  const HomeMenu({super.key});

  @override
  State<HomeMenu> createState() => _HomeMenuState();
}

class _HomeMenuState extends State<HomeMenu> {
  /// Set as soon as the estimate dialog is scheduled, so rebuilds don't
  /// stack a second one.
  bool _askingEstimate = false;

  /// Asks for a body weight estimate and saves the answer (or the skip).
  Future<void> _askEstimate() async {
    // Don't open on top of another screen; try again on a later build.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
      _askingEstimate = false;
      return;
    }
    final p = context.read<WorkoutProvider>();
    final value = await showBodyEstimateDialog(context, unitLabel: p.unitLabel);
    await p.answerBodyEstimate(value);
  }

  /// Pushes [page] on top of the menu.
  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  /// Asks before deleting the unfinished workout and its logged sets.
  Future<void> _discard(BuildContext context, WorkoutProvider p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text('Its logged sets will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (ok == true) await p.discardUnfinished();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();

    // The database is still opening.
    if (p.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Opening the database failed: show why instead of a blank screen.
    if (p.initError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not open the database:\n${p.initError}',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    // Nothing logged and never asked: ask once, after this frame is drawn.
    if (p.needsBodyEstimate && !_askingEstimate) {
      _askingEstimate = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _askEstimate());
    }

    // The in-progress workout (if any) and the most recent one, for the
    // resume card and the Workouts subtitle.
    final active = p.workouts
        .where((w) => w.id == p.activeWorkoutId)
        .firstOrNull;
    final last = p.workouts.firstOrNull;
    final unfinished = p.workouts
        .where((w) => w.id == p.unfinishedWorkoutId)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Overload')),
      drawer: AppDrawer(
        onWorkouts: () => _open(context, const WorkoutsHub()),
        onPastWorkouts: () => _open(context, const WorkoutsHub(initialTab: 2)),
        onExercises: () => _open(context, const ExercisesScreen()),
        onMetrics: () => _open(context, const MetricsScreen()),
        onAbout: () => _open(context, const AboutScreen()),
        onSettings: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _HeaderBanner(),
          const SizedBox(height: 16),
          if (unfinished != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Unfinished ${unfinished.splitName} workout',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${p.summaries[unfinished.id]?.setCount ?? 0} sets logged · started ${DateFormat.MMMEd().add_jm().format(unfinished.date)}',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _discard(context, p),
                            child: const Text('Discard'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              final id = unfinished.id!;
                              p.resumeUnfinished();
                              _open(
                                context,
                                SessionScreen(workoutId: id, isActive: true),
                              );
                            },
                            child: const Text('Resume'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (active != null) ...[
            ActionCard(
              icon: Icons.play_arrow_rounded,
              title: 'Resume ${active.splitName} workout',
              subtitle:
              '${p.summaries[active.id]?.setCount ?? 0} sets logged · started ${DateFormat.jm().format(active.date)}',
              highlight: true,
              onTap: () => _open(
                context,
                SessionScreen(workoutId: active.id!, isActive: true),
              ),
            ),
            const SizedBox(height: 12),
          ],
          ActionCard(
            icon: Icons.fitness_center,
            title: 'Workouts',
            subtitle: last == null
                ? 'Start your first workout'
                : 'Last: ${last.splitName} · ${DateFormat.MMMEd().format(last.date)}',
            onTap: () => _open(context, const WorkoutsHub()),
          ),
          const SizedBox(height: 12),
          ActionCard(
            icon: Icons.list_alt,
            title: 'Exercises',
            subtitle: '${p.exercises.length} exercises',
            onTap: () => _open(context, const ExercisesScreen()),
          ),
          const SizedBox(height: 12),
          ActionCard(
            icon: Icons.insights,
            title: 'Metrics',
            subtitle: 'Progress, trends and records',
            onTap: () => _open(context, const MetricsScreen()),
          ),
          const SizedBox(height: 12),
          ActionCard(
            icon: Icons.monitor_weight_outlined,
            title: 'Weight',
            subtitle: p.bodyKg == 0
                ? 'Log your body weight'
                : '${p.bodyWeights.isEmpty ? 'Estimate: ' : ''}'
                '${p.fmtWeight(p.bodyKg)} ${p.unitLabel}',
            onTap: () => _open(context, const BodyScreen()),
          ),
        ],
      ),
    );
  }
}

/// Banner at the top of the menu: artwork with the app's tagline over it.
///
/// The artwork keeps its left side plain so the white text stays readable;
/// it is aligned to the right so the barbell plates survive cropping on
/// narrow screens.
class _HeaderBanner extends StatelessWidget {
  const _HeaderBanner();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(kRadius),
      child: SizedBox(
        height: 150,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/home_header.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              semanticLabel: 'Barbell plates and rising bars',
            ),
            // Darkens the left side so the white tagline stays readable.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0x66000000), Color(0x00000000)],
                  stops: [0.0, 0.7],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Progressive overload',
                    style: textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Add a little more, every session.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}