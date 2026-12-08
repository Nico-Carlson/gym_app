// lib/weekly_muscles.dart
//
// Pure-Dart weekly sets-per-muscle counter (no Flutter, no SQL). Primary
// muscles count 1.0 per working set, secondary muscles 0.5.
import 'metrics.dart' show MetricSet;
import 'muscles.dart';

/// A exercise's muscle tags, as the counter needs them.
typedef ExerciseMuscles = ({List<Muscle> primary, List<Muscle> secondary});

/// Where a muscle's weekly sets sit against the target band.
enum BandStatus { below, within, above }

/// Monday 00:00 of the week containing [d].
DateTime weekStartOf(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  return DateTime(day.year, day.month, day.day - (day.weekday - DateTime.monday));
}

/// Compares [sets] with the band [min]..[max] (both inclusive).
BandStatus bandStatus(double sets, int min, int max) {
  if (sets < min) return BandStatus.below;
  if (sets > max) return BandStatus.above;
  return BandStatus.within;
}

/// Weighted working sets per muscle in the Monday-start week containing
/// [now]. Warm-ups and sets of exercises without muscle tags are skipped.
Map<Muscle, double> weeklyMuscleSets({
  required List<MetricSet> sets,
  required Map<int, ExerciseMuscles> muscles,
  required DateTime now,
}) {
  final start = weekStartOf(now);
  final end = DateTime(start.year, start.month, start.day + 7);
  final out = <Muscle, double>{};
  for (final s in sets) {
    if (s.isWarmup) continue;
    if (s.date.isBefore(start) || !s.date.isBefore(end)) continue;
    final m = muscles[s.exerciseId];
    if (m == null) continue;
    for (final x in m.primary) {
      out.update(x, (v) => v + 1, ifAbsent: () => 1);
    }
    for (final x in m.secondary) {
      out.update(x, (v) => v + 0.5, ifAbsent: () => 0.5);
    }
  }
  return out;
}