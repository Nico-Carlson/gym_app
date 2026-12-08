// lib/models/exercise.dart
import '../../muscles.dart';

/// A lift the user can log (e.g. "Bench Press").
///
/// [repMin]..[repMax] is the target rep range used for double progression:
/// add reps until every set reaches [repMax], then add weight and restart at
/// [repMin].
///
/// [bodyweight] exercises (pull-ups, dips) store only the ADDED load in each
/// set's weight (0 = just body weight). Metrics add [bwFactor] x the lifter's
/// body weight when they compute volume and estimated 1RM (1.0 pull-ups,
/// 0.64 push-ups, 0.0 for moves like leg raises where body weight is not a
/// useful load).
///
/// [primaryMuscles] and [secondaryMuscles] are NOT columns of the exercises
/// table: the repository fills them from `exercise_muscles`. A set counts
/// fully toward primary muscles and half toward secondary ones.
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

  /// Fraction of body weight that counts as load for [bodyweight] lifts.
  final double bwFactor;

  /// What the exercise is performed with.
  final Equipment equipment;

  /// Muscles the exercise mainly trains (at least one once tagged).
  final List<Muscle> primaryMuscles;

  /// Muscles that assist (up to three is typical).
  final List<Muscle> secondaryMuscles;

  const Exercise({
    this.id,
    required this.name,
    required this.defaultSplit,
    this.repMin = 8,
    this.repMax = 12,
    this.bodyweight = false,
    this.bwFactor = 1.0,
    this.equipment = Equipment.other,
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
  });

  /// False for exercises that were created before muscle tagging and have not
  /// been tagged yet (shown as "Unassigned").
  bool get hasMuscles => primaryMuscles.isNotEmpty;

  /// The first primary muscle, used to group exercises in lists.
  Muscle? get mainMuscle => primaryMuscles.isEmpty ? null : primaryMuscles.first;

  /// How much one set counts toward each muscle (1.0 primary, 0.5 secondary).
  Map<Muscle, double> get muscleWeights {
    final w = <Muscle, double>{};
    for (final m in secondaryMuscles) {
      w[m] = kSecondaryMuscleWeight;
    }
    for (final m in primaryMuscles) {
      w[m] = kPrimaryMuscleWeight; // primary wins if listed in both
    }
    return w;
  }

  /// Columns of the `exercises` table only (muscles live in their own table).
  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'default_split': defaultSplit,
    'rep_min': repMin,
    'rep_max': repMax,
    'bodyweight': bodyweight ? 1 : 0,
    'bw_factor': bwFactor,
    'equipment': equipment.name,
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
    // Rows from before schema v5: full body weight, unknown equipment.
    bwFactor: (m['bw_factor'] as num?)?.toDouble() ?? 1.0,
    equipment: Equipment.fromName(m['equipment'] as String?),
  );

  Exercise copyWith({
    int? id,
    String? name,
    String? defaultSplit,
    int? repMin,
    int? repMax,
    bool? bodyweight,
    double? bwFactor,
    Equipment? equipment,
    List<Muscle>? primaryMuscles,
    List<Muscle>? secondaryMuscles,
  }) => Exercise(
    id: id ?? this.id,
    name: name ?? this.name,
    defaultSplit: defaultSplit ?? this.defaultSplit,
    repMin: repMin ?? this.repMin,
    repMax: repMax ?? this.repMax,
    bodyweight: bodyweight ?? this.bodyweight,
    bwFactor: bwFactor ?? this.bwFactor,
    equipment: equipment ?? this.equipment,
    primaryMuscles: primaryMuscles ?? this.primaryMuscles,
    secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
  );
}
