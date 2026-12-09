// lib/screens/metrics_overview_tab.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../metrics.dart';
import '../state/settings_provider.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../widgets/action_card.dart';
import '../widgets/kpi_card.dart';
import '../widgets/strength_standards_card.dart';
import '../widgets/weekly_muscle_card.dart';
import 'records_screen.dart';

/// Overview tab: the CRM-style KPI cards for the selected period.
///
/// Sections: Engagement, Retention, Churn risk, Lifetime value, Performance,
/// Overload and Segmentation. Weights in [Metrics] are kilograms, so every
/// weight goes through [WorkoutProvider.fmtWeight] / [fmtVolume].
class MetricsOverviewTab extends StatelessWidget {
  const MetricsOverviewTab({super.key});

  /// Horizontal padding and bottom spacing for one full-width widget.
  Widget _full(Widget child) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: child);

  /// Two equal-height cards side by side.
  Widget _pair(Widget a, Widget b) => _full(
    IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: 12),
          Expanded(child: b),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final target = context.watch<SettingsProvider>().weeklyTarget;
    final m = p.metrics;

    if (m == null) return const Center(child: CircularProgressIndicator());
    if (m.lifetime.sessions == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Finish a workout to see your metrics.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final cur = m.current;
    final prev = m.previous;
    final unit = p.unitLabel;
    // Caption shown under deltas so it is clear what they compare against.
    final vs = prev == null ? null : 'vs previous ${m.period.label}';
    final share = m.hardRirShare;
    final lifetime = m.lifetime;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // ------------------------------------------------------ engagement
        const SectionHeader('Training frequency'),
        _pair(
          KpiCard(
            label: 'Sessions',
            value: '${cur.sessions}',
            delta: KpiDelta.percent(cur.sessions, prev?.sessions),
            caption: vs,
          ),
          KpiCard(
            label: 'Per week',
            value: m.weeklyConsistency.toStringAsFixed(1),
            caption: 'target $target',
          ),
        ),

        // ------------------------------------------------------- retention
        const SectionHeader('Consistency'),
        _pair(
          KpiCard(
            label: 'Weeks active',
            value: '${(m.retention * 100).round()}%',
            caption: '${m.activeWeeks} of ${m.totalWeeks} weeks',
          ),
          KpiCard(
            label: 'Streak',
            value: '${m.currentStreak} wk',
            caption: 'best ${m.longestStreak} wk',
          ),
        ),

        // ------------------------------------------------------ churn risk
        const SectionHeader('Time since last workout'),
        _full(_ChurnCard(m)),

        // -------------------------------------------------------- lifetime
        const SectionHeader('Volume'),
        _pair(
          KpiCard(
            label: 'Total volume',
            value: p.fmtVolume(cur.volume),
            delta: KpiDelta.percent(cur.volume, prev?.volume),
            caption: vs ?? unit,
          ),
          KpiCard(
            label: 'Avg session',
            value: p.fmtVolume(cur.avgSessionVolume),
            delta: KpiDelta.percent(
              cur.avgSessionVolume,
              prev?.avgSessionVolume,
            ),
            caption: vs ?? unit,
          ),
        ),
        _pair(
          KpiCard(
            label: 'Sets',
            value: '${cur.sets}',
            delta: KpiDelta.percent(cur.sets, prev?.sets),
          ),
          KpiCard(
            label: 'Reps',
            value: '${cur.reps}',
            delta: KpiDelta.percent(cur.reps, prev?.reps),
          ),
        ),
        _full(
          Text(
            'All time: ${lifetime.sessions} sessions · ${lifetime.sets} sets · '
            '${lifetime.reps} reps · ${p.fmtVolume(lifetime.volume)} $unit',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),

        // ----------------------------------------------------- performance
        const SectionHeader('Performance'),
        _full(
          KpiCard(
            label: 'Personal records',
            value: '${cur.prs}',
            delta: KpiDelta.percent(cur.prs, prev?.prs),
            caption: vs ?? 'in this period',
          ),
        ),
        _full(_LiftsCard(m)),
        _full(const StrengthStandardsCard()),

        // --------------------------------------------------------- overload
        const SectionHeader('Overload'),
        _full(_ProgressionCard(m)),
        _pair(
          KpiCard(
            label: 'At 0-$kHardRirMax RIR',
            value: share == null ? '-' : '${(share * 100).round()}%',
            caption: share == null
                ? 'log RIR to see this'
                : '${m.rirLoggedSets} sets with RIR',
          ),
          KpiCard(
            label: 'Lifts progressing',
            value: '${m.liftsProgressing}',
            caption:
                'stalled ${m.liftsStalled} · regressing ${m.liftsRegressing}',
          ),
        ),

        // ------------------------------------------------- weekly muscle sets
        const SectionHeader('Weekly sets per muscle'),
        _full(const WeeklyMuscleCard()),

        // ----------------------------------------------------- segmentation
        const SectionHeader('Training mix'),
        _full(_SplitCard(m)),
        _full(_TopExercisesCard(m)),

        // ---------------------------------------------------------- records
        const SectionHeader('Records'),
        _full(
          ActionCard(
            icon: Icons.emoji_events_outlined,
            title: 'Records',
            subtitle: 'Best weight and e1RM per exercise',
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const RecordsScreen())),
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- churn card

/// Churn-risk card: status (Active / At risk / Lapsed) and days since the
/// last session.
class _ChurnCard extends StatelessWidget {
  const _ChurnCard(this.m);

  final Metrics m;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final (String label, Color color, IconData icon) = switch (m.churn) {
      ChurnStatus.active => ('On track', scheme.primary, Icons.bolt),
      ChurnStatus.atRisk => (
        'Slipping',
        scheme.tertiary,
        Icons.warning_amber_rounded,
      ),
      ChurnStatus.lapsed => ('Inactive', scheme.error, Icons.bedtime_outlined),
      ChurnStatus.none => (
        'No sessions yet',
        scheme.onSurfaceVariant,
        Icons.hourglass_empty,
      ),
    };

    final d = m.daysSinceLast;
    final detail = d == null
        ? 'Log a workout to start tracking'
        : d == 0
        ? 'You trained today'
        : '$d ${d == 1 ? 'day' : 'days'} since your last session';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: textTheme.titleLarge?.copyWith(color: color),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- lifts card

/// Best estimated 1RM for the top 5 lifts of the period, with the change vs
/// the previous period and each lift's progress status.
class _LiftsCard extends StatelessWidget {
  const _LiftsCard(this.m);

  final Metrics m;

  /// Human label for a lift status.
  String _label(LiftStatus s) => switch (s) {
    LiftStatus.progressing => 'Progressing',
    LiftStatus.stalled => 'Stalled',
    LiftStatus.regressing => 'Regressing',
    LiftStatus.building => 'Building a baseline',
  };

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final lifts = m.lifts.take(5).toList();

    Color colorFor(LiftStatus s) => switch (s) {
      LiftStatus.progressing => scheme.primary,
      LiftStatus.regressing => scheme.error,
      _ => scheme.onSurfaceVariant,
    };

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'BEST E1RM (${p.unitLabel})',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (lifts.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'No lifts logged in this period.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          for (var i = 0; i < lifts.length; i++) ...[
            if (i > 0) const Divider(),
            ListTile(
              title: Text(lifts[i].name),
              subtitle: Text(
                _label(lifts[i].status),
                style: TextStyle(color: colorFor(lifts[i].status)),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    p.fmtWeight(lifts[i].bestE1rm),
                    style: textTheme.titleMedium,
                  ),
                  if (lifts[i].trend != null)
                    Text(
                      '${lifts[i].trend! > 0 ? '+' : ''}'
                      '${p.fmtWeight(lifts[i].trend!)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// --------------------------------------------------------- progression card

/// How many exercise-sessions in the period added load, added reps, or
/// neither, compared with that exercise's previous session.
class _ProgressionCard extends StatelessWidget {
  const _ProgressionCard(this.m);

  final Metrics m;

  /// One count with its label underneath.
  Widget _stat(BuildContext context, String label, int value) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text('$value', style: textTheme.headlineSmall),
          const SizedBox(height: 2),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PROGRESSION TYPE',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _stat(context, 'Load up', m.loadUps),
                _stat(context, 'Reps up', m.repUps),
                _stat(context, 'Neither', m.noProgress),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Each exercise session vs its previous session.',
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

// -------------------------------------------------------------- split card

/// Share of volume per split (Push / Pull / Legs) with session counts.
class _SplitCard extends StatelessWidget {
  const _SplitCard(this.m);

  final Metrics m;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final total = m.splits.fold<double>(0, (sum, s) => sum + s.volume);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SPLIT BALANCE',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (m.splits.isEmpty)
              Text(
                'No sessions in this period.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            for (final s in m.splits)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(s.split, style: textTheme.titleSmall),
                        const Spacer(),
                        Text(
                          '${total == 0 ? 0 : (s.volume / total * 100).round()}%'
                          ' · ${s.sessions} ${s.sessions == 1 ? 'session' : 'sessions'}',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : s.volume / total,
                        minHeight: 8,
                        backgroundColor: scheme.surfaceContainer,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------- top exercises

/// The five exercises with the most volume in the period.
class _TopExercisesCard extends StatelessWidget {
  const _TopExercisesCard(this.m);

  final Metrics m;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final top = m.topExercises.take(5).toList();

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'TOP EXERCISES BY VOLUME',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          if (top.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'No exercises logged in this period.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          for (var i = 0; i < top.length; i++) ...[
            if (i > 0) const Divider(),
            ListTile(
              title: Text(top[i].name),
              subtitle: Text(
                '${top[i].sessions} ${top[i].sessions == 1 ? 'session' : 'sessions'}',
              ),
              trailing: Text(
                '${p.fmtVolume(top[i].volume)} ${p.unitLabel}',
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
