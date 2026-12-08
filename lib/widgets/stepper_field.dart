// lib/widgets/stepper_field.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Big numeric field with -/+ buttons for one-handed use.
///
/// Shared by the session screen's input card and the edit-set dialog so both
/// look and behave the same. The caller owns the [controller] and decides what
/// [onMinus] / [onPlus] do (weight steps by the unit's step, reps by 1).
class StepperField extends StatelessWidget {
  const StepperField({
    super.key,
    required this.label,
    required this.controller,
    required this.keyboardType,
    required this.formatters,
    required this.onMinus,
    required this.onPlus,
    this.suffix,
  });

  /// Floating label shown on the text field (e.g. "Weight", "Reps").
  final String label;

  /// Optional unit text shown after the value (e.g. "lb").
  final String? suffix;

  /// Holds the current text; owned and disposed by the caller.
  final TextEditingController controller;

  /// Keyboard to show when the field is tapped.
  final TextInputType keyboardType;

  /// Input filters that restrict what can be typed.
  final List<TextInputFormatter> formatters;

  /// Called when the minus button is pressed.
  final VoidCallback onMinus;

  /// Called when the plus button is pressed.
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final buttonStyle = IconButton.styleFrom(
      minimumSize: const Size(56, 56),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    return Row(
      children: [
        IconButton.filledTonal(
          style: buttonStyle,
          iconSize: 28,
          onPressed: onMinus,
          icon: const Icon(Icons.remove),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: controller,
            textAlign: TextAlign.center,
            keyboardType: keyboardType,
            inputFormatters: formatters,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(labelText: label, suffixText: suffix),
            // Tap selects everything so typing replaces the pre-filled value.
            onTap: () => controller.selection = TextSelection(
              baseOffset: 0,
              extentOffset: controller.text.length,
            ),
          ),
        ),
        const SizedBox(width: 12),
        IconButton.filledTonal(
          style: buttonStyle,
          iconSize: 28,
          onPressed: onPlus,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
