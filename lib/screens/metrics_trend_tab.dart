// lib/screens/metrics_trends_tab.dart
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../metrics.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/session_cards.dart';

/// Number of weeks the calendar heatmap covers.
const int _kHeatmapWeeks = 16;

/// Start of the selected period, or null for "All".
DateTime? _periodCutoff(Metrics m) {
  final days = m.period.days;
  return days == null ? null : DateTime.now().subtract(Duration(days: days));
}

/// Trends tab: weekly volume bars, an estimated-1RM line for one lift, and a
/// training calendar heatmap.
///
/// The bars and the heatmap always show recent weeks; the e1RM line follows
/// the period chosen above the tabs. Weights in [Metrics] are kilograms, so
/// they are converted with [WorkoutProvider.toDisplay] before charting.
class MetricsTrendsTab extends StatefulWidget {
  const MetricsTrendsTab({super.key});

  @override
  State<MetricsTrendsTab> createState() => _MetricsTrendsTabState();
}

class _MetricsTrendsTabState extends State<MetricsTrendsTab> {
  /// Lift shown in the e1RM chart; null = the strongest lift of the period.
  int? _liftId;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final m = p.metrics;

    if (m == null) return const Center(child: CircularProgressIndicator());
    if (m.lifetime.sessions == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Finish a workout to see your trends.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        const SectionHeader('Weekly volume'),
        _WeeklyVolumeCard(m: m, p: p),
        const SectionHeader('Estimated 1RM'),
        _E1rmCard(
          m: m,
          p: p,
          selectedId: _liftId,
          onSelect: (id) => setState(() => _liftId = id),
        ),
        const SectionHeader('Training calendar'),
        _HeatmapCard(m: m),
        const SectionHeader('Session length'),
        SessionLengthCard(
          all: p.sessionTimings,
          since: _periodCutoff(m),
        ),
        const SectionHeader('Day of week'),
        WeekdayCard(
          all: p.sessionTimings,
          since: _periodCutoff(m),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ weekly volume

/// Bar chart of total volume for each of the last weeks (oldest first).
class _WeeklyVolumeCard extends StatelessWidget {
  const _WeeklyVolumeCard({required this.m, required this.p});

  final Metrics m;
  final WorkoutProvider p;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final weeks = m.weeklyVolume;
    final values = [for (final w in weeks) p.toDisplay(w.volume)];
    final peak = values.fold<double>(0, (a, b) => b > a ? b : a);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              peak == 0
                  ? 'No volume in the last ${weeks.length} weeks'
                  : 'Peak week ${formatVolume(peak)} ${p.unitLabel}',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  maxY: peak == 0 ? 1 : peak * 1.1,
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
                          // Label every third week so the dates fit.
                          if (i < 0 || i >= weeks.length || i % 3 != 2) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              DateFormat.Md().format(weeks[i].weekStart),
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < values.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: values[i],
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
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Weeks start on Monday.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- e1RM line

/// Line chart of one lift's best estimated 1RM per session, with chips to
/// pick the lift (the five strongest of the period).
class _E1rmCard extends StatelessWidget {
  const _E1rmCard({
    required this.m,
    required this.p,
    required this.selectedId,
    required this.onSelect,
  });

  final Metrics m;
  final WorkoutProvider p;
  final int? selectedId;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final lifts = m.lifts.take(5).toList();

    if (lifts.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'No lifts logged in this period.',
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    // Fall back to the strongest lift if the picked one left the top five.
    final lift = lifts.firstWhere(
      (l) => l.exerciseId == selectedId,
      orElse: () => lifts.first,
    );

    // Only sessions inside the selected period ("All" keeps everything).
    final days = m.period.days;
    final cutoff = days == null
        ? null
        : DateTime.now().subtract(Duration(days: days));
    final points = [
      for (final pt in lift.series)
        if (cutoff == null || !pt.date.isBefore(cutoff)) pt,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in lifts)
                  ChoiceChip(
                    label: Text(l.name),
                    selected: l.exerciseId == lift.exerciseId,
                    onSelected: (_) => onSelect(l.exerciseId),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (points.length < 2)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Two or more sessions are needed to draw a line.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              SizedBox(height: 200, child: _line(context, points)),
            const SizedBox(height: 4),
            Text(
              'Best set per session, ${p.unitLabel}.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The line itself. X is days since the first plotted session, so gaps
  /// between sessions show up as gaps on the chart.
  Widget _line(BuildContext context, List<E1rmPoint> points) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final first = points.first.date;

    final spots = [
      for (final pt in points)
        FlSpot(pt.date.difference(first).inHours / 24.0, p.toDisplay(pt.e1rm)),
    ];
    final maxX = spots.last.x <= 0 ? 1.0 : spots.last.x;

    var lo = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    var hi = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    if (hi - lo < 1) {
      lo -= 1;
      hi += 1;
    }
    final pad = (hi - lo) * 0.1;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: lo - pad,
        maxY: hi + pad,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: scheme.outlineVariant, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          rightTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (value, meta) => Text(
                formatWeight(value),
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              // One title at each end: first and last session.
              interval: maxX,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  DateFormat.MMMd().format(
                    first.add(Duration(hours: (value * 24).round())),
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: scheme.primary,
            barWidth: 3,
            isCurved: false,
            dotData: const FlDotData(show: true),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ heatmap

/// Calendar heatmap: one column per week (Monday first), one row per weekday,
/// shaded by that day's volume relative to the busiest day shown.
class _HeatmapCard extends StatelessWidget {
  const _HeatmapCard({required this.m});

  final Metrics m;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final today = DateTime.now();
    final thisWeek = weekStart(today);
    // Monday of the oldest column shown.
    final firstWeek = DateTime(
      thisWeek.year,
      thisWeek.month,
      thisWeek.day - 7 * (_kHeatmapWeeks - 1),
    );

    // Busiest day among the days drawn, so shading uses the full range.
    var maxVolume = 0.0;
    var trainedDays = 0;
    for (var w = 0; w < _kHeatmapWeeks; w++) {
      for (var d = 0; d < 7; d++) {
        final day = DateTime(
          firstWeek.year,
          firstWeek.month,
          firstWeek.day + w * 7 + d,
        );
        final v = m.dailyVolume[day] ?? 0;
        if (v > 0) trainedDays++;
        if (v > maxVolume) maxVolume = v;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$trainedDays training days in the last $_kHeatmapWeeks weeks',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, box) {
                const gap = 3.0;
                final cell =
                    (box.maxWidth - gap * (_kHeatmapWeeks - 1)) /
                    _kHeatmapWeeks;
                return Row(
                  children: [
                    for (var w = 0; w < _kHeatmapWeeks; w++) ...[
                      if (w > 0) const SizedBox(width: gap),
                      Column(
                        children: [
                          for (var d = 0; d < 7; d++) ...[
                            if (d > 0) const SizedBox(height: gap),
                            _cell(
                              scheme,
                              DateTime(
                                firstWeek.year,
                                firstWeek.month,
                                firstWeek.day + w * 7 + d,
                              ),
                              today,
                              maxVolume,
                              cell,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  'Less',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 6),
                for (final a in const [0.0, 0.25, 0.5, 0.75, 1.0])
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: _shade(scheme, a),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                const SizedBox(width: 3),
                Text(
                  'More',
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Color for an intensity from 0 (rest day) to 1 (busiest day).
  Color _shade(ColorScheme scheme, double intensity) => intensity <= 0
      ? scheme.surfaceContainerHigh
      : scheme.primary.withValues(alpha: 0.25 + 0.75 * intensity);

  /// One day's square. Days after today are drawn empty.
  Widget _cell(
    ColorScheme scheme,
    DateTime day,
    DateTime today,
    double maxVolume,
    double size,
  ) {
    final future = day.isAfter(DateTime(today.year, today.month, today.day));
    final v = m.dailyVolume[day] ?? 0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: future
            ? Colors.transparent
            : _shade(scheme, maxVolume == 0 ? 0 : v / maxVolume),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}
