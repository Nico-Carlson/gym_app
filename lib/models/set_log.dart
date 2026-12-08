// lib/models/set_log.dart

/// One row = one set (e.g. 135 lb x 8). Weight is STORED IN KILOGRAMS; the
/// lb/kg setting only affects display and input (see WorkoutProvider).
///
/// [completed] = false means a planned set (from a template) that has not been
/// done yet. Only completed sets count toward records and metrics.
///
/// [rir] is "reps in reserve" (how many more reps you could have done);
/// null means it was not logged.
///
/// [isWarmup] marks a warm-up set: it is shown, but never counts toward
/// volume, records, e1RM or suggestions.
class SetLog {
  final int? id;
  final int workoutId;
  final int exerciseId;
  final int setNumber;
  final int reps;
  final double weight;
  final bool completed;
  final int? rir;
  final bool isWarmup;

  /// Only populated by joined queries; never written to the database.
  final String? exerciseName;

  const SetLog({
    this.id,
    required this.workoutId,
    required this.exerciseId,
    required this.setNumber,
    required this.reps,
    required this.weight,
    this.completed = true,
    this.rir,
    this.isWarmup = false,
    this.exerciseName,
  });

  double get volume => weight * reps;

  /// Epley estimated one-rep max.
  double get estimated1RM => reps <= 1 ? weight : weight * (1 + reps / 30.0);

  Map<String, Object?> toMap() => {
    'id': id,
    'workout_id': workoutId,
    'exercise_id': exerciseId,
    'set_number': setNumber,
    'reps': reps,
    'weight': weight,
    'completed': completed ? 1 : 0,
    'rir': rir,
    'is_warmup': isWarmup ? 1 : 0,
  };

  factory SetLog.fromMap(Map<String, Object?> m) => SetLog(
    id: m['id'] as int?,
    workoutId: m['workout_id'] as int,
    exerciseId: m['exercise_id'] as int,
    setNumber: m['set_number'] as int,
    reps: m['reps'] as int,
    weight: (m['weight'] as num).toDouble(),
    // Rows from before schema v2 (or old backups) have no column: done.
    completed: ((m['completed'] as int?) ?? 1) == 1,
    rir: m['rir'] as int?,
    isWarmup: ((m['is_warmup'] as int?) ?? 0) == 1,
    exerciseName: m['exercise_name'] as String?,
  );

  /// Pass [clearRir] = true to reset RIR to "not logged" (a plain
  /// `rir: null` means "keep the current value").
  SetLog copyWith({
    int? id,
    int? setNumber,
    int? reps,
    double? weight,
    bool? completed,
    int? rir,
    bool clearRir = false,
    bool? isWarmup,
  }) => SetLog(
    id: id ?? this.id,
    workoutId: workoutId,
    exerciseId: exerciseId,
    setNumber: setNumber ?? this.setNumber,
    reps: reps ?? this.reps,
    weight: weight ?? this.weight,
    completed: completed ?? this.completed,
    rir: clearRir ? null : (rir ?? this.rir),
    isWarmup: isWarmup ?? this.isWarmup,
    exerciseName: exerciseName,
  );
}