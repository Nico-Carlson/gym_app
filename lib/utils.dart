// lib/utils.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Weights are STORED in kilograms and converted for display/input.
/// [perKg] = how many of this unit make up one kilogram.
enum WeightUnit {
  lb('lb', 5, 2.2046226218),
  kg('kg', 2.5, 1.0);

  const WeightUnit(this.label, this.step, this.perKg);

  final String label;

  /// Amount the +/- buttons change the weight field by.
  final double step;
  final double perKg;
}

const List<String> kSplits = ['Push', 'Pull', 'Legs'];

/// Rounds to 1 decimal first so conversion noise (134.99999) shows as "135".
/// 135 -> "135", 132.5 -> "132.5"
String formatWeight(double w) {
  final r = (w * 10).round() / 10;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toStringAsFixed(1);
}

/// 12450.4 -> "12,450"
String formatVolume(double v) =>
    NumberFormat.decimalPattern().format(v.round());

IconData splitIcon(String split) {
  switch (split) {
    case 'Push':
      return Icons.north_east;
    case 'Pull':
      return Icons.south_west;
    default:
      return Icons.directions_walk;
  }
}

/// "42 min" or "1 h 05 min".
String formatDuration(Duration d) {
  final h = d.inHours;
  if (h == 0) return '${d.inMinutes} min';
  return '$h h ${(d.inMinutes % 60).toString().padLeft(2, '0')} min';
}