// lib/muscles.dart

/// The muscle groups exercises are tagged with. Stored in the database as
/// the enum name (`chest`, `back`, ...), so do not rename a value without a
/// migration.
enum Muscle {
  chest('Chest'),
  back('Back'),
  shoulders('Shoulders'),
  biceps('Biceps'),
  triceps('Triceps'),
  forearms('Forearms'),
  quads('Quads'),
  hamstrings('Hamstrings'),
  glutes('Glutes'),
  calves('Calves'),
  abs('Abs');

  const Muscle(this.label);

  /// Display name.
  final String label;

  /// Parses a stored name; null for unknown or missing values.
  static Muscle? fromName(String? name) {
    for (final m in values) {
      if (m.name == name) return m;
    }
    return null;
  }
}

/// What an exercise is performed with. Used to suggest alternatives when a
/// machine is taken (e.g. "no cable available").
enum Equipment {
  barbell('Barbell'),
  dumbbell('Dumbbell'),
  cable('Cable'),
  machine('Machine'),
  bodyweight('Bodyweight'),
  other('Other');

  const Equipment(this.label);

  /// Display name.
  final String label;

  /// Parses a stored name; unknown or missing values become [other].
  static Equipment fromName(String? name) {
    for (final e in values) {
      if (e.name == name) return e;
    }
    return Equipment.other;
  }
}

/// How much of a set counts toward a muscle: a set counts fully for an
/// exercise's primary muscles and half for its secondary muscles (bench press:
/// 1 chest set + 0.5 triceps set + 0.5 shoulder set). Change the ratio here.
const double kPrimaryMuscleWeight = 1.0;
const double kSecondaryMuscleWeight = 0.5;
