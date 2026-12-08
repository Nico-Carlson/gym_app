// lib/alternatives.dart
import 'models/exercise.dart';
import 'muscles.dart';

/// Ranks exercises that could replace another one, and picks the weights for
/// the swapped sets. Pure Dart, so it can be unit tested.

/// How much an exercise works each muscle: 1.0 primary, 0.5 secondary (the
/// same weighting the DEVLOG sets for weekly muscle sets).
Map<Muscle, double> _muscleWeights(Exercise e) => {
  for (final m in e.secondaryMuscles) m: 0.5,
  for (final m in e.primaryMuscles) m: 1.0,
};

/// Weighted overlap of two exercises' muscles, from 0 (nothing shared) to 1
/// (identical): the sum of the smaller weights over the sum of the larger.
double muscleOverlap(Exercise a, Exercise b) {
  final x = _muscleWeights(a);
  final y = _muscleWeights(b);
  var shared = 0.0;
  var total = 0.0;
  for (final m in {...x.keys, ...y.keys}) {
    final first = x[m] ?? 0;
    final second = y[m] ?? 0;
    shared += first < second ? first : second;
    total += first > second ? first : second;
  }
  return total == 0 ? 0 : shared / total;
}

/// Exercises from [all] that share a primary muscle with [original]. Ones in
/// [loggedIds] (done before) come first, then by overlap, then by name.
List<Exercise> rankAlternatives(
    Exercise original,
    List<Exercise> all, {
      Set<int> loggedIds = const {},
    }) {
  final primary = original.primaryMuscles.toSet();
  final matches = [
    for (final e in all)
      if (e.id != original.id && e.primaryMuscles.any(primary.contains)) e,
  ];
  int logged(Exercise e) => loggedIds.contains(e.id) ? 0 : 1;
  matches.sort((a, b) {
    final byLogged = logged(a) - logged(b);
    if (byLogged != 0) return byLogged;
    final byOverlap = muscleOverlap(
      original,
      b,
    ).compareTo(muscleOverlap(original, a));
    if (byOverlap != 0) return byOverlap;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return matches;
}

/// Weights (kg) for sets moved to another exercise. [isWarmup] describes the
/// sets in order; [lastWeights] are the new exercise's working weights from its
/// last session. Working sets take them in order (the last one repeats).
/// Warm-ups, and everything when there is no history, get 0 = not set.
List<double> swapWeights(List<bool> isWarmup, List<double> lastWeights) {
  var working = 0;
  return [
    for (final warmup in isWarmup)
      if (warmup || lastWeights.isEmpty)
        0.0
      else
        lastWeights[(working++).clamp(0, lastWeights.length - 1)],
  ];
}