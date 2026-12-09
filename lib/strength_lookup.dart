// lib/strength_lookup.dart
import 'strength_standards.dart';

/// App exercise name -> FitnessVolt lift slugs. Null = no table for that source.
/// Bodyweight lifts (Pull-Up, Chin-Up, Dips) are left out until we confirm
/// whether FitnessVolt's tables use added load or total load.
const Map<String, ({String? gym, String? verified})> kStandardLifts = {
  'Bench Press': (gym: 'bench_press', verified: 'bench-press'),
  'Squat': (gym: 'back_squat', verified: 'squat'),
  'Deadlift': (gym: 'deadlift', verified: 'deadlift'),
  'Front Squat': (gym: 'front_squat', verified: null),
  'Incline Barbell Press': (gym: 'incline_bench_press', verified: null),
  'Overhead Press': (gym: 'overhead_press', verified: null),
  'Sumo Deadlift': (gym: 'sumo_deadlift', verified: null),
};

/// A lifter's percentile against one table, with the context to show it.
class StandardResult {
  const StandardResult({
    required this.percentile,
    required this.classLabel,
    required this.sampleSize,
    required this.source,
  });

  /// 10 to 99, interpolated between the table's percentile points.
  /// Below p10 is reported as 10 and above p99 as 99.
  final double percentile;

  /// Weight class the lifter was compared with, e.g. "84 kg".
  final String classLabel;

  final int sampleSize;

  /// "gym" or "verified".
  final String source;
}

/// Finds the lifter's percentile in [source] ("gym" or "verified").
///
/// Returns null when there is no table, the sex is not chosen, or the
/// bodyweight is unknown. Bodyweight is never guessed.
StandardResult? standardFor({
  required String source,
  required String lift,
  required String? sex,
  required double bodyKg,
  required double liftKg,
}) {
  if (sex == null || bodyKg <= 0 || liftKg <= 0) return null;
  final rows = kStandards['$source:$lift:$sex'];
  if (rows == null || rows.isEmpty) return null;

  // Pick the first class whose limit covers the bodyweight. Open-ended
  // classes ("84+ kg") only apply above every closed class.
  StandardRow? row;
  for (final r in rows) {
    if (!r.openEnded && bodyKg <= r.limitKg) {
      row = r;
      break;
    }
  }
  row ??= rows.where((r) => r.openEnded).firstOrNull ?? rows.last;

  final pcts = kStandardPercentiles;
  final vals = row.percentilesKg;
  double pct;
  if (liftKg <= vals.first) {
    pct = pcts.first.toDouble();
  } else if (liftKg >= vals.last) {
    pct = pcts.last.toDouble();
  } else {
    pct = pcts.last.toDouble();
    for (var i = 1; i < vals.length; i++) {
      if (liftKg <= vals[i]) {
        final t = (liftKg - vals[i - 1]) / (vals[i] - vals[i - 1]);
        pct = pcts[i - 1] + t * (pcts[i] - pcts[i - 1]);
        break;
      }
    }
  }

  return StandardResult(
    percentile: pct,
    classLabel: row.label,
    sampleSize: row.sampleSize,
    source: source,
  );
}