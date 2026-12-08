// lib/screens/history_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/workout.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/dialogs.dart';
import 'session_screen.dart';

/// Past workouts grouped by month: tap to view/edit the sets, swipe to
/// delete, menu to change the date or split.
///
/// Body only (no Scaffold): it lives in the History tab of the Workouts hub.
class HistoryList extends StatelessWidget {
  const HistoryList({super.key});

  Future<void> _saveAsTemplate(BuildContext context, Workout w) async {
    final c = TextEditingController(text: '${w.splitName} template');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save as template'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Template name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final ok = await context.read<WorkoutProvider>().saveWorkoutAsTemplate(
      w.id!,
      name,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(ok ? 'Template saved' : 'That name is already used'),
          duration: const Duration(seconds: 2),
          persist: false,
        ),
      );
  }

  /// Lets the user change a workout's date and split, then saves it.
  Future<void> _editInfo(BuildContext context, Workout w) async {
    final updated = await showDialog<Workout>(
      context: context,
      builder: (_) => _EditWorkoutDialog(workout: w),
    );
    if (updated == null || !context.mounted) return;
    await context.read<WorkoutProvider>().updateWorkout(updated);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final scheme = Theme.of(context).colorScheme;

    if (p.workouts.isEmpty) {
      return const Center(
        child: Text(
          'No workouts yet.\nStart one from the Start tab.',
          textAlign: TextAlign.center,
        ),
      );
    }

    // Flatten into month headers (String) and workouts (Workout).
    final items = <Object>[];
    String? lastMonth;
    for (final w in p.workouts) {
      final month = DateFormat.yMMMM().format(w.date);
      if (month != lastMonth) {
        items.add(month);
        lastMonth = month;
      }
      items.add(w);
    }

    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        if (item is String) return SectionHeader(item);

        final w = item as Workout;
        final s = p.summaries[w.id];
        final inProgress = w.id == p.activeWorkoutId;

        return Dismissible(
          key: ValueKey('workout-${w.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            color: scheme.errorContainer,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            child: Icon(Icons.delete, color: scheme.onErrorContainer),
          ),
          confirmDismiss: (_) => confirmDialog(
            context,
            title: 'Delete workout?',
            message: 'This removes the workout and all of its sets.',
          ),
          onDismissed: (_) =>
              context.read<WorkoutProvider>().deleteWorkout(w.id!),
          child: ListTile(
            leading: IconBadge(splitIcon(w.splitName), size: 40),
            title: Text(
              '${w.splitName} · ${DateFormat.MMMEd().format(w.date)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: s == null
                ? null
                : Text(
              '${s.exerciseCount} exercises · ${s.setCount} sets · ${p.fmtVolume(s.volume)} ${p.unitLabel}'
                  '${w.duration == null ? '' : ' · ${formatDuration(w.duration!)}'}',
            ),
            trailing: inProgress
                ? const Chip(label: Text('In progress'))
                : PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert, color: scheme.onSurfaceVariant),
              onSelected: (v) {
                if (v == 'template') _saveAsTemplate(context, w);
                if (v == 'edit') _editInfo(context, w);
              },
              itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('Edit date & split'),
                      ),
                      PopupMenuItem(
                        value: 'template',
                        child: Text('Save as template'),
                      ),
                    ],
                  ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SessionScreen(workoutId: w.id!),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Dialog for changing a past workout's date and split. Pops with the
/// updated [Workout], or null when cancelled.
class _EditWorkoutDialog extends StatefulWidget {
  const _EditWorkoutDialog({required this.workout});

  /// The workout being edited.
  final Workout workout;

  @override
  State<_EditWorkoutDialog> createState() => _EditWorkoutDialogState();
}

class _EditWorkoutDialogState extends State<_EditWorkoutDialog> {
  late DateTime _date = widget.workout.date;
  late String _split = widget.workout.splitName;

  /// Opens the date picker. Only the day changes: the original time of day
  /// is kept so ordering within a day stays stable.
  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit workout'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(DateFormat.yMMMEd().format(_date)),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: [
              for (final s in kSplits) ButtonSegment(value: s, label: Text(s)),
            ],
            selected: {_split},
            onSelectionChanged: (v) => setState(() => _split = v.first),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            widget.workout.copyWith(
              date: _date,
              splitName: _split,
              // Shift the end time with the start so the duration is unchanged.
              endedAt: widget.workout.endedAt?.add(
                _date.difference(widget.workout.date),
              ),
            ),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
