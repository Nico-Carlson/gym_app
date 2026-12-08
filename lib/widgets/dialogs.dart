// lib/widgets/dialogs.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/exercise.dart';
import '../models/set_log.dart';
import '../utils.dart';
import 'stepper_field.dart';

// Dialogs with text fields are StatefulWidgets so they own (and dispose)
// their controllers after the close animation finishes.

// ----------------------------------------------------------------- confirm

/// Shows a Cancel / confirm dialog. Returns true only if the user confirms.
/// [confirmLabel] defaults to "Delete" since most uses are destructive.
Future<bool> confirmDialog(
    BuildContext context, {
      required String title,
      required String message,
      String confirmLabel = 'Delete',
    }) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

// ------------------------------------------------------------------- text

/// Returns the trimmed text, or null if cancelled (empty string is valid).
Future<String?> showTextDialog(
    BuildContext context, {
      required String title,
      String initial = '',
      String? hint,
      bool multiline = false,
    }) => showDialog<String>(
  context: context,
  builder: (_) => _TextDialog(
    title: title,
    initial: initial,
    hint: hint,
    multiline: multiline,
  ),
);

/// Single text field dialog behind [showTextDialog].
class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.initial,
    required this.hint,
    required this.multiline,
  });

  final String title;
  final String initial;
  final String? hint;
  final bool multiline;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: widget.multiline ? 3 : 1,
        maxLines: widget.multiline ? 6 : 1,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: widget.hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------- exercise

/// Returns an [Exercise] with the entered values (id kept when editing).
/// The caller saves it. For a new exercise, [initialRepMin]/[initialRepMax]
/// pre-fill the rep range (from Settings).
Future<Exercise?> showExerciseDialog(
    BuildContext context, {
      Exercise? existing,
      String initialSplit = 'Push',
      int initialRepMin = 8,
      int initialRepMax = 12,
    }) => showDialog<Exercise>(
  context: context,
  builder: (_) => _ExerciseDialog(
    existing: existing,
    initialSplit: initialSplit,
    initialRepMin: initialRepMin,
    initialRepMax: initialRepMax,
  ),
);

class _ExerciseDialog extends StatefulWidget {
  const _ExerciseDialog({
    required this.existing,
    required this.initialSplit,
    required this.initialRepMin,
    required this.initialRepMax,
  });

  final Exercise? existing;
  final String initialSplit;
  final int initialRepMin;
  final int initialRepMax;

  @override
  State<_ExerciseDialog> createState() => _ExerciseDialogState();
}

class _ExerciseDialogState extends State<_ExerciseDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _repMin = TextEditingController(
    text: '${widget.existing?.repMin ?? widget.initialRepMin}',
  );
  late final TextEditingController _repMax = TextEditingController(
    text: '${widget.existing?.repMax ?? widget.initialRepMax}',
  );
  late String _split = widget.existing?.defaultSplit ?? widget.initialSplit;
  late bool _bodyweight = widget.existing?.bodyweight ?? false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _repMin.dispose();
    _repMax.dispose();
    super.dispose();
  }

  /// Adds [delta] to a rep-range field, clamped to 1-100.
  void _bump(TextEditingController c, int delta) {
    final cur = int.tryParse(c.text) ?? 0;
    c.text = '${(cur + delta).clamp(1, 100)}';
  }

  /// Returns the exercise to the caller; ignored while the name is empty.
  /// The rep range must have max >= min.
  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final lo = int.tryParse(_repMin.text);
    final hi = int.tryParse(_repMax.text);
    if (lo == null || hi == null || lo < 1 || hi < lo) {
      setState(() => _error = 'Max reps must be at least min reps');
      return;
    }
    Navigator.pop(
      context,
      Exercise(
        id: widget.existing?.id,
        name: name,
        defaultSplit: _split,
        repMin: lo,
        repMax: hi,
        bodyweight: _bodyweight,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'New exercise' : 'Edit exercise'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: [
                for (final s in kSplits)
                  ButtonSegment(value: s, label: Text(s)),
              ],
              selected: {_split},
              onSelectionChanged: (v) => setState(() => _split = v.first),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bodyweight exercise'),
              subtitle: const Text(
                'Weight is extra load on top of your body weight',
              ),
              value: _bodyweight,
              onChanged: (v) => setState(() => _bodyweight = v),
            ),
            const SizedBox(height: 8),
            StepperField(
              label: 'Min reps',
              controller: _repMin,
              keyboardType: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              onMinus: () => _bump(_repMin, -1),
              onPlus: () => _bump(_repMin, 1),
            ),
            const SizedBox(height: 12),
            StepperField(
              label: 'Max reps',
              controller: _repMax,
              keyboardType: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              onMinus: () => _bump(_repMax, -1),
              onPlus: () => _bump(_repMax, 1),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

// -------------------------------------------------------------------- set

/// Edits one set and returns the updated copy, or null if cancelled.
///
/// [weightText] is the weight already formatted in the user's unit,
/// [weightStep] is the +/- step in that unit (5 lb or 2.5 kg), and
/// [toStorage] converts a typed value back to kilograms. If the weight text is
/// left untouched, the original stored weight is kept exactly (no rounding
/// drift).
Future<SetLog?> showEditSetDialog(
    BuildContext context,
    SetLog set, {
      required String weightText,
      required String unitLabel,
      required double weightStep,
      required double Function(double) toStorage,
      bool bodyweight = false,
    }) => showDialog<SetLog>(
  context: context,
  builder: (_) => _EditSetDialog(
    set: set,
    weightText: weightText,
    unitLabel: unitLabel,
    weightStep: weightStep,
    toStorage: toStorage,
    bodyweight: bodyweight,
  ),
);

/// Weight/reps dialog with -/+ steppers, behind [showEditSetDialog].
class _EditSetDialog extends StatefulWidget {
  const _EditSetDialog({
    required this.set,
    required this.weightText,
    required this.unitLabel,
    required this.weightStep,
    required this.toStorage,
    this.bodyweight = false,
  });

  final SetLog set;
  final String weightText;
  final String unitLabel;
  final double weightStep;
  final double Function(double) toStorage;

  /// True for bodyweight lifts: the field is the added load, not total.
  final bool bodyweight;

  @override
  State<_EditSetDialog> createState() => _EditSetDialogState();
}

class _EditSetDialogState extends State<_EditSetDialog> {
  late final TextEditingController _weight = TextEditingController(
    text: widget.weightText,
  );
  late final TextEditingController _reps = TextEditingController(
    text: '${widget.set.reps}',
  );
  // Empty = RIR not logged.
  late final TextEditingController _rir = TextEditingController(
    text: widget.set.rir?.toString() ?? '',
  );
  late bool _warmup = widget.set.isWarmup;
  String? _error;

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _rir.dispose();
    super.dispose();
  }

  /// Adds [delta] (in the user's unit) to the weight field, clamped to 0-5000.
  void _bumpWeight(double delta) {
    final cur = double.tryParse(_weight.text.replaceAll(',', '.')) ?? 0;
    _weight.text = formatWeight((cur + delta).clamp(0, 5000).toDouble());
  }

  /// Adds [delta] to the reps field, clamped to 1-200.
  void _bumpReps(int delta) {
    final cur = int.tryParse(_reps.text) ?? 0;
    _reps.text = '${(cur + delta).clamp(1, 200)}';
  }

  /// RIR steps 0-10. "+" on an empty field starts at 0; "-" below 0 clears
  /// it back to "not logged".
  void _bumpRir(int delta) {
    final cur = int.tryParse(_rir.text);
    if (cur == null) {
      if (delta > 0) _rir.text = '0';
      return;
    }
    final next = cur + delta;
    _rir.text = next < 0 ? '' : '${next.clamp(0, 10)}';
  }

  /// Validates the fields, then returns the updated set. An untouched weight
  /// keeps the stored kilograms exactly; an empty RIR clears the value.
  /// Warm-ups carry no RIR.
  void _save() {
    final w = double.tryParse(_weight.text.replaceAll(',', '.'));
    final r = int.tryParse(_reps.text);
    if (w == null || w < 0 || r == null || r <= 0) {
      setState(() => _error = 'Enter a weight and at least 1 rep');
      return;
    }
    final rirText = _rir.text.trim();
    final rir = _warmup
        ? null
        : int.tryParse(rirText)?.clamp(0, 10).toInt();
    final unchanged = _weight.text.trim() == widget.weightText;
    Navigator.pop(
      context,
      widget.set.copyWith(
        reps: r,
        weight: unchanged ? widget.set.weight : widget.toStorage(w),
        rir: rir,
        clearRir: rir == null,
        isWarmup: _warmup,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.set.exerciseName ?? 'Edit set'),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StepperField(
                label: widget.bodyweight ? 'Added weight' : 'Weight',
                suffix: widget.unitLabel,
                controller: _weight,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                onMinus: () => _bumpWeight(-widget.weightStep),
                onPlus: () => _bumpWeight(widget.weightStep),
              ),
              const SizedBox(height: 12),
              StepperField(
                label: 'Reps',
                controller: _reps,
                keyboardType: TextInputType.number,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                onMinus: () => _bumpReps(-1),
                onPlus: () => _bumpReps(1),
              ),
              if (!_warmup) ...[
                const SizedBox(height: 12),
                StepperField(
                  label: 'RIR (optional)',
                  controller: _rir,
                  keyboardType: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  onMinus: () => _bumpRir(-1),
                  onPlus: () => _bumpRir(1),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Warm-up set'),
                value: _warmup,
                onChanged: (v) => setState(() => _warmup = v),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

// ----------------------------------------------------------------- number

/// Asks for one non-negative number (e.g. body weight). Returns the value,
/// 0 when the field is left empty, or null if cancelled.
Future<double?> showNumberDialog(
    BuildContext context, {
      required String title,
      String initial = '',
      String? suffix,
    }) => showDialog<double>(
  context: context,
  builder: (_) => _NumberDialog(title: title, initial: initial, suffix: suffix),
);

/// Single number field dialog behind [showNumberDialog].
class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.initial,
    required this.suffix,
  });

  final String title;
  final String initial;
  final String? suffix;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Returns the parsed number (empty = 0); ignores unparsable input.
  void _save() {
    final text = _controller.text.trim().replaceAll(',', '.');
    final v = text.isEmpty ? 0.0 : double.tryParse(text);
    if (v == null || v < 0) return;
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(suffixText: widget.suffix),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}