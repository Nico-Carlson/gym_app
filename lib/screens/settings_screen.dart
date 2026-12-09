// lib/screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';

import '../state/settings_provider.dart';
import '../state/workout_provider.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/dialogs.dart';

/// Main preferences: weight unit, appearance, training defaults and data backup.
///
/// The unit lives in [WorkoutProvider] (all weight formatting goes through
/// it); everything else lives in [SettingsProvider].
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  /// Standard horizontal/bottom spacing for a control inside the list.
  Widget _padded(Widget child) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: child);

  /// Small grey explanation under a control.
  Widget _hint(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }

  /// A list row with a title, subtitle and -/+ buttons around the value.
  Widget _stepperTile(
      BuildContext context, {
        required String title,
        required String subtitle,
        required int value,
        required int min,
        required int max,
        required ValueChanged<int> onChanged,
      }) {
    return ListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Decrease',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: 'Increase',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }

  /// Copies a full JSON backup to the clipboard.
  Future<void> _export(BuildContext context) async {
    final p = context.read<WorkoutProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final json = await p.exportJson();
    await Clipboard.setData(ClipboardData(text: json));
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Backup copied. Paste it into a note or file to keep it.',
        ),
        duration: Duration(seconds: 2),
        persist: false,
      ),
    );
  }

  /// Replaces ALL data with the backup on the clipboard, after confirming.
  Future<void> _import(BuildContext context) async {
    final p = context.read<WorkoutProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmDialog(
      context,
      title: 'Restore backup?',
      message:
      'This replaces ALL current data with the backup on your clipboard.',
      confirmLabel: 'Restore',
    );
    if (!ok || !context.mounted) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    final restored = text != null && await p.importJson(text);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          restored
              ? 'Backup restored'
              : "Clipboard doesn't contain a valid backup",
        ),
        duration: const Duration(seconds: 2),
        persist: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workout = context.watch<WorkoutProvider>();
    final settings = context.watch<SettingsProvider>();
    final textTheme = Theme.of(context).textTheme;
    final target = settings.weeklyTarget;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(top: 16, bottom: 24),
        children: [
          // ------------------------------------------------------------ units
          const SectionHeader('Units'),
          _padded(
            SegmentedButton<WeightUnit>(
              segments: [
                for (final u in WeightUnit.values)
                  ButtonSegment(value: u, label: Text(u.label)),
              ],
              selected: {workout.unit},
              onSelectionChanged: (s) =>
                  context.read<WorkoutProvider>().setUnit(s.first),
            ),
          ),
          _hint(
            context,
            'Weights are always stored in kilograms, so switching never '
                'changes your data.',
          ),

          // ------------------------------------------------------- appearance
          const SectionHeader('Appearance'),
          _padded(
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('System'),
                  icon: Icon(Icons.brightness_auto),
                ),
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('Light'),
                  icon: Icon(Icons.light_mode),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('Dark'),
                  icon: Icon(Icons.dark_mode),
                ),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (s) =>
                  context.read<SettingsProvider>().setThemeMode(s.first),
            ),
          ),
          const SizedBox(height: 4),

          // --------------------------------------------------------- training
          const SectionHeader('Training'),
          const ListTile(
            title: Text('Weight step'),
            subtitle: Text('Size of the +/- buttons when logging'),
          ),
          _padded(
            SegmentedButton<double>(
              showSelectedIcon: false,
              segments: [
                for (final s in WorkoutProvider.stepChoices(workout.unit))
                  ButtonSegment(value: s, label: Text(formatWeight(s))),
              ],
              selected: {workout.weightStep},
              onSelectionChanged: (v) =>
                  context.read<WorkoutProvider>().setWeightStep(v.first),
            ),
          ),
          ListTile(
            title: const Text('Weekly session target'),
            subtitle: const Text('Sessions per week you aim for'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Fewer sessions',
                  onPressed: target > SettingsProvider.minWeeklyTarget
                      ? () => context.read<SettingsProvider>().setWeeklyTarget(
                    target - 1,
                  )
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 28,
                  child: Text(
                    '$target',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'More sessions',
                  onPressed: target < SettingsProvider.maxWeeklyTarget
                      ? () => context.read<SettingsProvider>().setWeeklyTarget(
                    target + 1,
                  )
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ),
          _hint(
            context,
            'The Metrics dashboard compares your weekly consistency to this.',
          ),
          const ListTile(
            title: Text('Sex for strength standards'),
            subtitle: Text('Picks the reference tables on the Metrics dashboard'),
          ),
          _padded(
            SegmentedButton<Sex>(
              showSelectedIcon: false,
              emptySelectionAllowed: true,
              segments: const [
                ButtonSegment(value: Sex.male, label: Text('Male')),
                ButtonSegment(value: Sex.female, label: Text('Female')),
              ],
              selected: settings.sex == null ? <Sex>{} : {settings.sex!},
              onSelectionChanged: (s) =>
                  context.read<SettingsProvider>().setSex(s.first),
            ),
          ),
          _hint(
            context,
            'Strength standards are sex-specific. Until this is set, no standard is shown.',
          ),
          _stepperTile(
            context,
            title: 'Default min reps',
            subtitle: 'Bottom of the rep range for new exercises',
            value: settings.defaultRepMin,
            min: SettingsProvider.minReps,
            max: SettingsProvider.maxReps,
            onChanged: (v) =>
                context.read<SettingsProvider>().setDefaultRepMin(v),
          ),
          _stepperTile(
            context,
            title: 'Default max reps',
            subtitle: 'Top of the rep range for new exercises',
            value: settings.defaultRepMax,
            min: SettingsProvider.minReps,
            max: SettingsProvider.maxReps,
            onChanged: (v) =>
                context.read<SettingsProvider>().setDefaultRepMax(v),
          ),
          _hint(
            context,
            'Only applies when you create an exercise. Existing exercises '
                'keep their own range.',
          ),

          // ------------------------------------------------ weekly muscle band
          const SectionHeader('Weekly sets per muscle'),
          _stepperTile(
            context,
            title: 'Minimum sets',
            subtitle: 'Below this a muscle is under-trained that week',
            value: settings.muscleSetsMin,
            min: SettingsProvider.minMuscleSets,
            max: SettingsProvider.maxMuscleSets,
            onChanged: (v) =>
                context.read<SettingsProvider>().setMuscleSetsMin(v),
          ),
          _stepperTile(
            context,
            title: 'Maximum sets',
            subtitle: 'Above this a muscle is over the target',
            value: settings.muscleSetsMax,
            min: SettingsProvider.minMuscleSets,
            max: SettingsProvider.maxMuscleSets,
            onChanged: (v) =>
                context.read<SettingsProvider>().setMuscleSetsMax(v),
          ),
          _hint(
            context,
            'Primary muscle counts 1 set, secondary 0.5. Warm-ups are not counted.',
          ),

          // ------------------------------------------------------------- data
          const SectionHeader('Data'),
          ListTile(
            leading: const Icon(Icons.upload_outlined),
            title: const Text('Copy backup to clipboard'),
            subtitle: const Text('Exercises, workouts, templates and body weight'),
            onTap: () => _export(context),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Restore from clipboard'),
            subtitle: const Text('Replaces all current data'),
            onTap: () => _import(context),
          ),
          _hint(context, 'Unit and settings are not part of the backup.'),
        ],
      ),
    );
  }
}