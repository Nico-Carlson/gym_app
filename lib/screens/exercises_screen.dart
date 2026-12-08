import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'exercise_detail_screen.dart';
import '../models/exercise.dart';
import '../muscles.dart';
import '../state/settings_provider.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/exercise_profile_sheet.dart';

/// Add, rename, re-split, tag with muscles, and delete exercises. Grouped by
/// each exercise's main (first primary) muscle; exercises without muscle tags
/// are listed first under "Unassigned".
class ExercisesScreen extends StatelessWidget {
  const ExercisesScreen({super.key});

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message),duration: const Duration(seconds: 2),
        persist: false,));
  }

  /// New exercise: name/split/reps dialog first, then the muscles sheet so a
  /// new exercise is never left untagged by accident.
  Future<void> _add(BuildContext context) async {
    final s = context.read<SettingsProvider>();
    final draft = await showExerciseDialog(
      context,
      initialRepMin: s.defaultRepMin,
      initialRepMax: s.defaultRepMax,
    );
    if (draft == null || !context.mounted) return;
    final created = await context.read<WorkoutProvider>().addExercise(
      draft.name,
      draft.defaultSplit,
      repMin: draft.repMin,
      repMax: draft.repMax,
      bodyweight: draft.bodyweight,
    );
    if (!context.mounted) return;
    if (created == null) {
      _snack(context, '"${draft.name}" already exists');
    } else {
      await showExerciseProfileSheet(context, created);
    }
  }

  Future<void> _edit(BuildContext context, Exercise e) async {
    final draft = await showExerciseDialog(context, existing: e);
    if (draft == null || !context.mounted) return;
    final ok = await context.read<WorkoutProvider>().updateExercise(draft);
    if (!ok && context.mounted) {
      _snack(context, 'Another exercise already has that name');
    }
  }

  Future<void> _delete(BuildContext context, Exercise e) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete "${e.name}"?',
      message: 'This can only be deleted if it has no logged sets and is not '
          'used in a template.',
    );
    if (!confirmed || !context.mounted) return;
    final ok = await context.read<WorkoutProvider>().deleteExercise(e.id!);
    if (!ok && context.mounted) {
      _snack(
        context,
        '"${e.name}" is used in a workout or template, so it can\'t be deleted',
      );
    }
  }

  /// "+ Triceps, Shoulders · Barbell · 8–12 reps" (or "No muscles set").
  String _subtitle(Exercise e) {
    final parts = <String>[];
    if (!e.hasMuscles) {
      parts.add('No muscles set');
    } else {
      if (e.secondaryMuscles.isNotEmpty) {
        parts.add('+ ${e.secondaryMuscles.map((m) => m.label).join(', ')}');
      }
      parts.add(e.equipment.label);
    }
    if (e.bodyweight) parts.add('Bodyweight');
    parts.add('${e.repMin}–${e.repMax} reps');
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();

    // Group by main muscle; null = not tagged yet. The repository returns
    // exercises A to Z, so each group stays alphabetical.
    final groups = <Muscle?, List<Exercise>>{};
    for (final e in p.exercises) {
      (groups[e.mainMuscle] ??= []).add(e);
    }
    final order = <Muscle?>[null, ...Muscle.values];

    return Scaffold(
      appBar: AppBar(title: const Text('Exercises')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: const Text('New exercise'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          for (final m in order)
            if (groups[m] != null) ...[
              SectionHeader(m == null ? 'Unassigned' : m.label),
              for (final e in groups[m]!)
                ListTile(
                  title: Text(e.name),
                  subtitle: Text(_subtitle(e)),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ExerciseDetailScreen(exerciseId: e.id!)),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Edit',
                        onPressed: () => _edit(context, e),
                      ),
                      IconButton(
                        icon: const Icon(Icons.tune),
                        tooltip: 'Muscles & equipment',
                        onPressed: () => showExerciseProfileSheet(context, e),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Delete',
                        onPressed: () => _delete(context, e),
                      ),
                    ],
                  ),
                ),
            ],
        ],
      ),
    );
  }
}
