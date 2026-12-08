// lib/widgets/weekly_muscle_card.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../muscles.dart';
import '../state/settings_provider.dart';
import '../state/workout_provider.dart';
import '../weekly_muscles.dart';

/// This week's weighted sets per muscle against the Settings band.
/// Uses the sets already loaded for the Metrics dashboard.
class WeeklyMuscleCard extends StatelessWidget {
  const WeeklyMuscleCard({super.key});

  String _fmt(double v) => v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final settings = context.watch<SettingsProvider>();
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final muscles = <int, ExerciseMuscles>{
      for (final e in p.exercises)
        if (e.id != null)
          e.id!: (primary: e.primaryMuscles, secondary: e.secondaryMuscles),
    };
    final counts = weeklyMuscleSets(
      sets: p.metricSets,
      muscles: muscles,
      now: DateTime.now(),
    );
    final min = settings.muscleSetsMin;
    final max = settings.muscleSetsMax;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sets this week', style: tt.titleSmall),
            Text(
              'Target $min-$max per muscle',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final m in Muscle.values) _row(context, m, counts[m] ?? 0, min, max),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, Muscle m, double sets, int min, int max) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final status = bandStatus(sets, min, max);
    final color = switch (status) {
      BandStatus.below => cs.onSurfaceVariant,
      BandStatus.within => cs.primary,
      BandStatus.above => cs.error,
    };
    final label = switch (status) {
      BandStatus.below => 'Below',
      BandStatus.within => 'On target',
      BandStatus.above => 'Above',
    };
    final fill = (sets / max).clamp(0.0, 1.0).toDouble();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(m.label, style: tt.bodyMedium)),
              Text(_fmt(sets), style: tt.titleSmall),
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: Text(
                  label,
                  textAlign: TextAlign.end,
                  style: tt.bodySmall?.copyWith(color: color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: fill, color: color, minHeight: 4),
        ],
      ),
    );
  }
}