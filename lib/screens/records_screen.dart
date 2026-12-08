// lib/screens/records_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../state/workout_provider.dart';

class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Records')),
      body: p.records.isEmpty
          ? const Center(child: Text('Log some sets to see your records.'))
          : ListView.builder(
              itemCount: p.records.length,
              itemBuilder: (context, i) {
                final r = p.records[i];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  title: Text(r.exerciseName, style: textTheme.titleMedium),
                  subtitle: Text(
                    'Est. 1RM ${p.fmtWeight(r.bestEstimated1RM)} ${p.unitLabel}',
                    style: textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Text(
                    '${p.fmtWeight(r.maxWeight)} ${p.unitLabel}',
                    style: textTheme.titleLarge,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ExerciseProgressScreen(
                        exerciseId: r.exerciseId,
                        name: r.exerciseName,
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Volume (weight x reps) per session for one exercise.
class ExerciseProgressScreen extends StatefulWidget {
  const ExerciseProgressScreen({
    super.key,
    required this.exerciseId,
    required this.name,
  });

  final int exerciseId;
  final String name;

  @override
  State<ExerciseProgressScreen> createState() => _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends State<ExerciseProgressScreen> {
  late final Future<List<VolumePoint>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<WorkoutProvider>().volumeHistory(widget.exerciseId);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: FutureBuilder<List<VolumePoint>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data ?? const <VolumePoint>[];
          if (data.isEmpty) {
            return const Center(child: Text('No sessions logged yet.'));
          }
          final recent = data.length > 12
              ? data.sublist(data.length - 12)
              : data;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total volume per session (last ${recent.length})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 16),
                      _VolumeBars(data: recent, provider: p),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final d in data.reversed)
                ListTile(
                  title: Text(DateFormat.yMMMEd().format(d.date)),
                  trailing: Text('${p.fmtVolume(d.volume)} ${p.unitLabel}'),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _VolumeBars extends StatelessWidget {
  const _VolumeBars({required this.data, required this.provider});

  final List<VolumePoint> data;
  final WorkoutProvider provider;

  static const double _height = 140;

  @override
  Widget build(BuildContext context) {
    final maxV = data.fold<double>(0, (m, d) => d.volume > m ? d.volume : m);
    final color = Theme.of(context).colorScheme.primary;

    return SizedBox(
      height: _height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final d in data)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Tooltip(
                  message:
                      '${DateFormat.MMMd().format(d.date)}: ${provider.fmtVolume(d.volume)} ${provider.unitLabel}',
                  child: Container(
                    height:
                        _height *
                        (maxV == 0 ? 0.03 : (d.volume / maxV).clamp(0.03, 1.0)),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
