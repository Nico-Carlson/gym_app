// lib/widgets/session_cards.dart
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../session_stats.dart';

const List<String> _kWeekdayShort = [
  'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
];

/// How many recent sessions the length chart shows.
const int _kLengthBars = 12;

/// Median session length plus a bar per recent session.
class SessionLengthCard extends StatelessWidget {
  const SessionLengthCard({super.key, required this.all, this.since});

  final List<SessionTiming> all;
  final DateTime? since;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final muted = tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final timed = timedSessions(all, since: since);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: timed.isEmpty
            ? Text(
          'Finish a workout to see how long your sessions take.',
          style: muted,
        )
            : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Median ${median(timed.map((t) => t.minutes).toList()).round()} min'
                  ' · ${timed.length} ${timed.length == 1 ? 'session' : 'sessions'}',
              style: muted,
            ),
            const SizedBox(height: 16),
            SizedBox(height: 160, child: _bars(context, timed)),
            const SizedBox(height: 4),
            Text(
              'Most recent sessions, in minutes. Sessions over '
                  '$kMaxSessionMinutes min are left out.',
              style: muted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bars(BuildContext context, List<TimedSession> timed) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final recent = timed.length > _kLengthBars
        ? timed.sublist(timed.length - _kLengthBars)
        : timed;
    final peak = recent.map((t) => t.minutes).reduce((a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        maxY: peak * 1.1,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                // Label every third session so the dates fit.
                if (i < 0 || i >= recent.length || i % 3 != 0) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    DateFormat.Md().format(recent[i].start),
                    style: tt.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < recent.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: recent[i].minutes,
                  color: scheme.primary,
                  width: 14,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Number of workouts on each weekday in the period.
class WeekdayCard extends StatelessWidget {
  const WeekdayCard({super.key, required this.all, this.since});

  final List<SessionTiming> all;
  final DateTime? since;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final muted = tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final counts = sessionsByWeekday(all, since: since);
    final peak = counts.fold<int>(0, (a, b) => b > a ? b : a);

    var best = 0;
    for (var i = 1; i < 7; i++) {
      if (counts[i] > counts[best]) best = i;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: peak == 0
            ? Text('No workouts in this period.', style: muted)
            : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Most trained on ${_kWeekdayShort[best]}s',
              style: muted,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: BarChart(
                BarChartData(
                  maxY: peak * 1.2,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i > 6) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(_kWeekdayShort[i], style: muted),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < 7; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: counts[i].toDouble(),
                            color: i == best
                                ? scheme.primary
                                : scheme.primary.withValues(alpha: 0.45),
                            width: 18,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text('Workouts per weekday in this period.', style: muted),
          ],
        ),
      ),
    );
  }
}