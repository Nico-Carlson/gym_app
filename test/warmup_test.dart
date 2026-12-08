// test/warmup_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/metrics.dart';

void main() {
  test('warm-up sets are ignored by the metrics engine', () {
    final now = DateTime(2026, 12, 7, 12);
    MetricSet set(double weight, {bool warmup = false}) => MetricSet(
      workoutId: 1,
      date: now,
      split: 'Push',
      exerciseId: 1,
      exerciseName: 'Bench Press',
      setNumber: 1,
      reps: 5,
      weight: weight,
      isWarmup: warmup,
    );

    final m = computeMetrics(
      [set(40, warmup: true), set(100)],
      MetricsPeriod.d30,
      now: now,
    );

    expect(m.current.sets, 1);
    expect(m.current.volume, 500);
  });
}
