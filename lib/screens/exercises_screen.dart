import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/exercise.dart';
import '../state/settings_provider.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/dialogs.dart';

/// Add, rename, re-split, and delete exercises.
class ExercisesScreen extends StatelessWidget {
  const ExercisesScreen({super.key});

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message),duration: const Duration(seconds: 2),
        persist: false,));
  }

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
    if (created == null && context.mounted) {
      _snack(context, '"${draft.name}" already exists');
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
      message: 'This can only be deleted if it has no logged sets.',
    );
    if (!confirmed || !context.mounted) return;
    final ok = await context.read<WorkoutProvider>().deleteExercise(e.id!);
    if (!ok && context.mounted) {
      _snack(context, '"${e.name}" has logged sets, so it can\'t be deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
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
          for (final split in kSplits) ...[
            SectionHeader(split),
            for (final e in p.exercises.where((e) => e.defaultSplit == split))
              ListTile(
                title: Text(e.name),
                subtitle: Text(
                  '${e.bodyweight ? 'Bodyweight · ' : ''}${e.repMin}–${e.repMax} reps',
                ),
                onTap: () => _edit(context, e),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete',
                  onPressed: () => _delete(context, e),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
