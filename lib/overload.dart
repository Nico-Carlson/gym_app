// lib/overload.dart
import 'models/exercise.dart';
import 'models/set_log.dart';
import 'models/workout_template.dart';

/// One suggested set: weight in kilograms (storage unit) and target reps.
typedef SuggestedSet = ({double weightKg, int reps});

/// What to aim for next session on one exercise.
class OverloadSuggestion {
  const OverloadSuggestion({required this.addWeight, required this.sets});

  /// True when every set hit the top of the rep range, so the load goes up
  /// and reps restart at the bottom of the range.
  final bool addWeight;

  /// One target per set of the previous session, in order.
  final List<SuggestedSet> sets;
}

/// Double progression. Looks at the completed sets of the last session:
/// - every set reached [Exercise.repMax] -> add one weight step
///   ([stepKg]) and restart at [Exercise.repMin];
/// - otherwise -> same weights, one more rep per set, capped at repMax.
///
/// Returns null when there is no previous session to build on.
OverloadSuggestion? suggestNext(
    List<SetLog> lastSession,
    Exercise exercise, {
      required double stepKg,
    }) {
  final done = lastSession.where((s) => s.completed).toList();
  if (done.isEmpty) return null;

  final allAtTop = done.every((s) => s.reps >= exercise.repMax);
  if (allAtTop) {
    return OverloadSuggestion(
      addWeight: true,
      sets: [
        for (final s in done)
          (weightKg: s.weight + stepKg, reps: exercise.repMin),
      ],
    );
  }
  return OverloadSuggestion(
    addWeight: false,
    sets: [
      for (final s in done)
        (
        weightKg: s.weight,
        reps: s.reps >= exercise.repMax ? exercise.repMax : s.reps + 1,
        ),
    ],
  );
}

/// Targets for the working sets of a template workout, keyed by
/// (exerciseId, setNumber).
///
/// Each exercise's template sets are matched in order against its suggestion
/// from [lastByExercise] (its last normal session). A template with fewer
/// sets than the suggestion uses the first ones; extra template sets repeat
/// the last suggested set. Warm-ups, exercises with no history and exercises
/// missing from [exercises] get no entry, so they keep the template's values.
Map<(int, int), SuggestedSet> templateTargets({
  required List<TemplateSet> sets,
  required Map<int, List<SetLog>> lastByExercise,
  required Map<int, Exercise> exercises,
  required double stepKg,
}) {
  final result = <(int, int), SuggestedSet>{};
  final seen = <int, int>{}; // working sets already matched, per exercise
  for (final s in sets) {
    if (s.isWarmup) continue;
    final index = seen[s.exerciseId] ?? 0;
    seen[s.exerciseId] = index + 1;
    final ex = exercises[s.exerciseId];
    final last = lastByExercise[s.exerciseId];
    if (ex == null || last == null) continue;
    final suggestion = suggestNext(last, ex, stepKg: stepKg);
    if (suggestion == null || suggestion.sets.isEmpty) continue;
    final i =
    index < suggestion.sets.length ? index : suggestion.sets.length - 1;
    result[(s.exerciseId, s.setNumber)] = suggestion.sets[i];
  }
  return result;
}