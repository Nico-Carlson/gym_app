// lib/screens/exercise_detail_screen.dart
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../metrics.dart';
import '../models/exercise.dart';
import '../state/workout_provider.dart';
import '../widgets/exercise_profile_sheet.dart';

/// One workout's working sets for a single exercise, summarised.
class _Session {
  _Session(this.date, this.best, this.sets);

  final DateTime date;

  /// The set with the highest estimated 1RM in this session.
  final MetricSet best;

  /// Working sets in set-number order.
  final List<MetricSet> sets;
}

/// Full history for one exercise: best e1RM over time, PRs, and sessions.
/// Warm-ups are excluded from every number here. Uses all-time data, so it
/// does not depend on the dashboard period selector.
class ExerciseDetailScreen extends StatelessWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});

  final int exerciseId;

  /// Converts a stored kilogram value to the display unit for chart axes.
  double _display(WorkoutProvider p, double kg) =>
      double.tryParse(p.fmtWeight(kg).replaceAll(',', '')) ?? 0;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();

    Exercise? exercise;
    for (final e in p.exercises) {
      if (e.id == exerciseId) {
        exercise = e;
        break;
      }
    }
    if (exercise == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Exercise not found')),
      );
    }

    // Working sets only, grouped into sessions, oldest first.
    final byWorkout = <int, List<MetricSet>>{};
    for (final s in p.metricSets) {
      if (s.exerciseId != exerciseId || s.isWarmup) continue;
      (byWorkout[s.workoutId] ??= []).add(s);
    }
    final sessions = <_Session>[];
    for (final list in byWorkout.values) {
      list.sort((a, b) => a.setNumber.compareTo(b.setNumber));
      var best = list.first;
      for (final s in list) {
        if (s.estimated1RM > best.estimated1RM) best = s;
      }
      sessions.add(_Session(list.first.date, best, list));
    }
    sessions.sort((a, b) {
      final d = a.date.compareTo(b.date);
      return d != 0 ? d : a.best.workoutId.compareTo(b.best.workoutId);
    });

    // A PR is a session whose best e1RM beats every earlier session.
    final prWorkouts = <int>{};
    var runningBest = 0.0;
    for (final s in sessions) {
      if (s.best.estimated1RM > runningBest + 1e-9) {
        prWorkouts.add(s.best.workoutId);
        runningBest = s.best.estimated1RM;
      }
    }
    final allTimeBest = runningBest;

    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final fmt = DateFormat.yMMMd();

    final muscles = exercise.hasMuscles
        ? [
      if (exercise.mainMuscle != null) exercise.mainMuscle!.label,
      ...exercise.secondaryMuscles.map((m) => '+ ${m.label}'),
    ].join(', ')
        : 'No muscles set';

    return Scaffold(
      appBar: AppBar(
        title: Text(exercise.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit',
            onPressed: () => showExerciseProfileSheet(context, exercise!),
          ),
        ],
      ),
      body: sessions.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No sets logged for this exercise yet.',
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
      )
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(muscles, style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(
            '${exercise.equipment.label} · ${exercise.repMin}–${exercise.repMax} reps'
                '${exercise.bodyweight ? ' · Bodyweight' : ''}',
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'Best est. 1RM',
                  value: '${p.fmtWeight(allTimeBest)} ${p.unitLabel}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  label: 'Sessions',
                  value: '${sessions.length}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  label: 'PRs',
                  value: '${prWorkouts.length}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Best est. 1RM per session', style: tt.titleSmall),
          const SizedBox(height: 12),
          SizedBox(
            height: 180,
            child: _E1rmChart(
              values: [
                for (var i = 0; i < sessions.length; i++)
                  FlSpot(
                    i.toDouble(),
                    _display(p, sessions[i].best.estimated1RM),
                  ),
              ],
              labelFor: (i) => DateFormat.MMMd().format(sessions[i].date),
              count: sessions.length,
            ),
          ),
          const SizedBox(height: 24),
          Text('Sessions', style: tt.titleSmall),
          const SizedBox(height: 4),
          // Newest first in the list.
          for (final s in sessions.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(fmt.format(s.date)),
              subtitle: Text(
                s.sets
                    .map((x) => '${p.fmtWeight(x.weight)} × ${x.reps}')
                    .join('  ·  '),
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (prWorkouts.contains(s.best.workoutId))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Chip(
                        label: const Text('PR'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  Text(
                    'e1RM ${p.fmtWeight(s.best.estimated1RM)}',
                    style: tt.titleSmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 4),
          Text(value, style: tt.titleMedium),
        ],
      ),
    );
  }
}

class _E1rmChart extends StatelessWidget {
  const _E1rmChart({
    required this.values,
    required this.labelFor,
    required this.count,
  });

  final List<FlSpot> values;
  final String Function(int index) labelFor;
  final int count;

  String _axis(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    if (values.length < 2) {
      return Center(
        child: Text(
          'Log at least two sessions to see a trend.',
          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      );
    }

    final ys = values.map((s) => s.y);
    final lo = ys.reduce(math.min);
    final hi = ys.reduce(math.max);
    final pad = math.max((hi - lo) * 0.2, 1.0);

    return LineChart(
      LineChartData(
        minX: -0.3,
        maxX: (count - 1) + 0.3,
        minY: lo - pad,
        maxY: hi + pad,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              interval: math.max((hi - lo) / 2, 1),
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(_axis(value), style: tt.labelSmall),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final i = value.round();
                if (i < 0 || i >= count || (value - i).abs() > 0.01) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(labelFor(i), style: tt.labelSmall),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: values,
            isCurved: false,
            color: cs.primary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
          ),
        ],
      ),
    );
  }
}