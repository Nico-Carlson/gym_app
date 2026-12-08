// lib/screens/template_editor_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../alternatives.dart';
import '../models/exercise.dart';
import '../models/set_log.dart';
import '../models/workout_template.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/stepper_field.dart';
import '../widgets/swap_sheet.dart';

/// One planned set while editing. Weight is kept in kilograms.
class _Planned {
  _Planned(this.exerciseId, this.reps, this.weightKg, {this.isWarmup = false});
  final int exerciseId;
  final int reps;
  final double weightKg;
  bool isWarmup; // toggled by tapping the row
}

/// Create or edit a template. [template] null means create mode.
///
/// Uses the same flow as the session screen: pick an exercise, adjust the
/// prefilled weight/reps with steppers, tap "Add set". Added sets are listed
/// below, grouped by exercise; tap one to switch warm-up on or off, or swipe
/// it away. The swap button on a group replaces its exercise.
class TemplateEditorScreen extends StatefulWidget {
  const TemplateEditorScreen({super.key, this.template});

  /// Template being edited, or null to create a new one.
  final WorkoutTemplate? template;

  @override
  State<TemplateEditorScreen> createState() => _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends State<TemplateEditorScreen> {
  final _name = TextEditingController();
  final _weightCtl = TextEditingController();
  final _repsCtl = TextEditingController();
  String _split = kSplits.first;
  final List<_Planned> _sets = [];
  Exercise? _exercise; // exercise picked in the input card
  List<SetLog> _lastSession = []; // its sets from the last real workout
  bool _loading = false;
  bool _warmup = false; // the next added set is a warm-up

  WorkoutProvider get _p => context.read<WorkoutProvider>();

  @override
  void initState() {
    super.initState();
    final t = widget.template;
    if (t != null) {
      _name.text = t.name;
      _split = t.splitName;
      _load(t.id!);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _weightCtl.dispose();
    _repsCtl.dispose();
    super.dispose();
  }

  /// Loads the template's existing sets into the editable list.
  Future<void> _load(int id) async {
    setState(() => _loading = true);
    final rows = await _p.templateSetsFor(id);
    if (!mounted) return;
    setState(() {
      for (final s in rows) {
        _sets.add(
          _Planned(
            s.exerciseId,
            s.targetReps,
            s.targetWeight,
            isWarmup: s.isWarmup,
          ),
        );
      }
      _loading = false;
    });
  }

  bool get _canSave => _name.text.trim().isNotEmpty && _sets.isNotEmpty;

  /// Picks [e] and fetches its last logged session for prefilling.
  Future<void> _selectExercise(Exercise e) async {
    final last = await _p.lastSession(e.id!);
    if (!mounted) return;
    setState(() {
      _exercise = e;
      _lastSession = last;
      _warmup = false;
    });
    _prefill();
  }

  /// Prefills from the last working set of this exercise already in the template,
  /// else from the last logged session, else empty.
  void _prefill() {
    final ex = _exercise;
    if (ex == null) return;
    final p = _p;
    final inTemplate = _sets
        .where((s) => s.exerciseId == ex.id && !s.isWarmup)
        .lastOrNull;
    if (inTemplate != null) {
      _weightCtl.text = p.fmtWeight(inTemplate.weightKg);
      _repsCtl.text = '${inTemplate.reps}';
    } else if (_lastSession.isNotEmpty) {
      _weightCtl.text = p.fmtWeight(_lastSession.last.weight);
      _repsCtl.text = '${_lastSession.last.reps}';
    } else {
      _weightCtl.text = '';
      _repsCtl.text = '';
    }
  }

  /// Adds [delta] (in the user's unit) to the weight input, clamped 0-5000.
  void _bumpWeight(double delta) {
    final cur = double.tryParse(_weightCtl.text.replaceAll(',', '.')) ?? 0;
    _weightCtl.text = formatWeight((cur + delta).clamp(0, 5000).toDouble());
  }

  /// Adds [delta] to the reps input, clamped 0-200.
  void _bumpReps(int delta) {
    final cur = int.tryParse(_repsCtl.text) ?? 0;
    _repsCtl.text = '${(cur + delta).clamp(0, 200)}';
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message),duration: const Duration(seconds: 2),
        persist: false,));
  }

  /// Adds the input card's values as a planned set.
  void _addSet() {
    final ex = _exercise;
    if (ex == null) {
      _snack('Pick an exercise first');
      return;
    }
    final shown = double.tryParse(_weightCtl.text.replaceAll(',', '.'));
    final reps = int.tryParse(_repsCtl.text);
    if (shown == null || shown < 0 || reps == null || reps <= 0) {
      _snack('Enter weight and reps');
      return;
    }
    HapticFeedback.lightImpact();
    setState(
          () => _sets.add(
        _Planned(ex.id!, reps, _p.fromDisplay(shown), isWarmup: _warmup),
      ),
    );
  }

  /// Replaces one exercise's planned sets with an alternative. Reps are kept
  /// and weights come from the new exercise's last session.
  Future<void> _swap(int fromId) async {
    final original = _p.exercises.firstWhere((e) => e.id == fromId);
    final choice = await showSwapSheet(context, original);
    if (choice == null || !mounted) return;
    final last = await _p.lastSession(choice.id!);
    if (!mounted) return;
    setState(() {
      final moving = _sets.where((s) => s.exerciseId == fromId).toList();
      final weights = swapWeights(
        [for (final s in moving) s.isWarmup],
        [for (final s in last) s.weight],
      );
      for (var i = 0; i < moving.length; i++) {
        _sets[_sets.indexOf(moving[i])] = _Planned(
          choice.id!,
          moving[i].reps,
          weights[i],
          isWarmup: moving[i].isWarmup,
        );
      }
    });
    // The input card may still show values for the replaced exercise.
    if (_exercise?.id == fromId) await _selectExercise(choice);
  }

  /// Saves and closes; shows a snackbar if the name is already taken.
  Future<void> _save() async {
    final p = _p;
    // Number sets 1, 2, 3... within each exercise.
    final counts = <int, int>{};
    final sets = <TemplateSet>[
      for (final s in _sets)
        TemplateSet(
          exerciseId: s.exerciseId,
          setNumber: counts.update(
            s.exerciseId,
                (n) => n + 1,
            ifAbsent: () => 1,
          ),
          targetReps: s.reps,
          targetWeight: s.weightKg,
          isWarmup: s.isWarmup,
        ),
    ];
    final t = WorkoutTemplate(
      id: widget.template?.id,
      name: _name.text.trim(),
      splitName: _split,
      notes: widget.template?.notes,
    );
    final ok = widget.template == null
        ? await p.createTemplate(t, sets)
        : await p.updateTemplate(t, sets);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      _snack('That template name is already used');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.template == null ? 'New template' : 'Edit template'),
        actions: [
          TextButton(
            onPressed: _canSave ? _save : null,
            child: const Text('Save'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        keyboardDismissBehavior:
        ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: ValueKey(_split),
            initialValue: _split,
            decoration: const InputDecoration(labelText: 'Split'),
            items: [
              for (final s in kSplits)
                DropdownMenuItem(value: s, child: Text(s)),
            ],
            onChanged: (v) => setState(() => _split = v ?? _split),
          ),
          const SectionHeader('Add sets'),
          _inputCard(p),
          const SectionHeader('Planned sets'),
          if (_sets.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No sets yet',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ..._groups(p),
        ],
      ),
    );
  }

  /// Exercise picker, weight/reps steppers and the Add button.
  Widget _inputCard(WorkoutProvider p) {
    // This template's split first, then everything else.
    final exercises = [...p.exercises]
      ..sort((a, b) {
        final am = a.defaultSplit == _split ? 0 : 1;
        final bm = b.defaultSplit == _split ? 0 : 1;
        if (am != bm) return am - bm;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    // Warm-ups and working sets are numbered separately.
    final nextNumber =
        _sets
            .where(
              (s) => s.exerciseId == _exercise?.id && s.isWarmup == _warmup,
        )
            .length +
            1;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            DropdownMenu<int>(
              key: ValueKey(_exercise?.id),
              expandedInsets: EdgeInsets.zero,
              label: const Text('Exercise'),
              initialSelection: _exercise?.id,
              menuHeight: 320,
              enableFilter: true,
              requestFocusOnTap: true,
              dropdownMenuEntries: [
                for (final e in exercises)
                  DropdownMenuEntry(value: e.id!, label: e.name),
              ],
              onSelected: (id) {
                if (id == null) return;
                _selectExercise(exercises.firstWhere((e) => e.id == id));
              },
            ),
            const SizedBox(height: 20),
            StepperField(
              label: 'Weight',
              suffix: p.unitLabel,
              controller: _weightCtl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              formatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              onMinus: () => _bumpWeight(-p.weightStep),
              onPlus: () => _bumpWeight(p.weightStep),
            ),
            const SizedBox(height: 12),
            StepperField(
              label: 'Reps',
              controller: _repsCtl,
              keyboardType: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              onMinus: () => _bumpReps(-1),
              onPlus: () => _bumpReps(1),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Warm-up set'),
              value: _warmup,
              onChanged: (v) {
                setState(() => _warmup = v);
                if (!v) _prefill();
              },
            ),
            SizedBox(
              height: 56,
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _addSet,
                icon: const Icon(Icons.add),
                label: Text(
                  _warmup
                      ? 'Add warm-up $nextNumber'
                      : _exercise == null
                      ? 'Add set'
                      : 'Add set $nextNumber',
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One card per exercise, in the order each was first added.
  List<Widget> _groups(WorkoutProvider p) {
    final names = {for (final e in p.exercises) e.id: e.name};
    final groups = <int, List<_Planned>>{};
    for (final s in _sets) {
      groups.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return [
      for (final entry in groups.entries)
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        names[entry.key] ?? 'Exercise',
                        style: textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Swap exercise',
                      icon: const Icon(Icons.swap_horiz),
                      onPressed: () => _swap(entry.key),
                    ),
                  ],
                ),
              ),
              const Divider(),
              for (var i = 0; i < entry.value.length; i++)
                Dismissible(
                  key: ObjectKey(entry.value[i]),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: scheme.errorContainer,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    child: Icon(Icons.delete, color: scheme.onErrorContainer),
                  ),
                  onDismissed: (_) =>
                      setState(() => _sets.remove(entry.value[i])),
                  child: ListTile(
                    onTap: () => setState(
                          () => entry.value[i].isWarmup = !entry.value[i].isWarmup,
                    ),
                    trailing: entry.value[i].isWarmup
                        ? Text('warm-up', style: textTheme.bodySmall)
                        : null,
                    leading: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        entry.value[i].isWarmup
                            ? 'W'
                            : '${entry.value.take(i + 1).where((s) => !s.isWarmup).length}',
                        style: textTheme.labelLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    title: Text(
                      '${entry.value[i].weightKg == 0 && !p.isBodyweight(entry.key) ? 'No weight' : '${p.fmtWeight(entry.value[i].weightKg)} ${p.unitLabel}'}'
                          ' × ${entry.value[i].reps}',
                      style: textTheme.titleMedium?.copyWith(
                        // Warm-ups are dimmed.
                        color: entry.value[i].isWarmup ? scheme.onSurfaceVariant : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
    ];
  }
}