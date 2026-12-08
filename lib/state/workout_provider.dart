// lib/state/workout_provider.dart
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;

import '../data/workout_repository.dart';
import '../metrics.dart';
import '../models/body_weight.dart';
import '../models/exercise.dart';
import '../models/set_log.dart';
import '../models/workout.dart';
import '../models/workout_template.dart';
import '../muscles.dart';
import '../overload.dart';
import '../session_stats.dart';
import '../utils.dart';

typedef VolumePoint = ({DateTime date, double volume});

class WorkoutSummary {
  final int exerciseCount;
  final int setCount;
  final double volume;

  const WorkoutSummary({
    required this.exerciseCount,
    required this.setCount,
    required this.volume,
  });
}

/// App-wide state. Screens read lists from here and call methods to mutate;
/// all SQL stays in [WorkoutRepository].
class WorkoutProvider extends ChangeNotifier {
  WorkoutProvider(this._repo);

  final WorkoutRepository _repo;

  bool loading = true;
  List<Exercise> exercises = [];
  List<Workout> workouts = []; // newest first
  List<WorkoutTemplate> templates = []; // A to Z
  List<PersonalRecord> records = [];
  final Map<int, WorkoutSummary> summaries = {};

  /// Set if startup failed (e.g. database couldn't open); shown by the UI.
  String? initError;

  // ------------------------------------------------------------------- units
  // The database always stores kilograms. Everything the user sees or types
  // goes through these helpers.

  WeightUnit unit = WeightUnit.lb;

  String get unitLabel => unit.label;
  /// The +/- step the user picked for each unit; falls back to the unit's
  /// default (5 lb / 2.5 kg) until they choose one.
  final Map<WeightUnit, double> _steps = {};

  /// Step sizes offered in Settings for [u].
  static List<double> stepChoices(WeightUnit u) =>
      u == WeightUnit.lb ? [1, 2.5, 5, 10] : [0.5, 1, 2.5, 5];

  /// +/- step in the current display unit.
  double get weightStep => _steps[unit] ?? unit.step;

  /// The body weight log, newest first.
  List<BodyWeight> bodyWeights = [];

  /// Rough weight given before anything was logged (kg, 0 = none). It is a
  /// preference, not a log entry.
  double _bodyEstimateKg = 0;

  /// True once the estimate question has been answered or skipped.
  bool _bodyAsked = false;

  static const _estimateKey = 'body_estimate_kg';
  static const _askedKey = 'body_estimate_asked';

  /// The body weight in kg used for bodyweight lifts: the newest log entry,
  /// else the estimate, else 0 (only the added load counts).
  double get bodyKg =>
      bodyWeights.isEmpty ? _bodyEstimateKg : bodyWeights.first.weightKg;

  /// True if the home menu should ask for an estimate.
  bool get needsBodyEstimate => !_bodyAsked && bodyKg == 0;

  /// True if [exerciseId] is a bodyweight lift.
  bool isBodyweight(int exerciseId) =>
      exercises.any((e) => e.id == exerciseId && e.bodyweight);

  /// Fraction of body weight that counts as load for [exerciseId]: the
  /// exercise's bwFactor for bodyweight lifts (1.0 pull-up, 0.64 push-up,
  /// 0.0 leg raise), 0 for every other lift.
  double _bodyFraction(int exerciseId) {
    for (final e in exercises) {
      if (e.id == exerciseId) return e.bodyweight ? e.bwFactor : 0;
    }
    return 0;
  }

  /// Load actually moved by a set: added weight plus the counted share of
  /// body weight (matches the SQL in the repository).
  double effectiveWeight(SetLog s) =>
      s.weight + bodyKg * _bodyFraction(s.exerciseId);

  /// Sets the step for the current unit and remembers it.
  Future<void> setWeightStep(double value) async {
    if (value <= 0 || value == weightStep) return;
    _steps[unit] = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('step_${unit.name}', value);
    } catch (_) {}
  }
  double toDisplay(double kg) => kg * unit.perKg;

  /// Typed value (in the current unit) -> kilograms for storage.
  double fromDisplay(double shown) =>
      double.parse((shown / unit.perKg).toStringAsFixed(4));

  String fmtWeight(double kg) => formatWeight(toDisplay(kg));
  String fmtVolume(double kg) => formatVolume(toDisplay(kg));

  Future<void> setUnit(WeightUnit u) async {
    if (u == unit) return;
    unit = u;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('weight_unit', u.name);
    } catch (_) {
      // Preference just won't persist; the app still works.
    }
  }

  /// The workout currently being logged on the Workout tab.
  int? activeWorkoutId;

  /// A workout that was left unfinished when the app last closed. It only
  /// becomes active if the user taps Resume on the home menu.
  int? unfinishedWorkoutId;

  static const _activeKey = 'active_workout_id';

  /// Remembers (or clears, with null) which workout is in progress, so an
  /// app restart can tell "finished" from "still going".
  Future<void> _saveActiveId(int? id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (id == null) {
        await prefs.remove(_activeKey);
      } else {
        await prefs.setInt(_activeKey, id);
      }
    } catch (_) {
      // Worst case the unfinished prompt doesn't appear; the app still works.
    }
  }

  /// Makes the unfinished workout the active one (home menu "Resume").
  void resumeUnfinished() {
    activeWorkoutId = unfinishedWorkoutId;
    unfinishedWorkoutId = null;
    notifyListeners();
  }

  /// Deletes the unfinished workout (home menu "Discard").
  Future<void> discardUnfinished() async {
    final id = unfinishedWorkoutId;
    if (id == null) return;
    await deleteWorkout(id);
  }

  // ------------------------------------------------------------------- setup

  Future<void> init() async {
    try {
      try {
        final prefs = await SharedPreferences.getInstance();
        unit = prefs.getString('weight_unit') == 'kg'
            ? WeightUnit.kg
            : WeightUnit.lb;
        for (final u in WeightUnit.values) {
          final saved = prefs.getDouble('step_${u.name}');
          if (saved != null && saved > 0) _steps[u] = saved;
        }
        _bodyEstimateKg = prefs.getDouble(_estimateKey) ?? 0;
        _bodyAsked = prefs.getBool(_askedKey) ?? false;
        await prefs.remove('body_kg'); // replaced by the body weight log
      } catch (_) {}
      await _reloadAll();
      // A workout id saved in prefs means the app closed mid-workout. Offer
      // to resume it rather than resuming automatically.
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getInt(_activeKey);
        if (saved != null && workouts.any((w) => w.id == saved)) {
          unfinishedWorkoutId = saved;
        } else if (saved != null) {
          await prefs.remove(_activeKey); // stale id, workout is gone
        }
      } catch (_) {}
    } catch (e) {
      initError = '$e';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _reloadAll() async {
    exercises = await _repo.getExercises();
    templates = await _repo.getTemplates();
    // Loaded before the workouts: their volume depends on body weight.
    bodyWeights = await _repo.getBodyWeights();
    await _refreshWorkouts();
    records = await _repo.personalRecords(bodyKg:bodyKg);
  }

  /// Totals for a workout's completed sets; warm-ups are left out.
  WorkoutSummary _summarize(List<SetLog> all) {
    final sets = all.where((s) => !s.isWarmup).toList();
    return WorkoutSummary(
      exerciseCount: sets.map((s) => s.exerciseId).toSet().length,
      setCount: sets.length,
      volume: sets.fold<double>(
        0,
            (sum, s) => sum + effectiveWeight(s) * s.reps,
      ),
    );
  }

  Future<void> _refreshWorkouts() async {
    workouts = await _repo.getWorkouts();
    summaries.clear();
    for (final w in workouts) {
      summaries[w.id!] = _summarize(
        await _repo.getSetsForWorkout(w.id!, onlyCompleted: true),
      );
    }
  }

  // ------------------------------------------------------------- body weight

  /// Logs a weight, typed in the display unit, dated now.
  Future<void> addBodyWeight(double shown) async {
    if (shown <= 0) return;
    await _repo.addBodyWeight(
      BodyWeight(date: DateTime.now(), weightKg: fromDisplay(shown)),
    );
    await _afterBodyChange();
  }

  /// Saves an edited log entry.
  Future<void> updateBodyWeight(BodyWeight entry) async {
    await _repo.updateBodyWeight(entry);
    await _afterBodyChange();
  }

  /// Deletes a log entry.
  Future<void> deleteBodyWeight(int id) async {
    await _repo.deleteBodyWeight(id);
    await _afterBodyChange();
  }

  /// Records the answer to the one-time estimate question. [shown] is in the
  /// display unit; null means the user skipped it.
  Future<void> answerBodyEstimate(double? shown) async {
    _bodyAsked = true;
    if (shown != null && shown > 0) _bodyEstimateKg = fromDisplay(shown);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_askedKey, true);
      await prefs.setDouble(_estimateKey, _bodyEstimateKg);
    } catch (_) {}
    await _afterBodyChange();
  }

  /// Reloads the log and recomputes everything that uses body weight.
  Future<void> _afterBodyChange() async {
    bodyWeights = await _repo.getBodyWeights();
    await _refreshWorkouts();
    records = await _repo.personalRecords(bodyKg: bodyKg);
    await loadMetrics(); // notifies listeners
  }

  // ---------------------------------------------------------------- workouts

  Future<int> startWorkout(String split) async {
    final id = await _repo.createWorkout(
      Workout(date: DateTime.now(), splitName: split),
    );
    activeWorkoutId = id;
    unfinishedWorkoutId = null;
    await _saveActiveId(id);
    await _refreshWorkouts();
    notifyListeners();
    return id;
  }

  /// Ends the active workout. An empty workout is discarded.
  Future<void> finishWorkout() async {
    final id = activeWorkoutId;
    if (id == null) return;
    await _repo.deleteIncompleteSets(id);
    final sets = await _repo.getSetsForWorkout(id);
    if (sets.isEmpty) {
      await _repo.deleteWorkout(id);
    } else {
      // Stamp the end time; it gives the workout its duration.
      final w = await _repo.getWorkout(id);
      if (w != null) {
        await _repo.updateWorkout(w.copyWith(endedAt: DateTime.now()));
      }
    }
    activeWorkoutId = null;
    await _saveActiveId(null);
    await _refreshWorkouts();
    records = await _repo.personalRecords(bodyKg:bodyKg);
    notifyListeners();
  }

  Future<Workout?> getWorkout(int id) => _repo.getWorkout(id);

  Future<void> updateWorkout(Workout w) async {
    await _repo.updateWorkout(w);
    await _refreshWorkouts();
    notifyListeners();
  }

  Future<void> deleteWorkout(int id) async {
    // Remove from the in-memory list first so a swiped Dismissible leaves the
    // tree in the same frame.
    workouts = workouts.where((w) => w.id != id).toList();
    summaries.remove(id);
    if (activeWorkoutId == id) activeWorkoutId = null;
    if (unfinishedWorkoutId == id) unfinishedWorkoutId = null;
    if (activeWorkoutId == null) await _saveActiveId(null);
    notifyListeners();
    await _repo.deleteWorkout(id);
    records = await _repo.personalRecords(bodyKg:bodyKg);
    notifyListeners();
  }

  // -------------------------------------------------------------------- sets

  Future<List<SetLog>> setsFor(int workoutId) =>
      _repo.getSetsForWorkout(workoutId);

  Future<List<SetLog>> lastSession(int exerciseId, {int? excludeWorkoutId}) =>
      _repo.lastSessionSets(exerciseId, excludeWorkoutId: excludeWorkoutId);

  Future<void> addSet({
    required int workoutId,
    required int exerciseId,
    required int reps,
    required double weight,
    int? rir,
    bool isWarmup = false,
  }) async {
    await _repo.addSet(
      workoutId: workoutId,
      exerciseId: exerciseId,
      reps: reps,
      weight: weight,
      rir: rir,
      isWarmup: isWarmup,
    );
    await _afterSetChange(workoutId);
  }

  Future<void> updateSet(SetLog s) async {
    await _repo.updateSet(s);
    await _afterSetChange(s.workoutId);
  }

  Future<void> deleteSet(SetLog s) async {
    await _repo.deleteSet(s.id!);
    await _afterSetChange(s.workoutId);
  }

  Future<void> restoreSet(SetLog s) async {
    await _repo.restoreSet(s);
    await _afterSetChange(s.workoutId);
  }

  /// Swaps the unticked sets of one exercise for another in a live workout.
  Future<void> swapPlannedSets({
    required int workoutId,
    required int fromId,
    required int toId,
  }) async {
    final last = await lastSession(toId, excludeWorkoutId: workoutId);
    await _repo.swapPlannedSets(
      workoutId: workoutId,
      fromId: fromId,
      toId: toId,
      lastWeights: [for (final s in last) s.weight],
    );
    await _afterSetChange(workoutId);
  }

  Future<void> _afterSetChange(int workoutId) async {
    summaries[workoutId] = _summarize(
      await _repo.getSetsForWorkout(workoutId, onlyCompleted: true),
    );
    records = await _repo.personalRecords(bodyKg:bodyKg);
    notifyListeners();
  }

  // --------------------------------------------------------------- exercises

  /// Returns the created exercise, or null if the name already exists.
  Future<Exercise?> addExercise(
      String name,
      String split, {
        int repMin = 8,
        int repMax = 12,
        bool bodyweight = false,
      }) async {
    try {
      final e = Exercise(
        name: name.trim(),
        defaultSplit: split,
        repMin: repMin,
        repMax: repMax,
        bodyweight: bodyweight,
      );
      final id = await _repo.addExercise(e);
      exercises = await _repo.getExercises();
      notifyListeners();
      return e.copyWith(id: id);
    } on DatabaseException {
      return null;
    }
  }

  /// Returns false if the new name collides with another exercise.
  Future<bool> updateExercise(Exercise e) async {
    try {
      await _repo.updateExercise(e);
    } on DatabaseException {
      return false;
    }
    exercises = await _repo.getExercises();
    records = await _repo.personalRecords(bodyKg:bodyKg);
    notifyListeners();
    return true;
  }

  /// Saves an exercise's muscle tags, equipment and body-weight fraction,
  /// then refreshes everything that depends on them (the body-weight fraction
  /// changes volume, records and e1RM).
  Future<void> setExerciseProfile(
      Exercise e, {
        required Equipment equipment,
        required double bwFactor,
        required List<Muscle> primary,
        required List<Muscle> secondary,
      }) async {
    await _repo.setExerciseProfile(
      e.id!,
      equipment: equipment,
      bwFactor: bwFactor,
      primary: primary,
      secondary: secondary,
    );
    exercises = await _repo.getExercises();
    await _refreshWorkouts();
    records = await _repo.personalRecords(bodyKg: bodyKg);
    await loadMetrics(); // notifies listeners
  }

  /// Returns false if the exercise has logged sets.
  Future<bool> deleteExercise(int id) async {
    final ok = await _repo.deleteExercise(id);
    if (ok) {
      exercises = exercises.where((e) => e.id != id).toList();
      notifyListeners();
    }
    return ok;
  }

  // --------------------------------------------------------------- templates

  /// Starts a workout from a template. Its sets arrive as PLANNED sets
  /// (completed = 0). Returns the new workout id and makes it the active one.
  Future<int> startWorkoutFromTemplate(int templateId) async {
    final sets = await _repo.getTemplateSets(templateId);
    final targets = await _templateTargets(sets);
    final id = await _repo.startWorkoutFromTemplate(
      templateId,
      targets: targets,
    );
    activeWorkoutId = id;
    unfinishedWorkoutId = null;
    await _saveActiveId(id);
    await _refreshWorkouts();
    notifyListeners();
    return id;
  }

  /// Working-set targets for a template's sets: each exercise's suggestion
  /// from its last normal session (see [templateTargets]). Warm-ups and
  /// exercises with no history are left out, so they keep template values.
  Future<Map<(int, int), SuggestedSet>> _templateTargets(
      List<TemplateSet> sets, {
        int? excludeWorkoutId,
      }) async {
    final lastByExercise = <int, List<SetLog>>{};
    for (final s in sets) {
      if (s.isWarmup || lastByExercise.containsKey(s.exerciseId)) continue;
      lastByExercise[s.exerciseId] =
      await lastSession(s.exerciseId, excludeWorkoutId: excludeWorkoutId);
    }
    return templateTargets(
      sets: sets,
      lastByExercise: lastByExercise,
      exercises: {for (final e in exercises) if (e.id != null) e.id!: e},
      stepKg: fromDisplay(weightStep),
    );
  }

  /// Turns the deload switch of a template workout on or off. Its unticked
  /// working sets are re-targeted: the template's own values when on, the
  /// suggestions when off. Ticked sets are never touched.
  Future<void> setDeload(int workoutId, bool on) async {
    final w = await _repo.getWorkout(workoutId);
    if (w == null || w.isDeload == on) return;
    await _repo.setWorkoutDeload(workoutId, on);
    final templateId = w.templateId;
    if (templateId != null) {
      final sets = await _repo.getTemplateSets(templateId);
      final targets = on
          ? const <(int, int), SuggestedSet>{}
          : await _templateTargets(sets, excludeWorkoutId: workoutId);
      await _repo.applyTemplateTargets(
        workoutId: workoutId,
        templateId: templateId,
        targets: targets,
      );
    }
    await _refreshWorkouts();
    await _afterSetChange(workoutId);
  }

  /// Deletes a template (its target sets cascade). Logged workouts are kept.
  Future<void> deleteTemplate(int id) async {
    // Update the list first so a removed row leaves the tree immediately.
    templates = templates.where((t) => t.id != id).toList();
    notifyListeners();
    await _repo.deleteTemplate(id);
  }

  /// Returns false if the name collides with another template.
  Future<bool> createTemplate(WorkoutTemplate t, List<TemplateSet> sets) async {
    try {
      await _repo.createTemplate(t, sets);
    } on DatabaseException {
      return false;
    }
    templates = await _repo.getTemplates();
    notifyListeners();
    return true;
  }

  /// Returns false if the new name collides with another template.
  Future<bool> updateTemplate(WorkoutTemplate t, List<TemplateSet> sets) async {
    try {
      await _repo.updateTemplate(t, sets);
    } on DatabaseException {
      return false;
    }
    templates = await _repo.getTemplates();
    notifyListeners();
    return true;
  }

  /// Copies a past workout's sets into a new template named [name].
  /// Returns false if the name is already used.
  Future<bool> saveWorkoutAsTemplate(int workoutId, String name) async {
    try {
      await _repo.createTemplateFromWorkout(workoutId, name);
    } on DatabaseException {
      return false;
    }
    templates = await _repo.getTemplates();
    notifyListeners();
    return true;
  }

  /// Target sets of one template, for the editor.
  Future<List<TemplateSet>> templateSetsFor(int templateId) =>
      _repo.getTemplateSets(templateId);

  // ----------------------------------------------------------------- metrics

  /// Selected dashboard period, the raw completed sets (for the Data view)
  /// and the KPIs computed from them.
  MetricsPeriod metricsPeriod = MetricsPeriod.d30;
  List<MetricSet> metricSets = [];

  /// Start and end time of every workout with a completed set. Feeds the
  /// session length and weekday charts. Not filtered by period; the cards do that.
  List<SessionTiming> sessionTimings = [];
  Metrics? metrics;

  /// Reloads all completed sets and recomputes the KPIs. The dashboard calls
  /// this when it opens; metrics are not refreshed after every set edit.
  Future<void> loadMetrics() async {
    metricSets = await _repo.metricSets(bodyKg: bodyKg);
    sessionTimings = await _repo.workoutTimings();
    metrics = computeMetrics(metricSets, metricsPeriod);
    notifyListeners();
  }

  /// Switches the period and recomputes from the sets already loaded.
  void setMetricsPeriod(MetricsPeriod period) {
    metricsPeriod = period;
    metrics = computeMetrics(metricSets, period);
    notifyListeners();
  }

  // ----------------------------------------------------------------- records

  Future<List<VolumePoint>> volumeHistory(int exerciseId) =>
      _repo.volumeHistory(exerciseId, bodyKg: bodyKg);

  // ---------------------------------------------------------- backup/restore

  Future<String> exportJson() async =>
      const JsonEncoder.withIndent('  ').convert(await _repo.exportData());

  /// Replaces all data with the backup. Returns false for invalid input.
  Future<bool> importJson(String text) async {
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map ||
          decoded['exercises'] is! List ||
          decoded['workouts'] is! List ||
          decoded['sets'] is! List) {
        return false;
      }
      await _repo.importData(Map<String, Object?>.from(decoded));
      activeWorkoutId = null;
      unfinishedWorkoutId = null;
      await _saveActiveId(null);
      await _reloadAll();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }
}