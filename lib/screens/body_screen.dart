// lib/screens/body_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/body_weight.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../widgets/dialogs.dart';

/// The body weight log: the current weight on top, then every entry, newest
/// first.
///
/// Bodyweight lifts always use the newest entry, so a change here also changes
/// the volume, records and e1RM of past workouts.
class BodyScreen extends StatelessWidget {
  const BodyScreen({super.key});

  /// Asks for today's weight and adds it to the log.
  Future<void> _log(BuildContext context) async {
    final p = context.read<WorkoutProvider>();
    final value = await showNumberDialog(
      context,
      title: 'Log body weight',
      initial: p.bodyKg == 0 ? '' : p.fmtWeight(p.bodyKg),
      suffix: p.unitLabel,
    );
    if (value == null || value <= 0) return;
    await p.addBodyWeight(value);
  }

  /// Corrects the weight of an existing entry.
  Future<void> _editWeight(BuildContext context, BodyWeight entry) async {
    final p = context.read<WorkoutProvider>();
    final shown = p.fmtWeight(entry.weightKg);
    final value = await showNumberDialog(
      context,
      title: 'Edit body weight',
      initial: shown,
      suffix: p.unitLabel,
    );
    if (value == null || value <= 0) return;
    // Leave the stored kilograms alone if the number was not changed, so
    // unit rounding cannot make the value drift.
    if (value == double.tryParse(shown)) return;
    await p.updateBodyWeight(entry.copyWith(weightKg: p.fromDisplay(value)));
  }

  /// Moves an entry to another day, keeping its time of day.
  Future<void> _editDate(BuildContext context, BodyWeight entry) async {
    final p = context.read<WorkoutProvider>();
    final day = await showDatePicker(
      context: context,
      initialDate: entry.date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (day == null) return;
    final old = entry.date;
    await p.updateBodyWeight(
      entry.copyWith(
        date: DateTime(day.year, day.month, day.day, old.hour, old.minute),
      ),
    );
  }

  /// Removes an entry after confirming.
  Future<void> _delete(BuildContext context, BodyWeight entry) async {
    final p = context.read<WorkoutProvider>();
    final ok = await confirmDialog(
      context,
      title: 'Delete entry?',
      message: 'This removes the weight logged on '
          '${DateFormat.yMMMd().format(entry.date)}.',
      confirmLabel: 'Delete',
    );
    if (!ok) return;
    await p.deleteBodyWeight(entry.id!);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final theme = Theme.of(context);
    final entries = p.bodyWeights;

    // Explains where the number on the summary card comes from.
    final String source;
    if (entries.isNotEmpty) {
      source = 'Logged ${DateFormat.yMMMEd().format(entries.first.date)}';
    } else if (p.bodyKg > 0) {
      source = 'Your estimate. Log a weight to replace it.';
    } else {
      source = 'Bodyweight lifts count added weight only.';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Weight')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _log(context),
        icon: const Icon(Icons.add),
        label: const Text('Log weight'),
      ),
      body: ListView(
        // The bottom space keeps the last row clear of the button.
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.bodyKg == 0
                        ? 'Not set'
                        : '${p.fmtWeight(p.bodyKg)} ${p.unitLabel}',
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    source,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (entries.isNotEmpty) const SectionHeader('History'),
          for (final entry in entries)
            ListTile(
              title: Text('${p.fmtWeight(entry.weightKg)} ${p.unitLabel}'),
              subtitle: Text(DateFormat.yMMMEd().format(entry.date)),
              onTap: () => _editWeight(context, entry),
              trailing: PopupMenuButton<String>(
                onSelected: (action) {
                  switch (action) {
                    case 'weight':
                      _editWeight(context, entry);
                    case 'date':
                      _editDate(context, entry);
                    case 'delete':
                      _delete(context, entry);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'weight', child: Text('Edit weight')),
                  PopupMenuItem(value: 'date', child: Text('Change date')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
        ],
      ),
    );
  }
}