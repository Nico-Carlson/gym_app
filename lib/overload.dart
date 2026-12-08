// lib/overload.dart
import 'models/exercise.dart';
import 'models/set_log.dart';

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
