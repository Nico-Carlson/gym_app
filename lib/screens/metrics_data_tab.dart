// lib/screens/metrics_data_tab.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'exercise_detail_screen.dart';
import '../metrics.dart';
import '../state/workout_provider.dart';

/// Which list the Data tab shows.
enum _DataView { sets, sessions }

/// Sort orders offered in the sort menu.
enum _DataSort { newest, oldest, heaviest, e1rm }

/// Human-readable label for a sort order.
String _sortLabel(_DataSort s) {
  switch (s) {
    case _DataSort.newest:
      return 'Newest first';
    case _DataSort.oldest:
      return 'Oldest first';
    case _DataSort.heaviest:
      return 'Heaviest weight';
    case _DataSort.e1rm:
      return 'Highest est. 1RM';
  }
}

/// Estimated one-rep max (Epley), in kilograms like every stored weight.
///
/// NOTE: this must match the formula in `lib/metrics.dart`. If that file
/// already exposes an e1RM getter, call it here instead.
double _e1rm(MetricSet s) =>
    s.reps <= 1 ? s.weight : s.weight * (1 + s.reps / 30);

/// One workout rolled up for the session timeline.
class _SessionRow {
  _SessionRow(this.id, this.date, this.split);

  final int id;
  final DateTime date;
  final String split;
  final Set<String> exercises = {};
  int sets = 0;
  double volume = 0;
}

/// The Data tab of the Metrics dashboard: every completed set (warm-ups
/// marked, and left out of session totals) as a searchable,
/// filterable, sortable list, a session timeline, and CSV export.
///
/// It follows the dashboard's period selector. Picking dates with the
/// calendar chip overrides the selector until the chip's x is tapped.
class MetricsDataTab extends StatefulWidget {
  const MetricsDataTab({super.key});

  @override
  State<MetricsDataTab> createState() => _MetricsDataTabState();
}

class _MetricsDataTabState extends State<MetricsDataTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _split;
  DateTimeRange? _range;
  _DataSort _sort = _DataSort.newest;
  _DataView _view = _DataView.sets;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _hasFilters =>
      _query.trim().isNotEmpty || _split != null || _range != null;

  void _clearFilters() {
    _searchCtrl.clear();
    setState(() {
      _query = '';
      _split = null;
      _range = null;
    });
  }

  /// Applies search, split and date filters, then the chosen sort.
  List<MetricSet> _filtered(List<MetricSet> all, MetricsPeriod period) {
    final q = _query.trim().toLowerCase();
    final r = _range;
    DateTime? start;
    DateTime? end;
    if (r != null) {
      // A custom calendar range overrides the dashboard period.
      start = DateTime(r.start.year, r.start.month, r.start.day);
      // End is exclusive: the start of the day after the picked end date.
      end = DateTime(r.end.year, r.end.month, r.end.day + 1);
    } else if (period.days != null) {
      // Otherwise follow the period selector (null days = All).
      start = DateTime.now().subtract(Duration(days: period.days!));
    }

    final rows = all.where((s) {
      if (_split != null && s.split != _split) return false;
      if (q.isNotEmpty && !s.exerciseName.toLowerCase().contains(q)) {
        return false;
      }
      if (start != null && s.date.isBefore(start)) return false;
      if (end != null && !s.date.isBefore(end)) return false;
      return true;
    }).toList();

    int byDate(MetricSet a, MetricSet b, {required bool desc}) {
      final d = desc ? b.date.compareTo(a.date) : a.date.compareTo(b.date);
      if (d != 0) return d;
      final w = desc
          ? b.workoutId.compareTo(a.workoutId)
          : a.workoutId.compareTo(b.workoutId);
      if (w != 0) return w;
      final e = a.exerciseId.compareTo(b.exerciseId);
      return e != 0 ? e : a.setNumber.compareTo(b.setNumber);
    }

    switch (_sort) {
      case _DataSort.newest:
        rows.sort((a, b) => byDate(a, b, desc: true));
      case _DataSort.oldest:
        rows.sort((a, b) => byDate(a, b, desc: false));
      case _DataSort.heaviest:
        rows.sort((a, b) {
          final c = b.weight.compareTo(a.weight);
          return c != 0 ? c : byDate(a, b, desc: true);
        });
      case _DataSort.e1rm:
        rows.sort((a, b) {
          // Warm-ups sort last: they have no meaningful e1RM.
          final c = (b.isWarmup ? -1.0 : _e1rm(b)).compareTo(
            a.isWarmup ? -1.0 : _e1rm(a),
          );
          return c != 0 ? c : byDate(a, b, desc: true);
        });
    }
    return rows;
  }

  /// Groups filtered sets into one row per workout for the timeline.
  List<_SessionRow> _sessions(List<MetricSet> rows) {
    final byId = <int, _SessionRow>{};
    for (final s in rows) {
      final row = byId.putIfAbsent(
        s.workoutId,
        () => _SessionRow(s.workoutId, s.date, s.split),
      );
      if (s.isWarmup) continue;
      row.exercises.add(s.exerciseName);
      row.sets += 1;
      row.volume += s.volume;
    }
    final list = byId.values.toList();
    // Timeline only distinguishes oldest-first from newest-first.
    list.sort(
      (a, b) => _sort == _DataSort.oldest
          ? a.date.compareTo(b.date)
          : b.date.compareTo(a.date),
    );
    return list;
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _range,
    );
    if (picked != null) setState(() => _range = picked);
  }

  /// Quotes a CSV field when it contains a comma, quote or newline.
  String _csv(String v) =>
      (v.contains(',') || v.contains('"') || v.contains('\n'))
      ? '"${v.replaceAll('"', '""')}"'
      : v;

  /// Copies the currently filtered sets (in the current sort order) as CSV.
  Future<void> _exportCsv(WorkoutProvider p, List<MetricSet> rows) async {
    final unit = p.unitLabel;
    final b = StringBuffer(
      'date,split,exercise,set,weight_$unit,reps,est_1rm_$unit,rir,warmup\n',
    );
    final iso = DateFormat('yyyy-MM-dd');
    for (final s in rows) {
      b.writeln(
        [
          iso.format(s.date),
          _csv(s.split),
          _csv(s.exerciseName),
          s.setNumber,
          _csv(p.fmtWeight(s.weight)),
          s.reps,
          _csv(p.fmtWeight(_e1rm(s))),
          s.rir ?? '',
          s.isWarmup ? 1 : 0,
        ].join(','),
      );
    }
    await Clipboard.setData(ClipboardData(text: b.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied ${rows.length} sets as CSV'),duration: const Duration(seconds: 2),
        persist: false,),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final all = p.metricSets;

    if (all.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Log some sets to see your data.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final rows = _filtered(all, p.metricsPeriod);
    // set_number counts warm-ups too, so number working sets here.
    final counts = <(int, int), int>{};
    final numbers = <MetricSet, int>{
      for (final s in all)
        if (!s.isWarmup)
          s: counts.update(
            (s.workoutId, s.exerciseId),
            (n) => n + 1,
            ifAbsent: () => 1,
          ),
    };
    final sessions = _view == _DataView.sessions
        ? _sessions(rows)
        : const <_SessionRow>[];
    final splits = {for (final s in all) s.split}.toList()..sort();
    final itemCount = _view == _DataView.sets ? rows.length : sessions.length;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _header(p, rows, splits)),
        if (itemCount == 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'Nothing matches your filters.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          )
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) => _view == _DataView.sets
                  ? _setTile(p, rows[i], numbers[rows[i]])
                  : _sessionTile(p, sessions[i]),
              childCount: itemCount,
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  /// Search box, filter chips, sort/export actions and the view toggle.
  Widget _header(WorkoutProvider p, List<MetricSet> rows, List<String> splits) {
    final cs = Theme.of(context).colorScheme;
    final fmt = DateFormat.MMMd();
    final rangeLabel = _range == null
        ? 'Following ${p.metricsPeriod.label}'
        : '${fmt.format(_range!.start)} - ${fmt.format(_range!.end)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search exercises',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('All splits'),
                selected: _split == null,
                onSelected: (_) => setState(() => _split = null),
              ),
              for (final s in splits)
                ChoiceChip(
                  label: Text(s),
                  selected: _split == s,
                  onSelected: (_) =>
                      setState(() => _split = _split == s ? null : s),
                ),
              InputChip(
                avatar: const Icon(Icons.date_range, size: 18),
                label: Text(rangeLabel),
                onPressed: _pickRange,
                // The x only exists for a custom range; it returns to
                // following the period selector.
                onDeleted: _range == null
                    ? null
                    : () => setState(() => _range = null),
              ),
              if (_hasFilters)
                TextButton(
                  onPressed: _clearFilters,
                  child: const Text('Clear'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<_DataView>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: _DataView.sets, label: Text('Sets')),
                    ButtonSegment(
                      value: _DataView.sessions,
                      label: Text('Sessions'),
                    ),
                  ],
                  selected: {_view},
                  onSelectionChanged: (s) => setState(() => _view = s.first),
                ),
              ),
              PopupMenuButton<_DataSort>(
                tooltip: 'Sort',
                icon: const Icon(Icons.sort),
                initialValue: _sort,
                onSelected: (s) => setState(() => _sort = s),
                itemBuilder: (_) => [
                  for (final s in _DataSort.values)
                    PopupMenuItem(value: s, child: Text(_sortLabel(s))),
                ],
              ),
              IconButton(
                tooltip: 'Copy as CSV',
                icon: const Icon(Icons.file_download_outlined),
                onPressed: rows.isEmpty ? null : () => _exportCsv(p, rows),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${rows.length} sets · ${_sortLabel(_sort)}',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  /// One logged set.
  Widget _setTile(WorkoutProvider p, MetricSet s, int? number) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final rir = s.rir == null ? '' : ' · RIR ${s.rir}';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ExerciseDetailScreen(exerciseId: s.exerciseId),
        ),
      ),
      title: Text(s.exerciseName, style: tt.titleSmall),
      subtitle: Text(
        '${DateFormat.yMMMd().format(s.date)} · ${s.split} · ${s.isWarmup ? 'warm-up' : 'set $number'}$rir',
        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${p.fmtWeight(s.weight)} ${p.unitLabel} × ${s.reps}',
            style: tt.titleSmall,
          ),
          Text(
            s.isWarmup ? 'warm-up' : 'e1RM ${p.fmtWeight(_e1rm(s))}',
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  /// One workout on the timeline.
  Widget _sessionTile(WorkoutProvider p, _SessionRow r) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(
        '${DateFormat.yMMMEd().format(r.date)} · ${r.split}',
        style: tt.titleSmall,
      ),
      subtitle: Text(
        '${r.exercises.length} exercises · ${r.sets} sets',
        style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
      ),
      trailing: Text(
        '${p.fmtVolume(r.volume)} ${p.unitLabel}',
        style: tt.titleSmall,
      ),
    );
  }
}
