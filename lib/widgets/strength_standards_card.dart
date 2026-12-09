// lib/widgets/strength_standards_card.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../metrics.dart';
import '../state/settings_provider.dart';
import '../state/workout_provider.dart';
import '../strength_lookup.dart';

/// Percentile of each standard lift's best estimated 1RM in the selected
/// period. Gym and competition figures are shown on separate lines and are
/// never combined.
class StrengthStandardsCard extends StatelessWidget {
  const StrengthStandardsCard({super.key});

  /// "1st", "2nd", "3rd", "11th", "22nd" and so on.
  static String _ordinal(int n) {
    final mod100 = n % 100;
    if (mod100 >= 11 && mod100 <= 13) return '${n}th';
    return switch (n % 10) {
      1 => '${n}st',
      2 => '${n}nd',
      3 => '${n}rd',
      _ => '${n}th',
    };
  }

  /// Result lines for one lift, or none if no standard applies.
  List<Widget> _linesFor(
      BuildContext context,
      WorkoutProvider p,
      LiftSummary lift,
      String? sex,
      double bodyKg,
      ) {
    final map = kStandardLifts[lift.name];
    if (map == null || sex == null || bodyKg <= 0) return const [];
    final tt = Theme.of(context).textTheme;
    final muted = tt.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    final lines = <Widget>[];

    if (map.gym != null) {
      final r = standardFor(
        source: 'gym',
        lift: map.gym!,
        sex: sex,
        bodyKg: bodyKg,
        liftKg: lift.bestE1rm,
      );
      if (r != null) {
        lines.add(Text(
          'Stronger than ${r.percentile.round()}% of gym lifters '
              '(${r.classLabel} class, n=${NumberFormat.decimalPattern().format(r.sampleSize)})',
          style: muted,
        ));
      }
    }

    if (map.verified != null) {
      final r = standardFor(
        source: 'verified',
        lift: map.verified!,
        sex: sex,
        bodyKg: bodyKg,
        liftKg: lift.bestE1rm,
      );
      if (r != null) {
        lines.add(Text(
          'Competition: ${_ordinal(r.percentile.round())} percentile '
              '(raw meets, ${r.classLabel}, n=${NumberFormat.decimalPattern().format(r.sampleSize)})',
          style: muted,
        ));
      }
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final sex = context.watch<SettingsProvider>().sex?.name;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final muted = tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final bodyKg = p.bodyKg;
    final lifts = p.metrics?.lifts ?? const <LiftSummary>[];

    final notes = <String>[
      if (sex == null)
        'Set your sex in Settings to see standards.'
      else if (bodyKg <= 0)
        'Log your body weight to see standards.'
      else if (p.bodyWeights.isEmpty)
          'Uses an estimated body weight. Log a real one for accuracy.',
    ];

    final rows = <Widget>[];
    for (final lift in lifts) {
      final lines = _linesFor(context, p, lift, sex, bodyKg);
      if (lines.isEmpty) continue;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(lift.name, style: tt.titleSmall),
              Text(
                'Est. 1RM ${p.fmtWeight(lift.bestE1rm)} ${p.unitLabel}',
                style: muted,
              ),
              ...lines,
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'STRENGTH STANDARDS',
              style: tt.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            for (final n in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(n, style: muted),
              ),
            if (rows.isEmpty && notes.isEmpty)
              Text(
                'No standard lifts trained in this period. Bench, squat, '
                    'deadlift, front squat, incline bench, overhead press and '
                    'sumo deadlift have standards.',
                style: muted,
              ),
            ...rows,
            const SizedBox(height: 8),
            Text(
              'Strength standards data by FitnessVolt '
                  '(https://fitnessvolt.com/strength-standards/)',
              style: muted,
            ),
          ],
        ),
      ),
    );
  }
}