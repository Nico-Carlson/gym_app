// lib/models/workout_template.dart

/// A saved workout plan: a named list of target sets the user can start a
/// workout from instead of building it set by set.
class WorkoutTemplate {
  final int? id;
  final String name;
  final String splitName; // 'Push' | 'Pull' | 'Legs'
  final String? notes;

  /// Only populated by getTemplates(); never written to the database.
  final int setCount;
  final int exerciseCount;

  const WorkoutTemplate({
    this.id,
    required this.name,
    required this.splitName,
    this.notes,
    this.setCount = 0,
    this.exerciseCount = 0,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'split_name': splitName,
    'notes': notes,
  };

  factory WorkoutTemplate.fromMap(Map<String, Object?> m) => WorkoutTemplate(
    id: m['id'] as int?,
    name: m['name'] as String,
    splitName: m['split_name'] as String,
    notes: m['notes'] as String?,
    setCount: (m['set_count'] as int?) ?? 0,
    exerciseCount: (m['exercise_count'] as int?) ?? 0,
  );

  WorkoutTemplate copyWith({String? name, String? splitName, String? notes}) =>
      WorkoutTemplate(
        id: id,
        name: name ?? this.name,
        splitName: splitName ?? this.splitName,
        notes: notes ?? this.notes,
        setCount: setCount,
        exerciseCount: exerciseCount,
      );
}

/// One planned set inside a template. [targetWeight] is in kilograms, like
/// every stored weight.
class TemplateSet {
  final int? id;
  final int? templateId; // null while a new template is still being built
  final int exerciseId;
  final int setNumber;
  final int targetReps;
  final double targetWeight;
  final bool isWarmup;

  /// Only populated by joined queries; never written to the database.
  final String? exerciseName;

  const TemplateSet({
    this.id,
    this.templateId,
    required this.exerciseId,
    required this.setNumber,
    required this.targetReps,
    required this.targetWeight,
    this.isWarmup = false,
    this.exerciseName,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'template_id': templateId,
    'exercise_id': exerciseId,
    'set_number': setNumber,
    'target_reps': targetReps,
    'target_weight': targetWeight,
    'is_warmup': isWarmup ? 1 : 0,
  };

  factory TemplateSet.fromMap(Map<String, Object?> m) => TemplateSet(
    id: m['id'] as int?,
    templateId: m['template_id'] as int?,
    exerciseId: m['exercise_id'] as int,
    setNumber: m['set_number'] as int,
    targetReps: m['target_reps'] as int,
    targetWeight: (m['target_weight'] as num).toDouble(),
    isWarmup: ((m['is_warmup'] as int?) ?? 0) == 1,
    exerciseName: m['exercise_name'] as String?,
  );

  TemplateSet copyWith({
    int? setNumber,
    int? targetReps,
    double? targetWeight,
    bool? isWarmup,
  }) => TemplateSet(
    id: id,
    templateId: templateId,
    exerciseId: exerciseId,
    setNumber: setNumber ?? this.setNumber,
    targetReps: targetReps ?? this.targetReps,
    targetWeight: targetWeight ?? this.targetWeight,
    isWarmup: isWarmup ?? this.isWarmup,
    exerciseName: exerciseName,
  );
}