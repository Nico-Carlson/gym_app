// lib/models/exercise.dart

/// A lift the user can log (e.g. "Bench Press").
///
/// [repMin]..[repMax] is the target rep range used for double progression:
/// add reps until every set reaches [repMax], then add weight and restart at
/// [repMin].
///
/// [bodyweight] exercises (pull-ups, dips) store only the ADDED load in each
/// set's weight (0 = just body weight). Metrics add the lifter's body weight
/// from Settings when they compute volume and estimated 1RM.
class Exercise {
  final int? id;
  final String name;

  /// Push / Pull / Legs.
  final String defaultSplit;

  /// Bottom and top of the target rep range.
  final int repMin;
  final int repMax;

  /// True if a set's weight is extra load on top of body weight.
  final bool bodyweight;

  const Exercise({
    this.id,
    required this.name,
    required this.defaultSplit,
    this.repMin = 8,
    this.repMax = 12,
    this.bodyweight = false,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'default_split': defaultSplit,
    'rep_min': repMin,
    'rep_max': repMax,
    'bodyweight': bodyweight ? 1 : 0,
  };

  factory Exercise.fromMap(Map<String, Object?> m) => Exercise(
    id: m['id'] as int?,
    name: m['name'] as String,
    defaultSplit: m['default_split'] as String,
    // Rows from before schema v3 have no columns: use the defaults.
    repMin: (m['rep_min'] as int?) ?? 8,
    repMax: (m['rep_max'] as int?) ?? 12,
    // Rows from before schema v4 have no column: not a bodyweight lift.
    bodyweight: ((m['bodyweight'] as int?) ?? 0) == 1,
  );

  Exercise copyWith({
    int? id,
    String? name,
    String? defaultSplit,
    int? repMin,
    int? repMax,
    bool? bodyweight,
  }) => Exercise(
    id: id ?? this.id,
    name: name ?? this.name,
    defaultSplit: defaultSplit ?? this.defaultSplit,
    repMin: repMin ?? this.repMin,
    repMax: repMax ?? this.repMax,
    bodyweight: bodyweight ?? this.bodyweight,
  );
}
