// lib/session_stats.dart
//
// Pure-Dart session timing stats (no Flutter, no SQL). Duration comes from
// workouts.ended_at, so sessions logged before schema v4 have no duration.

/// Longest length counted as a real session. Longer ones are almost always a
/// workout that was never finished, so they are left out of the stats.
const int kMaxSessionMinutes = 240;

/// One workout's start and optional end time.
typedef SessionTiming = ({int workoutId, DateTime start, DateTime? end});

/// A session with a usable duration.
typedef TimedSession = ({DateTime start, double minutes});

/// Duration in minutes, or null if the session has no usable end time.
double? sessionMinutes(SessionTiming s) {
  final end = s.end;
  if (end == null) return null;
  final mins = end.difference(s.start).inSeconds / 60.0;
  if (mins < 1 || mins > kMaxSessionMinutes) return null;
  return mins;
}

/// Sessions on or after [since] (null = all) with a usable duration, oldest
/// first.
List<TimedSession> timedSessions(
    List<SessionTiming> all, {
      DateTime? since,
    }) {
  final out = <TimedSession>[];
  for (final s in all) {
    if (since != null && s.start.isBefore(since)) continue;
    final m = sessionMinutes(s);
    if (m != null) out.add((start: s.start, minutes: m));
  }
  out.sort((a, b) => a.start.compareTo(b.start));
  return out;
}

/// Median of [values]; 0 for an empty list.
double median(List<double> values) {
  if (values.isEmpty) return 0;
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// Workouts per weekday on or after [since] (null = all). Index 0 is Monday.
/// Counts every workout, including ones with no end time.
List<int> sessionsByWeekday(
    List<SessionTiming> all, {
      DateTime? since,
    }) {
  final counts = List<int>.filled(7, 0);
  for (final s in all) {
    if (since != null && s.start.isBefore(since)) continue;
    counts[s.start.weekday - 1]++;
  }
  return counts;
}