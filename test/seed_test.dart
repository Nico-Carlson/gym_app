// test/seed_test.dart
// Run with: flutter test test/seed_test.dart
// ignore_for_file: avoid_relative_lib_imports
import 'package:flutter_test/flutter_test.dart';

import '../lib/data/seed_exercises.dart';
import '../lib/muscles.dart';

void main() {
  test('seed names are unique (case-insensitive)', () {
    final names = kSeedExercises.map((s) => s.name.toLowerCase()).toList();
    expect(names.toSet().length, names.length);
  });

  test('every seed exercise has a primary muscle and a valid split', () {
    for (final s in kSeedExercises) {
      expect(s.primary, isNotEmpty, reason: s.name);
      expect(['Push', 'Pull', 'Legs'], contains(s.split), reason: s.name);
      expect(s.repMin, lessThan(s.repMax), reason: s.name);
    }
  });

  test('a muscle is never both primary and secondary', () {
    for (final s in kSeedExercises) {
      expect(
        s.primary.toSet().intersection(s.secondary.toSet()),
        isEmpty,
        reason: s.name,
      );
      expect(s.secondary.length, lessThanOrEqualTo(3), reason: s.name);
    }
  });

  test('body weight fractions are sane', () {
    for (final s in kSeedExercises) {
      expect(s.bwFactor, inInclusiveRange(0.0, 1.0), reason: s.name);
      if (s.equipment == Equipment.bodyweight) {
        expect(s.bodyweight, isTrue, reason: s.name);
      }
    }
  });

  test('every muscle group has at least one primary exercise', () {
    for (final m in Muscle.values) {
      expect(
        kSeedExercises.any((s) => s.primary.contains(m)),
        isTrue,
        reason: m.label,
      );
    }
  });
}
