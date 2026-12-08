// lib/widgets/exercise_profile_sheet.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/exercise.dart';
import '../muscles.dart';
import '../state/workout_provider.dart';

/// Bottom sheet for the parts of an exercise the Edit dialog does not cover:
/// which muscles it trains (primary count 1.0 per set, secondary 0.5),
/// the equipment it needs, and, for bodyweight lifts, how much of body
/// weight counts as load. Saves through [WorkoutProvider.setExerciseProfile].
Future<void> showExerciseProfileSheet(BuildContext context, Exercise exercise) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ProfileSheet(exercise: exercise),
  );
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet({required this.exercise});

  final Exercise exercise;

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  /// At most this many secondary muscles (keeps tagging honest).
  static const _maxSecondary = 3;

  late final List<Muscle> _primary = [...widget.exercise.primaryMuscles];
  late final List<Muscle> _secondary = [...widget.exercise.secondaryMuscles];
  late Equipment _equipment = widget.exercise.equipment;
  late double _bwFactor = widget.exercise.bwFactor;

  /// Tapping a primary chip toggles it; a muscle can't be both roles.
  void _togglePrimary(Muscle m) {
    setState(() {
      if (_primary.contains(m)) {
        _primary.remove(m);
      } else {
        _primary.add(m);
        _secondary.remove(m);
      }
    });
  }

  /// Tapping a secondary chip toggles it (up to [_maxSecondary]).
  void _toggleSecondary(Muscle m) {
    setState(() {
      if (_secondary.contains(m)) {
        _secondary.remove(m);
      } else if (_secondary.length < _maxSecondary) {
        _secondary.add(m);
        _primary.remove(m);
      }
    });
  }

  /// Saves and closes. Needs at least one primary muscle.
  Future<void> _save() async {
    final provider = context.read<WorkoutProvider>();
    final navigator = Navigator.of(context);
    await provider.setExerciseProfile(
      widget.exercise,
      equipment: _equipment,
      bwFactor: _bwFactor,
      primary: _primary,
      secondary: _secondary,
    );
    navigator.pop();
  }

  /// "100%", "64%", "None".
  String _pct(double f) => f <= 0 ? 'None' : '${(f * 100).round()}%';

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Standard choices plus the current value if it is something custom.
    final bwOptions = <double>{1.0, 0.64, 0.5, 0.0, _bwFactor}.toList()
      ..sort((a, b) => b.compareTo(a));

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.exercise.name, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'A set counts fully toward primary muscles and half toward '
              'secondary ones.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            _label('Primary muscles'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in Muscle.values)
                  FilterChip(
                    label: Text(m.label),
                    selected: _primary.contains(m),
                    onSelected: (_) => _togglePrimary(m),
                  ),
              ],
            ),
            _label('Secondary muscles (up to $_maxSecondary)'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final m in Muscle.values)
                  FilterChip(
                    label: Text(m.label),
                    selected: _secondary.contains(m),
                    // Disabled once the limit is reached.
                    onSelected:
                        _secondary.contains(m) ||
                            _secondary.length < _maxSecondary
                        ? (_) => _toggleSecondary(m)
                        : null,
                  ),
              ],
            ),
            _label('Equipment'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final e in Equipment.values)
                  ChoiceChip(
                    label: Text(e.label),
                    selected: _equipment == e,
                    onSelected: (_) => setState(() => _equipment = e),
                  ),
              ],
            ),
            if (widget.exercise.bodyweight) ...[
              _label('Body weight counted as load'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final f in bwOptions)
                    ChoiceChip(
                      label: Text(_pct(f)),
                      selected: _bwFactor == f,
                      onSelected: (_) => setState(() => _bwFactor = f),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '100% for pull-ups and dips, about 64% for push-ups, '
                'None for leg raises and crunches.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _primary.isEmpty ? null : _save,
                  child: const Text('Save'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
