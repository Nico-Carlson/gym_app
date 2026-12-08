// lib/screens/workouts_hub.dart
import 'template_editor_screen.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/workout_template.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/action_card.dart';
import '../widgets/dialogs.dart';
import 'history_screen.dart';
import 'session_screen.dart';

/// The Workouts area: a TabBar with Start, Templates and History.
///
/// [initialTab] picks the tab shown first (0 Start, 1 Templates, 2 History),
/// so the drawer's "Past workouts" entry can open straight on History.
class WorkoutsHub extends StatelessWidget {
  const WorkoutsHub({super.key, this.initialTab = 0});

  /// Index of the tab to open.
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Workouts'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Start'),
              Tab(text: 'Templates'),
              Tab(text: 'History'),
            ],
          ),
        ),
        // The tabs are body-only widgets: the hub owns the one Scaffold.
        body: const TabBarView(
          children: [_StartTab(), _TemplatesTab(), HistoryList()],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ helpers

/// Opens the template editor: empty for a new template, filled for [t].
void _openEditor(BuildContext context, [WorkoutTemplate? t]) {
  Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => TemplateEditorScreen(template: t)));
}

/// Pushes the live session for [workoutId] on top of the hub. The session
/// pops itself when the workout is finished or deleted.
void _openSession(BuildContext context, int workoutId) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => SessionScreen(workoutId: workoutId, isActive: true),
    ),
  );
}

/// Starts an empty workout for [split] and opens it.
Future<void> _startBlank(BuildContext context, String split) async {
  final id = await context.read<WorkoutProvider>().startWorkout(split);
  if (!context.mounted) return;
  _openSession(context, id);
}

/// Starts a workout pre-filled from [t] and opens it. Refuses while another
/// workout is still in progress.
Future<void> _startFromTemplate(BuildContext context, WorkoutTemplate t) async {
  final p = context.read<WorkoutProvider>();
  if (p.activeWorkoutId != null) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('Finish your current workout first'),duration: Duration(seconds: 2),
          persist: false,),
      );
    return;
  }
  final id = await p.startWorkoutFromTemplate(t.id!);
  if (!context.mounted) return;
  _openSession(context, id);
}

/// Standard horizontal/bottom spacing for a card inside a tab's list.
Widget _padded(Widget child) =>
    Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: child);

/// "Last: Mon, Nov 30" label for the newest workout of [split].
String _lastLabel(WorkoutProvider p, String split) {
  final last = p.workouts.where((w) => w.splitName == split).firstOrNull;
  if (last == null) return 'No sessions yet';
  return 'Last: ${DateFormat.MMMEd().format(last.date)}';
}

/// "Push · 3 exercises · 9 sets" label for a template card.
String _templateLabel(WorkoutTemplate t) =>
    '${t.splitName} · ${t.exerciseCount} exercises · ${t.setCount} sets';

// ---------------------------------------------------------------- start tab

/// Start tab: resume the active workout, or begin a blank one (pick a split)
/// or one from a saved template.
class _StartTab extends StatelessWidget {
  const _StartTab();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final scheme = Theme.of(context).colorScheme;
    final active = p.workouts
        .where((w) => w.id == p.activeWorkoutId)
        .firstOrNull;

    // One workout at a time: while one is running, only offer to resume it.
    if (active != null) {
      return ListView(
        padding: const EdgeInsets.only(top: 16),
        children: [
          _padded(
            ActionCard(
              icon: Icons.play_arrow_rounded,
              title: 'Resume ${active.splitName} workout',
              subtitle:
                  '${p.summaries[active.id]?.setCount ?? 0} sets · started ${DateFormat.jm().format(active.date)}',
              highlight: true,
              onTap: () => _openSession(context, active.id!),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Finish this workout before starting another.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.only(top: 16, bottom: 16),
      children: [
        const SectionHeader('Blank workout'),
        for (final split in kSplits)
          _padded(
            ActionCard(
              icon: splitIcon(split),
              title: split,
              subtitle: _lastLabel(p, split),
              onTap: () => _startBlank(context, split),
            ),
          ),
        const SectionHeader('From a template'),
        if (p.templates.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'No templates yet.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        for (final t in p.templates)
          _padded(
            ActionCard(
              icon: splitIcon(t.splitName),
              title: t.name,
              subtitle: _templateLabel(t),
              onTap: () => _startFromTemplate(context, t),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------ templates tab

/// Templates tab: every saved template, with start and delete actions.
/// The builder/editor is added in the next step.
class _TemplatesTab extends StatelessWidget {
  const _TemplatesTab();

  /// Asks for confirmation, then deletes [t]. Past workouts are unaffected.
  Future<void> _delete(BuildContext context, WorkoutTemplate t) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete "${t.name}"?',
      message: 'Workouts already logged from it are not affected.',
    );
    if (!ok || !context.mounted) return;
    await context.read<WorkoutProvider>().deleteTemplate(t.id!);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<WorkoutProvider>();
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.only(top: 16, bottom: 16),
      children: [
        // Placeholder until the template builder exists.
        _padded(
          FilledButton.tonalIcon(
            onPressed: () => _openEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('New template'),
          ),
        ),
        if (p.templates.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(
              'No templates yet.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        for (final t in p.templates)
          _padded(
            ActionCard(
              icon: splitIcon(t.splitName),
              title: t.name,
              subtitle: _templateLabel(t),
              onTap: () => _openEditor(context, t),
              trailing: PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: scheme.onSurfaceVariant),
                onSelected: (v) {
                  if (v == 'start') _startFromTemplate(context, t);
                  if (v == 'edit') _openEditor(context, t);
                  if (v == 'delete') _delete(context, t);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'start', child: Text('Start workout')),
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
