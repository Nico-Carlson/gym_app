import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/metrics.dart';
import 'package:gym_app/muscles.dart';
import 'package:gym_app/weekly_muscles.dart';

MetricSet _set(DateTime d, int exId, {bool warm = false}) => MetricSet(
  workoutId: d.millisecondsSinceEpoch,
  date: d,
  split: 'Push',
  exerciseId: exId,
  exerciseName: 'x',
  setNumber: 1,
  reps: 8,
  weight: 50,
  isWarmup: warm,
);

void main() {
  final now = DateTime(2026, 12, 9); // Wednesday
  final muscles = <int, ExerciseMuscles>{
    1: (primary: [Muscle.chest], secondary: [Muscle.triceps]),
  };

  test('primary counts 1, secondary 0.5', () {
    final out = weeklyMuscleSets(
      sets: [_set(DateTime(2026, 12, 8), 1)],
      muscles: muscles,
      now: now,
    );
    expect(out[Muscle.chest], 1.0);
    expect(out[Muscle.triceps], 0.5);
  });

  test('warm-ups and last week are ignored', () {
    final out = weeklyMuscleSets(
      sets: [
        _set(DateTime(2026, 12, 8), 1, warm: true),
        _set(DateTime(2026, 12, 6), 1), // Sunday, previous week
      ],
      muscles: muscles,
      now: now,
    );
    expect(out, isEmpty);
  });

  test('Monday counts as the start of the week', () {
    final out = weeklyMuscleSets(
      sets: [_set(DateTime(2026, 12, 7, 6), 1)],
      muscles: muscles,
      now: DateTime(2026, 12, 7, 18),
    );
    expect(out[Muscle.chest], 1.0);
  });

  test('band boundaries are inclusive', () {
    expect(bandStatus(5, 5, 20), BandStatus.within);
    expect(bandStatus(4.5, 5, 20), BandStatus.below);
    expect(bandStatus(20.5, 5, 20), BandStatus.above);
  });
}