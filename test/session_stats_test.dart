import 'package:flutter_test/flutter_test.dart';
import 'package:gym_app/session_stats.dart';

SessionTiming _s(int id, DateTime start, {int? minutes}) => (
workoutId: id,
start: start,
end: minutes == null ? null : start.add(Duration(minutes: minutes)),
);

void main() {
  final monday = DateTime(2026, 12, 7, 18); // a Monday evening

  test('sessionMinutes skips missing, too short and too long', () {
    expect(sessionMinutes(_s(1, monday)), isNull);
    expect(sessionMinutes(_s(2, monday, minutes: 0)), isNull);
    expect(sessionMinutes(_s(3, monday, minutes: 300)), isNull);
    expect(sessionMinutes(_s(4, monday, minutes: 60)), 60);
  });

  test('median of odd and even counts', () {
    expect(median([10, 30, 20]), 20);
    expect(median([10, 20, 30, 40]), 25);
    expect(median([]), 0);
  });

  test('since drops older sessions', () {
    final all = [
      _s(1, monday.subtract(const Duration(days: 40)), minutes: 50),
      _s(2, monday, minutes: 60),
    ];
    final out = timedSessions(
      all,
      since: monday.subtract(const Duration(days: 30)),
    );
    expect(out.length, 1);
    expect(out.first.minutes, 60);
  });

  test('weekday counts start on Monday', () {
    final all = [
      _s(1, monday),
      _s(2, monday.add(const Duration(days: 1))),
      _s(3, monday.add(const Duration(days: 6))),
    ];
    final counts = sessionsByWeekday(all);
    expect(counts[0], 1); // Mon
    expect(counts[1], 1); // Tue
    expect(counts[6], 1); // Sun
  });
}