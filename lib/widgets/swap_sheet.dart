// lib/widgets/swap_sheet.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../alternatives.dart';
import '../models/exercise.dart';
import '../muscles.dart';
import '../state/workout_provider.dart';

/// Bottom sheet listing alternatives to [original]. Returns the chosen
/// exercise, or null if the sheet was closed.
Future<Exercise?> showSwapSheet(BuildContext context, Exercise original) {
  return showModalBottomSheet<Exercise>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SwapSheet(original: original),
  );
}

/// Capitalised enum name, for chips and subtitles.
String _label(String name) => '${name[0].toUpperCase()}${name.substring(1)}';

class _SwapSheet extends StatefulWidget {
  const _SwapSheet({required this.original});

  final Exercise original;

  @override
  State<_SwapSheet> createState() => _SwapSheetState();
}

class _SwapSheetState extends State<_SwapSheet> {
  /// Equipment currently hidden. Starts with the original's, since that is
  /// usually what is busy.
  late final Set<Equipment> _hidden = {widget.original.equipment};

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    // Records exist only for exercises with completed working sets.
    final logged = {for (final r in p.records) r.exerciseId};
    final all = rankAlternatives(
      widget.original,
      p.exercises,
      loggedIds: logged,
    );
    final shown = all.where((e) => !_hidden.contains(e.equipment)).toList();
    final used = {for (final e in all) e.equipment};
    final theme = Theme.of(context);

    // Why the list is empty, if it is.
    final String empty;
    if (widget.original.primaryMuscles.isEmpty) {
      empty = 'Tag this exercise\'s muscles in Exercises to get alternatives.';
    } else if (all.isEmpty) {
      empty = 'No other exercise works the same main muscle.';
    } else {
      empty = 'Turn an equipment filter back on to see more.';
    }

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Swap ${widget.original.name}',
              style: theme.textTheme.titleLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final q in Equipment.values)
                  if (used.contains(q))
                    FilterChip(
                      label: Text(_label(q.name)),
                      selected: !_hidden.contains(q),
                      onSelected: (on) => setState(
                            () => on ? _hidden.remove(q) : _hidden.add(q),
                      ),
                    ),
              ],
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(empty, textAlign: TextAlign.center),
              ),
            )
                : ListView(
              children: [
                for (final e in shown)
                  ListTile(
                    title: Text(e.name),
                    subtitle: Text(
                      '${_label(e.equipment.name)} · '
                          '${e.primaryMuscles.map((m) => _label(m.name)).join(', ')}'
                          '${logged.contains(e.id) ? ' · done before' : ''}',
                    ),
                    onTap: () => Navigator.pop(context, e),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}