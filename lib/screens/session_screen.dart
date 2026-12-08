// lib/screens/session_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'dart:async';

import '../models/exercise.dart';
import '../models/set_log.dart';
import '../models/workout.dart';
import '../overload.dart';
import '../state/settings_provider.dart';
import '../state/workout_provider.dart';
import '../utils.dart';
import '../widgets/dialogs.dart';
import '../widgets/stepper_field.dart';
import '../widgets/swap_sheet.dart';

/// Logs and edits the sets of one workout.
///
/// [isActive] = a live workout (has a Finish button); otherwise it was pushed
/// from History for viewing/editing. Sets from a template arrive as PLANNED
/// (not completed): tick them off, or edit them to the weight/reps you did.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.workoutId,
    this.isActive = false,
  });

  /// The workout to show.
  final int workoutId;

  /// True for the live workout; shows the Finish button.
  final bool isActive;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  bool _loaded = false;
  Workout? _workout;
  List<SetLog> _sets = []; // planned and completed, in entry order
  Exercise? _exercise; // exercise picked in the input card
  List<SetLog> _lastSession = []; // its sets from the previous workout
  late WeightUnit _lastUnit;
  bool _warmup = false; // the next added set is a warm-up

  final _weightCtl = TextEditingController();
  final _repsCtl = TextEditingController();
  final _rirCtl = TextEditingController();

  WorkoutProvider get _p => context.read<WorkoutProvider>();

  @override
  void initState() {
    super.initState();
    _lastUnit = context.read<WorkoutProvider>().unit;
    _load();
  }

  @override
  void dispose() {
    _weightCtl.dispose();
    _repsCtl.dispose();
    _rirCtl.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------------- loading

  /// Loads the workout and all of its sets (planned included).
  Future<void> _load() async {
    final p = _p;
    final w = await p.getWorkout(widget.workoutId);
    final sets = await p.setsFor(widget.workoutId);
    if (!mounted) return;
    setState(() {
      _workout = w;
      _sets = sets;
      _loaded = true;
    });
  }

  /// Re-reads just the sets after a change.
  Future<void> _reloadSets() async {
    final sets = await _p.setsFor(widget.workoutId);
    if (!mounted) return;
    setState(() => _sets = sets);
  }

  /// Picks [e] in the input card and fetches its previous session for hints.
  Future<void> _selectExercise(Exercise e) async {
    final last = await _p.lastSession(
      e.id!,
      excludeWorkoutId: widget.workoutId,
    );
    if (!mounted) return;
    setState(() {
      _exercise = e;
      _lastSession = last;
      _warmup = false;
    });
    _rirCtl.clear();
    _prefill();
  }

  /// Double-progression target for the picked exercise, built from its last
  /// session. Computed on demand so it follows the current lb/kg unit.
  OverloadSuggestion? _suggest(WorkoutProvider p) {
    final ex = _exercise;
    if (ex == null) return null;
    return suggestNext(_lastSession, ex, stepKg: p.fromDisplay(p.weightStep));
  }

  /// Pre-fills weight/reps so the next set is usually one tap: the suggested
  /// target for this set number, else repeat the previous set.
  void _prefill() {
    final ex = _exercise;
    if (ex == null) return;
    final p = _p;
    final current = _sets
        .where((s) => s.exerciseId == ex.id && s.completed && !s.isWarmup)
        .toList();
    final sug = _suggest(p);
    if (sug != null && current.length < sug.sets.length) {
      final t = sug.sets[current.length];
      _weightCtl.text = p.fmtWeight(t.weightKg);
      _repsCtl.text = '${t.reps}';
      return;
    }
    SetLog? src;
    if (current.isNotEmpty) {
      src = current.last;
    } else if (_lastSession.isNotEmpty) {
      src = _lastSession.last;
    }
    _weightCtl.text = src == null ? '' : p.fmtWeight(src.weight);
    _repsCtl.text = src == null ? '' : '${src.reps}';
  }

  // ----------------------------------------------------------------- actions

  /// Shows a one-line snackbar, replacing any current one.
  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message),duration: const Duration(seconds: 2),
        persist: false,));
  }

  /// Text for a set's weight. Bodyweight lifts show "BW" or "BW +25"; other
  /// lifts the plain number. [withUnit] appends the unit label.
  String _weightText(
      WorkoutProvider p,
      double kg,
      bool bw, {
        bool withUnit = false,
      }) {
    final unit = withUnit ? ' ${p.unitLabel}' : '';
    if (!bw) return '${p.fmtWeight(kg)}$unit';
    return kg == 0 ? 'BW' : 'BW +${p.fmtWeight(kg)}$unit';
  }

  /// Adds [delta] (in the user's unit) to the weight input, clamped 0-5000.
  void _bumpWeight(double delta) {
    final cur = double.tryParse(_weightCtl.text.replaceAll(',', '.')) ?? 0;
    final next = (cur + delta).clamp(0, 5000).toDouble();
    _weightCtl.text = formatWeight(next);
  }

  /// Adds [delta] to the reps input, clamped 0-200.
  void _bumpReps(int delta) {
    final cur = int.tryParse(_repsCtl.text) ?? 0;
    _repsCtl.text = '${(cur + delta).clamp(0, 200)}';
  }

  /// RIR steps 0-10. "+" on an empty field starts at 0; "-" below 0 clears it.
  void _bumpRir(int delta) {
    final cur = int.tryParse(_rirCtl.text);
    if (cur == null) {
      if (delta > 0) _rirCtl.text = '0';
      return;
    }
    final next = cur + delta;
    _rirCtl.text = next < 0 ? '' : '${next.clamp(0, 10)}';
  }

  /// Logs a new completed set from the input card.
  Future<void> _addSet() async {
    final ex = _exercise;
    if (ex == null) {
      _snack('Pick an exercise first');
      return;
    }
    final p = _p;
    final shown = double.tryParse(_weightCtl.text.replaceAll(',', '.'));
    final reps = int.tryParse(_repsCtl.text);
    final rir = _warmup
        ? null
        : int.tryParse(_rirCtl.text)?.clamp(0, 10).toInt();
    if (shown == null || shown < 0 || reps == null || reps <= 0) {
      _snack('Enter weight and reps');
      return;
    }
    await p.addSet(
      workoutId: widget.workoutId,
      exerciseId: ex.id!,
      reps: reps,
      rir: rir,
      isWarmup: _warmup,
      weight: p.fromDisplay(shown), // typed in the user's unit, stored as kg
    );
    HapticFeedback.lightImpact();
    await _reloadSets();
    // While warming up, keep what was typed so the next step up is quick.
    if (mounted && !_warmup) _prefill();
  }

  /// Creates a new exercise from the dialog and selects it.
  Future<void> _newExercise() async {
    final s = context.read<SettingsProvider>();
    final draft = await showExerciseDialog(
      context,
      initialSplit: _workout!.splitName,
      initialRepMin: s.defaultRepMin,
      initialRepMax: s.defaultRepMax,
    );
    if (draft == null || !mounted) return;
    final created = await _p.addExercise(
      draft.name,
      draft.defaultSplit,
      repMin: draft.repMin,
      repMax: draft.repMax,
      bodyweight: draft.bodyweight,
    );
    if (!mounted) return;
    if (created == null) {
      _snack('"${draft.name}" already exists');
      return;
    }
    _selectExercise(created);
  }

  /// Edits a set with the stepper dialog. Saving a planned set counts it as
  /// done: you changed it to what you actually lifted.
  Future<void> _editSet(SetLog s) async {
    final p = _p;
    final updated = await showEditSetDialog(
      context,
      s,
      weightText: p.fmtWeight(s.weight),
      unitLabel: p.unitLabel,
      weightStep: p.weightStep,
      toStorage: p.fromDisplay,
      bodyweight: p.isBodyweight(s.exerciseId),
    );
    if (updated == null || !mounted) return;
    await p.updateSet(updated.copyWith(completed: true));
    await _reloadSets();
  }

  /// Offers alternatives to [original]. Its unticked sets move to the chosen
  /// exercise, which is then picked in the input card.
  Future<void> _swap(Exercise original) async {
    final choice = await showSwapSheet(context, original);
    if (choice == null || !mounted) return;
    await _p.swapPlannedSets(
      workoutId: widget.workoutId,
      fromId: original.id!,
      toId: choice.id!,
    );
    await _reloadSets();
    if (mounted) await _selectExercise(choice);
  }

  /// A planned weighted set with no weight yet (swapped to a new exercise).
  bool _needsWeight(SetLog s) =>
      !s.completed && s.weight == 0 && !_p.isBodyweight(s.exerciseId);

  /// Marks a planned set as done, keeping its planned weight and reps. A set
  /// with no weight opens the editor instead, so 0 is never logged by a tap.
  Future<void> _tick(SetLog s) async {
    if (_needsWeight(s)) return _editSet(s);
    await _p.updateSet(s.copyWith(completed: true));
    HapticFeedback.lightImpact();
    await _reloadSets();
  }

  /// Deletes a set with an Undo snackbar.
  Future<void> _deleteSet(SetLog s) async {
    // Remove locally first so the swiped row leaves the tree immediately.
    setState(() => _sets = _sets.where((x) => x.id != s.id).toList());
    final p = _p;
    await p.deleteSet(s);
    if (!mounted) return;
    _prefill();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Set deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              await p.restoreSet(s);
              await _reloadSets();
            },
          ),
          duration: const Duration(seconds: 2),
          persist: false,
        ),
      );
  }

  /// Flips the deload switch of this template workout, then re-reads the sets
  /// so the planned targets on screen follow the change.
  Future<void> _toggleDeload(bool on) async {
    await _p.setDeload(widget.workoutId, on);
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    _snack(on ? 'Deload: template targets' : 'Targets back to suggestions');
  }

  /// Ends the workout. If planned sets are still unticked, asks first because
  /// they are discarded; a workout with no completed sets is discarded too.
  Future<void> _finish() async {
    final planned = _sets.where((s) => !s.completed).length;
    final done = _sets.length - planned;
    if (planned > 0) {
      final ok = await confirmDialog(
        context,
        title: 'Finish workout?',
        message:
        '$planned unticked ${planned == 1 ? 'set' : 'sets'} will be discarded.',
        confirmLabel: 'Finish',
      );
      if (!ok || !mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    await _p.finishWorkout();
    messenger.showSnackBar(
      SnackBar(
        content: Text(done == 0 ? 'Empty workout discarded' : 'Workout saved'),
        duration: const Duration(seconds: 2),
        persist: false,
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  /// Handles the app bar's overflow menu (edit notes / delete workout).
  Future<void> _onMenu(String value) async {
    final w = _workout!;
    if (value == 'notes') {
      final text = await showTextDialog(
        context,
        title: 'Workout notes',
        initial: w.notes ?? '',
        hint: 'How did it feel?',
        multiline: true,
      );
      if (text == null || !mounted) return;
      final updated = w.copyWith(notes: text);
      await _p.updateWorkout(updated);
      if (!mounted) return;
      setState(() => _workout = updated);
    } else if (value == 'delete') {
      final ok = await confirmDialog(
        context,
        title: 'Delete workout?',
        message: 'This removes the workout and all of its sets.',
      );
      if (!ok || !mounted) return;
      await _p.deleteWorkout(widget.workoutId);
      if (mounted) Navigator.of(context).pop();
    }
  }

  // ------------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();

    // Unit was switched while this screen is open: re-fill the inputs in the
    // new unit (after this frame, since it edits text controllers).
    if (p.unit != _lastUnit) {
      _lastUnit = p.unit;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _prefill();
      });
    }

    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final w = _workout;
    if (w == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Workout not found')),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    // Only completed working sets count toward the totals.
    final doneSets = _sets.where((s) => s.completed && !s.isWarmup).toList();
    final planned = _sets.where((s) => !s.completed).length;
    final volume = doneSets.fold<double>(0, (sum, s) => sum + p.effectiveWeight(s) * s.reps);

    return Scaffold(
      appBar: AppBar(
        title: Text('${w.splitName} · ${DateFormat.MMMEd().format(w.date)}'),
        actions: [
          if (widget.isActive)
            TextButton.icon(
              onPressed: _finish,
              icon: const Icon(Icons.check),
              label: const Text('Finish'),
            ),
          PopupMenuButton<String>(
            onSelected: _onMenu,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'notes', child: Text('Edit notes')),
              PopupMenuItem(value: 'delete', child: Text('Delete workout')),
            ],
          ),
        ],
      ),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (widget.isActive) ...[
            _ElapsedTimer(start: w.date),
            const SizedBox(height: 4),
          ],
          Text(
            '${doneSets.length} sets done'
                '${planned > 0 ? ' · $planned planned' : ''}'
                ' · ${p.fmtVolume(volume)} ${p.unitLabel} total'
                '${w.duration == null ? '' : ' · ${formatDuration(w.duration!)}'}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (w.notes != null && w.notes!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                w.notes!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          if (widget.isActive && w.templateId != null) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Deload day'),
              subtitle: const Text(
                "Use the template's own targets instead of suggestions",
              ),
              value: w.isDeload,
              onChanged: _toggleDeload,
            ),
          ],
          const SizedBox(height: 12),
          _buildInputCard(context, p, w),
          const SizedBox(height: 16),
          ..._buildGroups(context, p),
        ],
      ),
    );
  }

  /// The card at the top: exercise picker, weight/reps steppers, Add button.
  Widget _buildInputCard(BuildContext context, WorkoutProvider p, Workout w) {
    final scheme = Theme.of(context).colorScheme;

    // This workout's split first, then everything else.
    final exercises = [...p.exercises]
      ..sort((a, b) {
        final am = a.defaultSplit == w.splitName ? 0 : 1;
        final bm = b.defaultSplit == w.splitName ? 0 : 1;
        if (am != bm) return am - bm;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    // Warm-ups and working sets are numbered separately.
    final nextSetNumber =
        _sets
            .where(
              (s) =>
          s.exerciseId == _exercise?.id &&
              s.completed &&
              s.isWarmup == _warmup,
        )
            .length +
            1;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownMenu<int>(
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
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: _newExercise,
                  icon: const Icon(Icons.add),
                  tooltip: 'New exercise',
                ),
              ],
            ),
            if (_exercise != null && widget.isActive)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _swap(_exercise!),
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text('Swap exercise'),
                ),
              ),
            if (_exercise != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _lastSession.isEmpty
                      ? 'No previous sessions for this exercise'
                      : 'Last: ${_lastSession.map((s) => '${_weightText(p, s.weight, _exercise!.bodyweight)} × ${s.reps}').join('  ·  ')}',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            if (_exercise != null && _suggest(p) != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${_suggest(p)!.addWeight ? 'Try (add weight)' : 'Try (add reps)'}: '
                      '${_suggest(p)!.sets.map((s) => '${_weightText(p, s.weightKg, _exercise!.bodyweight)} × ${s.reps}').join('  ·  ')}',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: scheme.primary),
                ),
              ),
            const SizedBox(height: 20),
            StepperField(
              label: (_exercise?.bodyweight ?? false) ? 'Added weight' : 'Weight',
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
            if (!_warmup) ...[
              const SizedBox(height: 12),
              StepperField(
                label: 'RIR (optional)',
                controller: _rirCtl,
                keyboardType: TextInputType.number,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                onMinus: () => _bumpRir(-1),
                onPlus: () => _bumpRir(1),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Warm-up set'),
              value: _warmup,
              onChanged: (v) {
                setState(() => _warmup = v);
                // Back to working sets: restore the suggested target.
                if (!v) _prefill();
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 56,
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _addSet,
                icon: const Icon(Icons.add),
                label: Text(
                  _warmup
                      ? 'Add warm-up $nextSetNumber'
                      : _exercise == null
                      ? 'Add set'
                      : 'Add set $nextSetNumber',
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One card per exercise, in the order each was first logged.
  List<Widget> _buildGroups(BuildContext context, WorkoutProvider p) {
    // Map keeps insertion order: exercises appear in the order first logged.
    final groups = <int, List<SetLog>>{};
    for (final s in _sets) {
      groups.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    return [
      for (final sets in groups.values) _buildGroupCard(context, p, sets),
    ];
  }

  /// Card listing the sets of one exercise. Completed sets show their number
  /// and e1RM (warm-ups show "W"); planned sets show a checkbox to tick them off.
  Widget _buildGroupCard(
      BuildContext context,
      WorkoutProvider p,
      List<SetLog> sets,
      ) {
    final bw = p.isBodyweight(sets.first.exerciseId);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // Planned and warm-up weights don't count toward "Top".
    final topWeight = sets
        .where((s) => s.completed && !s.isWarmup)
        .fold<double>(0, (m, s) => s.weight > m ? s.weight : m);

    return Card(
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
                    sets.first.exerciseName ?? 'Exercise',
                    style: textTheme.titleMedium,
                  ),
                ),
                if (widget.isActive && sets.any((s) => !s.completed))
                  IconButton(
                    tooltip: 'Swap exercise',
                    icon: const Icon(Icons.swap_horiz),
                    onPressed: () => _swap(
                      p.exercises.firstWhere(
                            (e) => e.id == sets.first.exerciseId,
                      ),
                    ),
                  ),
                Text(
                  'Top ${_weightText(p, topWeight, bw, withUnit: true)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          for (var i = 0; i < sets.length; i++)
            Dismissible(
              key: ValueKey('set-${sets[i].id}'),
              direction: DismissDirection.endToStart,
              background: Container(
                color: scheme.errorContainer,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 24),
                child: Icon(Icons.delete, color: scheme.onErrorContainer),
              ),
              onDismissed: (_) => _deleteSet(sets[i]),
              child: ListTile(
                leading: sets[i].completed
                    ? Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    // Working sets count 1, 2, 3 on their own.
                    sets[i].isWarmup
                        ? 'W'
                        : '${sets.take(i + 1).where((s) => !s.isWarmup).length}',
                    style: textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                )
                    : Checkbox(value: false, onChanged: (_) => _tick(sets[i])),
                title: Text(
                  '${_needsWeight(sets[i]) ? 'Set weight' : _weightText(p, sets[i].weight, bw, withUnit: true)} × ${sets[i].reps}',
                  style: textTheme.titleMedium?.copyWith(
                    // Warm-ups are dimmed.
                    color: sets[i].isWarmup ? scheme.onSurfaceVariant : null,
                  ),
                ),
                trailing: Text(
                  !sets[i].completed
                      ? (sets[i].isWarmup ? 'warm-up · planned' : 'planned')
                      : sets[i].isWarmup
                      ? 'warm-up'
                      : 'e1RM ${p.fmtWeight(sets[i].copyWith(weight: p.effectiveWeight(sets[i])).estimated1RM)}'
                      '${sets[i].rir == null ? '' : ' · RIR ${sets[i].rir}'}',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                onTap: () => _editSet(sets[i]),
              ),
            ),
        ],
      ),
    );
  }
}

/// Live elapsed time since [start], refreshed every second.
class _ElapsedTimer extends StatefulWidget {
  const _ElapsedTimer({required this.start});

  /// When the workout began.
  final DateTime start;

  @override
  State<_ElapsedTimer> createState() => _ElapsedTimerState();
}

class _ElapsedTimerState extends State<_ElapsedTimer> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    // Rebuild once a second; cancelled in dispose so it never leaks.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = DateTime.now().difference(widget.start);
    final safe = d.isNegative ? Duration.zero : d;
    String two(int n) => n.toString().padLeft(2, '0');
    final h = safe.inHours;
    final text =
        '${h > 0 ? '$h:' : ''}${two(safe.inMinutes % 60)}:${two(safe.inSeconds % 60)}';
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.timer_outlined, size: 20, color: scheme.primary),
        const SizedBox(width: 6),
        Text(
          text,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}