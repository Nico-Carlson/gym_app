// lib/widgets/body_estimate_dialog.dart
import 'package:flutter/material.dart';

/// Asks for a rough body weight, once, when nothing has been logged yet.
///
/// Returns the number typed (in [unitLabel]), or null if the user skipped.
Future<double?> showBodyEstimateDialog(
    BuildContext context, {
      required String unitLabel,
    }) {
  return showDialog<double>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _BodyEstimateDialog(unitLabel: unitLabel),
  );
}

/// Stateful so the text controller is disposed with the dialog.
class _BodyEstimateDialog extends StatefulWidget {
  const _BodyEstimateDialog({required this.unitLabel});

  final String unitLabel;

  @override
  State<_BodyEstimateDialog> createState() => _BodyEstimateDialogState();
}

class _BodyEstimateDialogState extends State<_BodyEstimateDialog> {
  final _controller = TextEditingController();

  /// The typed weight, or null unless it is a number above zero.
  double? get _value {
    final v = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    return v != null && v > 0 ? v : null;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Roughly what do you weigh?'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Used for pull-ups, dips and other bodyweight lifts until you '
                'log a real weight. This estimate is not added to your log.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Estimate',
              suffixText: widget.unitLabel,
            ),
            // Rebuild so Save enables as soon as the input is valid.
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Skip'),
        ),
        FilledButton(
          onPressed: _value == null
              ? null
              : () => Navigator.pop(context, _value),
          child: const Text('Save'),
        ),
      ],
    );
  }
}