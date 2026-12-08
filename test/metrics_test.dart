// test/metrics_test.dart
//
// Run with: flutter test test/metrics_test.dart
// Fixed "now" = Tue 2026-12-01 12:00, so this week starts Mon 2026-11-30.
import 'package:flutter_test/flutter_test.dart';

import 'package:gym_app/metrics.dart';

final _now = DateTime(2026, 12, 1, 12);

/// One completed bench-press set (exercise id 1) in workout [w] on [date].
MetricSet _set(int w, DateTime date, int reps, double kg, {int? rir}) =>
    MetricSet(
      workoutId: w,
      date: date,
      split: 'Push',
      exerciseId: 1,
      exerciseName: 'Bench Press',
      setNumber: 1,
      reps: reps,
      weight: kg,
      rir: rir,
    );

void main() {
  test('a later, stronger session is a PR; the first session is not', () {
    final sets = [
      _set(1, DateTime(2026, 11, 10), 5, 100),
      _set(2, DateTime(2026, 11, 20), 5, 105),
    ];
    final m = computeMetrics(sets, MetricsPeriod.d30, now: _now);
    expect(m.current.prs, 1);
    expect(m.lifetime.prs, 1);
    expect(m.current.sessions, 2);
  });

  test('a heavier set inside the very first session is not a PR', () {
    final sets = [
      _set(1, DateTime(2026, 11, 10), 5, 100),
      _set(1, DateTime(2026, 11, 10), 5, 110),
    ];
    final m = computeMetrics(sets, MetricsPeriod.all, now: _now);
    expect(m.lifetime.prs, 0);
  });

  test('streak counts consecutive Monday-start weeks', () {
    final sets = [
      _set(1, DateTime(2026, 11, 16, 18), 5, 100), // week of Nov 16
      _set(2, DateTime(2026, 11, 23, 18), 5, 100), // week of Nov 23
      _set(3, DateTime(2026, 11, 30, 9), 5, 100), // this week
    ];
    final m = computeMetrics(sets, MetricsPeriod.all, now: _now);
    expect(m.currentStreak, 3);
    expect(m.longestStreak, 3);
    expect(m.daysSinceLast, 1);
    expect(m.churn, ChurnStatus.active);
  });

  test('21 days without training is lapsed and ends the streak', () {
    final sets = [_set(1, DateTime(2026, 11, 10), 5, 100)];
    final m = computeMetrics(sets, MetricsPeriod.d90, now: _now);
    expect(m.daysSinceLast, 21);
    expect(m.churn, ChurnStatus.lapsed);
    expect(m.currentStreak, 0);
  });

  test('RIR share only counts sets with RIR logged', () {
    final sets = [
      _set(1, DateTime(2026, 11, 28), 8, 100, rir: 2),
      _set(1, DateTime(2026, 11, 28), 8, 100, rir: 5),
      _set(1, DateTime(2026, 11, 28), 8, 100), // not logged
    ];
    final m = computeMetrics(sets, MetricsPeriod.d7, now: _now);
    expect(m.rirLoggedSets, 2);
    expect(m.hardRirShare, 0.5);
  });

  test('empty data does not crash', () {
    final m = computeMetrics(const [], MetricsPeriod.all, now: _now);
    expect(m.current.sessions, 0);
    expect(m.churn, ChurnStatus.none);
    expect(m.weeklyVolume.length, kWeeklyVolumeWeeks);
  });
}
