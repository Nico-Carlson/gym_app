// lib/screens/metrics_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../metrics.dart';
import '../state/workout_provider.dart';
import 'metrics_overview_tab.dart';
import 'metrics_data_tab.dart';
import 'metrics_trend_tab.dart';

/// The Metrics dashboard: a period selector above a TabBar with Overview,
/// Trends and Data.
///
/// The KPIs are loaded when the screen opens and recomputed (without touching
/// the database) when the period changes.
class MetricsScreen extends StatefulWidget {
  const MetricsScreen({super.key});

  @override
  State<MetricsScreen> createState() => _MetricsScreenState();
}

class _MetricsScreenState extends State<MetricsScreen> {
  @override
  void initState() {
    super.initState();
    // Load after the first frame: loading notifies listeners, which is not
    // allowed while the tree is still building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<WorkoutProvider>().loadMetrics();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Metrics'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Trends'),
              Tab(text: 'Data'),
            ],
          ),
        ),
        body: const Column(
          children: [
            _PeriodBar(),
            Expanded(
              child: TabBarView(
                children: [
                  MetricsOverviewTab(),
                  MetricsTrendsTab(),
                  MetricsDataTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 7d / 30d / 90d / 1y / All selector shared by every tab.
class _PeriodBar extends StatelessWidget {
  const _PeriodBar();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<MetricsPeriod>(
          showSelectedIcon: false,
          segments: [
            for (final period in MetricsPeriod.values)
              ButtonSegment(value: period, label: Text(period.label)),
          ],
          selected: {p.metricsPeriod},
          onSelectionChanged: (s) =>
              context.read<WorkoutProvider>().setMetricsPeriod(s.first),
        ),
      ),
    );
  }
}
