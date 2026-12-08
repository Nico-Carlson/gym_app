// lib/metrics.dart
//
// Pure-Dart metrics engine (no Flutter, no SQL). The repository loads every
// completed set once as a flat list of [MetricSet]; [computeMetrics] turns
// that list into every KPI the dashboard shows. Keeping the maths out of SQL
// means it is easy to unit test and cannot hide SQL typos.
import 'dart:math' as math;

// ---------------------------------------------------------------- constants
// Tunable thresholds (see the KPI spec in DEVLOG.md).

/// Churn status: days since the last session.
const int kActiveMaxDays = 4; // 0-4 days: Active
const int kAtRiskMaxDays = 9; // 5-9 days: At risk, 10+ days: Lapsed

/// Lift status: latest session's best e1RM vs the average of the sessions
/// before it (last [kLiftHistorySessions] sessions considered).
const double kProgressingChange = 0.01; // +1% or more: progressing
const double kRegressingChange = -0.03; // -3% or worse: regressing
const int kLiftHistorySessions = 4;

/// A set at or below this many reps in reserve counts as a "hard" set.
const int kHardRirMax = 3;

/// How many weeks the weekly volume chart covers.
const int kWeeklyVolumeWeeks = 12;

// -------------------------------------------------------------------- enums

/// Dashboard period selector. [days] is null for "All".
enum MetricsPeriod {
  d7(7, '7d'),
  d30(30, '30d'),
  d90(90, '90d'),
  y1(365, '1y'),
  all(null, 'All');

  const MetricsPeriod(this.days, this.label);
  final int? days;
  final String label;
}

/// CRM churn-risk status of the lifter.
enum ChurnStatus { active, atRisk, lapsed, none }

/// CRM churn-risk status of one lift ("building" = too little history).
enum LiftStatus { progressing, stalled, regressing, building }

typedef E1rmPoint = ({DateTime date, double e1rm});
typedef WeekVolume = ({DateTime weekStart, double volume});

// --------------------------------------------------------------- input rows

/// One completed set joined with its workout and exercise. Weight is in
/// kilograms (storage unit); convert for display in the provider.
class MetricSet {
  const MetricSet({
    required this.workoutId,
    required this.date,
    required this.split,
    required this.exerciseId,
    required this.exerciseName,
    required this.setNumber,
    required this.reps,
    required this.weight,
    this.rir,
    this.isWarmup = false,
  });

  final int workoutId;
  final DateTime date;
  final String split;
  final int exerciseId;
  final String exerciseName;
  final int setNumber;
  final int reps;
  final double weight;

  /// Reps in reserve; null = not logged.
  final int? rir;

  /// Warm-up sets are listed in the Data view but excluded from all KPIs.
  final bool isWarmup;

  double get volume => weight * reps;

  /// Epley estimated one-rep max.
  double get estimated1RM => reps <= 1 ? weight : weight * (1 + reps / 30.0);

  /// Builds a row from the repository's joined query.
  factory MetricSet.fromMap(Map<String, Object?> m) => MetricSet(
    workoutId: m['workout_id'] as int,
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    split: m['split_name'] as String,
    exerciseId: m['exercise_id'] as int,
    exerciseName: m['exercise_name'] as String,
    setNumber: m['set_number'] as int,
    reps: m['reps'] as int,
    weight: (m['weight'] as num).toDouble(),
    rir: m['rir'] as int?,
    isWarmup: ((m['is_warmup'] as int?) ?? 0) == 1,
  );
}

// ------------------------------------------------------------ result types

/// Totals for one time window.
class PeriodStats {
  const PeriodStats({
    required this.sessions,
    required this.sets,
    required this.reps,
    required this.volume,
    required this.prs,
  });

  final int sessions;
  final int sets;
  final int reps;

  /// Weight x reps, in kilograms.
  final double volume;

  /// Personal records set in the window.
  final int prs;

  double get avgSessionVolume => sessions == 0 ? 0 : volume / sessions;
}

/// One lift's performance summary.
class LiftSummary {
  const LiftSummary({
    required this.exerciseId,
    required this.name,
    required this.bestE1rm,
    required this.prevBestE1rm,
    required this.status,
    required this.series,
  });

  final int exerciseId;
  final String name;

  /// Best estimated 1RM inside the selected period (kg).
  final double bestE1rm;

  /// Best e1RM in the previous period of equal length; null for "All" or
  /// when the lift was not trained then.
  final double? prevBestE1rm;
  final LiftStatus status;

  /// Best e1RM of every session, oldest first (full history, for line charts).
  final List<E1rmPoint> series;

  /// Change vs the previous period (kg), or null when unknown.
  double? get trend => prevBestE1rm == null ? null : bestE1rm - prevBestE1rm!;
}

/// Share of volume and sessions for one split.
class SplitStat {
  const SplitStat({
    required this.split,
    required this.volume,
    required this.sessions,
  });

  final String split;
  final double volume;
  final int sessions;
}

/// Volume and frequency of one exercise inside the period.
class ExerciseStat {
  const ExerciseStat({
    required this.exerciseId,
    required this.name,
    required this.volume,
    required this.sessions,
  });

  final int exerciseId;
  final String name;
  final double volume;
  final int sessions;
}

/// Everything the dashboard needs for one period.
class Metrics {
  const Metrics({
    required this.period,
    required this.current,
    required this.previous,
    required this.lifetime,
    required this.weeklyConsistency,
    required this.retention,
    required this.activeWeeks,
    required this.totalWeeks,
    required this.currentStreak,
    required this.longestStreak,
    required this.daysSinceLast,
    required this.churn,
    required this.lifts,
    required this.splits,
    required this.topExercises,
    required this.loadUps,
    required this.repUps,
    required this.noProgress,
    required this.rirLoggedSets,
    required this.rirHardSets,
    required this.weeklyVolume,
    required this.dailyVolume,
  });

  final MetricsPeriod period;

  /// Totals inside the period, the previous period of equal length (null for
  /// "All") and over all time.
  final PeriodStats current;
  final PeriodStats? previous;
  final PeriodStats lifetime;

  /// Engagement: average sessions per week in the period. Compare it with
  /// `SettingsProvider.weeklyTarget`.
  final double weeklyConsistency;

  /// Retention: share (0-1) of weeks in the period with at least one session.
  final double retention;
  final int activeWeeks;
  final int totalWeeks;

  /// Consecutive Monday-start weeks with a session (all-time, not period
  /// based). The current streak stays alive through the end of the following
  /// week.
  final int currentStreak;
  final int longestStreak;

  /// Churn risk: whole days since the last session (null = never trained).
  final int? daysSinceLast;
  final ChurnStatus churn;

  /// Lifts trained in the period, best e1RM first. The "top 5" card is
  /// `lifts.take(5)`.
  final List<LiftSummary> lifts;

  /// Split balance, largest volume first.
  final List<SplitStat> splits;

  /// Up to 10 exercises, largest volume first (re-sort by `sessions` for
  /// "most frequent").
  final List<ExerciseStat> topExercises;

  /// Progression type per exercise-session in the period, versus that
  /// exercise's previous session: heavier top weight, more reps at the same or
  /// a heavier weight, or neither.
  final int loadUps;
  final int repUps;
  final int noProgress;

  /// Sets in the period with RIR logged, and how many of them were at or
  /// below [kHardRirMax].
  final int rirLoggedSets;
  final int rirHardSets;

  /// Volume (kg) of each of the last [kWeeklyVolumeWeeks] weeks, oldest first.
  /// Independent of the selected period.
  final List<WeekVolume> weeklyVolume;

  /// Volume (kg) per calendar day (midnight keys), for the calendar heatmap.
  final Map<DateTime, double> dailyVolume;

  /// Share (0-1) of RIR-logged sets at 0-[kHardRirMax] RIR; null if none.
  double? get hardRirShare =>
      rirLoggedSets == 0 ? null : rirHardSets / rirLoggedSets;

  int _count(LiftStatus s) => lifts.where((l) => l.status == s).length;
  int get liftsProgressing => _count(LiftStatus.progressing);
  int get liftsStalled => _count(LiftStatus.stalled);
  int get liftsRegressing => _count(LiftStatus.regressing);
}

// ------------------------------------------------------------------ helpers

/// Local midnight of [d].
DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Monday (local midnight) of the week containing [d].
DateTime weekStart(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Whole calendar days from [a] to [b] (DST safe).
int _daysBetween(DateTime a, DateTime b) =>
    (_day(b).difference(_day(a)).inHours / 24).round();

/// One session's numbers for one exercise.
class _ExSession {
  const _ExSession(this.date, this.best1rm, this.maxWeight, this.totalReps);
  final DateTime date;
  final double best1rm;
  final double maxWeight;
  final int totalReps;
}

// ------------------------------------------------------------------- engine

/// Computes every KPI for [period] from [all] (completed sets, ordered by
/// workout date then id, as the repository returns them). [now] is injectable
/// for tests. Warm-up sets are ignored.
Metrics computeMetrics(
    List<MetricSet> input,
    MetricsPeriod period, {
      DateTime? now,
    }) {
  final all = input.where((s) => !s.isWarmup).toList();
  final n = now ?? DateTime.now();
  final days = period.days;
  final start = days == null ? null : n.subtract(Duration(days: days));
  final prevStart = days == null ? null : n.subtract(Duration(days: days * 2));

  bool inCur(DateTime d) =>
      start == null || (!d.isBefore(start) && !d.isAfter(n));
  bool inPrev(DateTime d) =>
      start != null && !d.isBefore(prevStart!) && d.isBefore(start);

  // Group sets by workout (insertion order = chronological).
  final byWorkout = <int, List<MetricSet>>{};
  final sessionDates = <int, DateTime>{};
  for (final s in all) {
    byWorkout.putIfAbsent(s.workoutId, () => []).add(s);
    sessionDates[s.workoutId] = s.date;
  }

  // ---- personal records: a workout's best e1RM for an exercise that beats
  // every EARLIER workout. A lift's first session sets the baseline only.
  final bestBefore = <int, double>{};
  final prSets = <MetricSet>[];
  for (final sets in byWorkout.values) {
    final top = <int, MetricSet>{};
    for (final s in sets) {
      final t = top[s.exerciseId];
      if (t == null || s.estimated1RM > t.estimated1RM) top[s.exerciseId] = s;
    }
    for (final e in top.entries) {
      final before = bestBefore[e.key];
      final v = e.value.estimated1RM;
      if (before != null && v > before + 1e-9) prSets.add(e.value);
      if (before == null || v > before) bestBefore[e.key] = v;
    }
  }

  // ---- totals per window
  PeriodStats stats(bool Function(DateTime) inRange) {
    var sets = 0;
    var reps = 0;
    var volume = 0.0;
    final workouts = <int>{};
    for (final s in all) {
      if (!inRange(s.date)) continue;
      sets++;
      reps += s.reps;
      volume += s.volume;
      workouts.add(s.workoutId);
    }
    return PeriodStats(
      sessions: workouts.length,
      sets: sets,
      reps: reps,
      volume: volume,
      prs: prSets.where((s) => inRange(s.date)).length,
    );
  }

  final current = stats(inCur);
  final previous = days == null ? null : stats(inPrev);
  final lifetime = stats((_) => true);

  // ---- engagement and retention
  final allWeeks = {for (final d in sessionDates.values) weekStart(d)};
  final curSessions = sessionDates.values.where(inCur).toList();
  final curWeeks = {for (final d in curSessions) weekStart(d)};

  int totalWeeks;
  if (days != null) {
    totalWeeks = math.max(1, (days / 7).ceil());
  } else if (allWeeks.isEmpty) {
    totalWeeks = 1;
  } else {
    final first = allWeeks.reduce((a, b) => a.isBefore(b) ? a : b);
    totalWeeks = (_daysBetween(first, weekStart(n)) / 7).round() + 1;
  }
  final activeWeeks = math.min(curWeeks.length, totalWeeks);
  final retention = activeWeeks / totalWeeks;
  final windowWeeks = days == null ? totalWeeks.toDouble() : days / 7.0;
  final weeklyConsistency = curSessions.length / windowWeeks;

  // ---- streaks (all time)
  var currentStreak = 0;
  var w = weekStart(n);
  if (!allWeeks.contains(w)) w = DateTime(w.year, w.month, w.day - 7);
  while (allWeeks.contains(w)) {
    currentStreak++;
    w = DateTime(w.year, w.month, w.day - 7);
  }
  final sortedWeeks = allWeeks.toList()..sort();
  var longestStreak = 0;
  var run = 0;
  DateTime? prevWeek;
  for (final x in sortedWeeks) {
    run = (prevWeek != null && _daysBetween(prevWeek, x) == 7) ? run + 1 : 1;
    longestStreak = math.max(longestStreak, run);
    prevWeek = x;
  }

  // ---- churn risk
  int? daysSinceLast;
  var churn = ChurnStatus.none;
  if (sessionDates.isNotEmpty) {
    final last = sessionDates.values.reduce((a, b) => a.isAfter(b) ? a : b);
    daysSinceLast = math.max(0, _daysBetween(last, n));
    churn = daysSinceLast <= kActiveMaxDays
        ? ChurnStatus.active
        : daysSinceLast <= kAtRiskMaxDays
        ? ChurnStatus.atRisk
        : ChurnStatus.lapsed;
  }

  // ---- per-exercise session history (full history)
  final names = <int, String>{};
  final exSessions = <int, List<_ExSession>>{};
  for (final sets in byWorkout.values) {
    final perEx = <int, List<MetricSet>>{};
    for (final s in sets) {
      perEx.putIfAbsent(s.exerciseId, () => []).add(s);
      names[s.exerciseId] = s.exerciseName;
    }
    perEx.forEach((id, list) {
      exSessions
          .putIfAbsent(id, () => [])
          .add(
        _ExSession(
          list.first.date,
          list.fold<double>(0, (m, s) => math.max(m, s.estimated1RM)),
          list.fold<double>(0, (m, s) => math.max(m, s.weight)),
          list.fold<int>(0, (sum, s) => sum + s.reps),
        ),
      );
    });
  }

  // ---- progression type per exercise-session inside the period
  var loadUps = 0;
  var repUps = 0;
  var noProgress = 0;
  exSessions.forEach((id, list) {
    for (var i = 1; i < list.length; i++) {
      if (!inCur(list[i].date)) continue;
      final a = list[i - 1];
      final b = list[i];
      if (b.maxWeight > a.maxWeight + 1e-6) {
        loadUps++;
      } else if (b.maxWeight >= a.maxWeight - 1e-6 &&
          b.totalReps > a.totalReps) {
        repUps++;
      } else {
        noProgress++;
      }
    }
  });

  // ---- lifts trained in the period
  final lifts = <LiftSummary>[];
  exSessions.forEach((id, list) {
    final inWindow = list.where((x) => inCur(x.date)).toList();
    if (inWindow.isEmpty) return;
    final bestCur = inWindow.map((x) => x.best1rm).reduce(math.max);

    double? bestPrev;
    if (days != null) {
      final prevList = list.where((x) => inPrev(x.date)).toList();
      if (prevList.isNotEmpty) {
        bestPrev = prevList.map((x) => x.best1rm).reduce(math.max);
      }
    }

    // Latest session vs the average of the few before it.
    final recent = list.length > kLiftHistorySessions
        ? list.sublist(list.length - kLiftHistorySessions)
        : list;
    LiftStatus status;
    if (recent.length < 3) {
      status = LiftStatus.building;
    } else {
      final latest = recent.last.best1rm;
      final prior = recent.sublist(0, recent.length - 1);
      final avg =
          prior.fold<double>(0, (sum, x) => sum + x.best1rm) / prior.length;
      final change = avg == 0 ? 0.0 : latest / avg - 1;
      status = change >= kProgressingChange
          ? LiftStatus.progressing
          : change <= kRegressingChange
          ? LiftStatus.regressing
          : LiftStatus.stalled;
    }

    lifts.add(
      LiftSummary(
        exerciseId: id,
        name: names[id] ?? 'Exercise',
        bestE1rm: bestCur,
        prevBestE1rm: bestPrev,
        status: status,
        series: [for (final x in list) (date: x.date, e1rm: x.best1rm)],
      ),
    );
  });
  lifts.sort((a, b) => b.bestE1rm.compareTo(a.bestE1rm));

  // ---- segmentation, RIR share (period only)
  final splitVolume = <String, double>{};
  final splitSessions = <String, Set<int>>{};
  final exVolume = <int, double>{};
  final exSessionIds = <int, Set<int>>{};
  var rirLogged = 0;
  var rirHard = 0;
  for (final s in all) {
    if (!inCur(s.date)) continue;
    splitVolume.update(s.split, (v) => v + s.volume, ifAbsent: () => s.volume);
    splitSessions.putIfAbsent(s.split, () => {}).add(s.workoutId);
    exVolume.update(
      s.exerciseId,
          (v) => v + s.volume,
      ifAbsent: () => s.volume,
    );
    exSessionIds.putIfAbsent(s.exerciseId, () => {}).add(s.workoutId);
    if (s.rir != null) {
      rirLogged++;
      if (s.rir! <= kHardRirMax) rirHard++;
    }
  }
  final splits = [
    for (final e in splitVolume.entries)
      SplitStat(
        split: e.key,
        volume: e.value,
        sessions: splitSessions[e.key]!.length,
      ),
  ]..sort((a, b) => b.volume.compareTo(a.volume));
  final topExercises = [
    for (final e in exVolume.entries)
      ExerciseStat(
        exerciseId: e.key,
        name: names[e.key] ?? 'Exercise',
        volume: e.value,
        sessions: exSessionIds[e.key]!.length,
      ),
  ]..sort((a, b) => b.volume.compareTo(a.volume));

  // ---- weekly volume bars and calendar heatmap (not period based)
  final byWeek = <DateTime, double>{};
  final daily = <DateTime, double>{};
  for (final s in all) {
    byWeek.update(
      weekStart(s.date),
          (v) => v + s.volume,
      ifAbsent: () => s.volume,
    );
    daily.update(_day(s.date), (v) => v + s.volume, ifAbsent: () => s.volume);
  }
  final thisWeek = weekStart(n);
  final weeklyVolume = <WeekVolume>[
    for (var i = kWeeklyVolumeWeeks - 1; i >= 0; i--)
      (
      weekStart: DateTime(
        thisWeek.year,
        thisWeek.month,
        thisWeek.day - 7 * i,
      ),
      volume:
      byWeek[DateTime(
        thisWeek.year,
        thisWeek.month,
        thisWeek.day - 7 * i,
      )] ??
          0.0,
      ),
  ];

  return Metrics(
    period: period,
    current: current,
    previous: previous,
    lifetime: lifetime,
    weeklyConsistency: weeklyConsistency,
    retention: retention,
    activeWeeks: activeWeeks,
    totalWeeks: totalWeeks,
    currentStreak: currentStreak,
    longestStreak: longestStreak,
    daysSinceLast: daysSinceLast,
    churn: churn,
    lifts: lifts,
    splits: splits,
    topExercises: topExercises.take(10).toList(),
    loadUps: loadUps,
    repUps: repUps,
    noProgress: noProgress,
    rirLoggedSets: rirLogged,
    rirHardSets: rirHard,
    weeklyVolume: weeklyVolume,
    dailyVolume: daily,
  );
}