// lib/data/workout_repository.dart
import 'package:sqflite/sqflite.dart';

import '../alternatives.dart';
import '../metrics.dart';
import '../models/body_weight.dart';
import '../models/exercise.dart';
import '../muscles.dart';
import '../models/set_log.dart';
import '../models/workout.dart';
import '../models/workout_template.dart';
import '../overload.dart';
import '../session_stats.dart';
import 'app_database.dart';

class PersonalRecord {
  final int exerciseId;
  final String exerciseName;
  final double maxWeight;
  final double bestEstimated1RM;

  const PersonalRecord({
    required this.exerciseId,
    required this.exerciseName,
    required this.maxWeight,
    required this.bestEstimated1RM,
  });
}

/// All database access lives here so widgets never touch SQL.
///
/// Rule: anything that measures performance (records, volume, "last time")
/// only counts sets with completed = 1. Planned template sets are completed = 0
/// until the user ticks them off. Warm-up sets (is_warmup = 1) never count.
class WorkoutRepository {
  WorkoutRepository({AppDatabase? database})
      : _appDb = database ?? AppDatabase.instance;

  final AppDatabase _appDb;
  Future<Database> get _db => _appDb.database;

  // ---------------------------------------------------------------- exercises

  /// Exercises A to Z, each with its muscle tags attached.
  Future<List<Exercise>> getExercises({String? split}) async {
    final db = await _db;
    final rows = await db.query(
      'exercises',
      where: split == null ? null : 'default_split = ?',
      whereArgs: split == null ? null : [split],
      orderBy: 'name COLLATE NOCASE',
    );
    final primary = <int, List<Muscle>>{};
    final secondary = <int, List<Muscle>>{};
    final tagRows = await db.query('exercise_muscles', orderBy: 'id');
    for (final r in tagRows) {
      final m = Muscle.fromName(r['muscle'] as String?);
      if (m == null) continue;
      final target = r['role'] == 'primary' ? primary : secondary;
      (target[r['exercise_id'] as int] ??= []).add(m);
    }
    return rows.map((r) {
      final e = Exercise.fromMap(r);
      return e.copyWith(
        primaryMuscles: primary[e.id] ?? const <Muscle>[],
        secondaryMuscles: secondary[e.id] ?? const <Muscle>[],
      );
    }).toList();
  }

  /// Replaces an exercise's muscle tags. A muscle listed as primary is never
  /// also stored as secondary.
  Future<void> _writeMuscles(
      DatabaseExecutor db,
      int exerciseId,
      List<Muscle> primary,
      List<Muscle> secondary,
      ) async {
    await db.delete(
      'exercise_muscles',
      where: 'exercise_id = ?',
      whereArgs: [exerciseId],
    );
    final seen = <Muscle>{};
    for (final m in primary) {
      if (!seen.add(m)) continue;
      await db.insert('exercise_muscles', {
        'exercise_id': exerciseId,
        'muscle': m.name,
        'role': 'primary',
      });
    }
    for (final m in secondary) {
      if (!seen.add(m)) continue;
      await db.insert('exercise_muscles', {
        'exercise_id': exerciseId,
        'muscle': m.name,
        'role': 'secondary',
      });
    }
  }

  /// Returns the new id. Throws a DatabaseException if the name already exists
  /// (case-insensitive), which the UI can surface as "already exists". Muscle
  /// tags on [e] (if any) are saved too.
  Future<int> addExercise(Exercise e) async {
    final db = await _db;
    return db.transaction((txn) async {
      final id = await txn.insert('exercises', e.toMap()..remove('id'));
      await _writeMuscles(txn, id, e.primaryMuscles, e.secondaryMuscles);
      return id;
    });
  }

  /// Saves name, split, rep range and the bodyweight flag. It deliberately
  /// does NOT touch equipment, body-weight fraction or muscle tags: use
  /// [setExerciseProfile] for those, so editing an exercise from a screen
  /// that does not know about them can never wipe them.
  Future<void> updateExercise(Exercise e) async {
    final db = await _db;
    await db.update(
      'exercises',
      {
        'name': e.name,
        'default_split': e.defaultSplit,
        'rep_min': e.repMin,
        'rep_max': e.repMax,
        'bodyweight': e.bodyweight ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [e.id],
    );
  }

  /// Saves equipment, body-weight fraction and muscle tags for one exercise.
  Future<void> setExerciseProfile(
      int id, {
        required Equipment equipment,
        required double bwFactor,
        required List<Muscle> primary,
        required List<Muscle> secondary,
      }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'exercises',
        {'equipment': equipment.name, 'bw_factor': bwFactor},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _writeMuscles(txn, id, primary, secondary);
    });
  }

  /// Returns false if the exercise is referenced by logged sets or by a
  /// template (RESTRICT).
  Future<bool> deleteExercise(int id) async {
    final db = await _db;
    try {
      await db.delete('exercises', where: 'id = ?', whereArgs: [id]);
      return true;
    } on DatabaseException {
      return false;
    }
  }

  // ----------------------------------------------------------------- workouts

  Future<int> createWorkout(Workout w) async {
    final db = await _db;
    return db.insert('workouts', w.toMap()..remove('id'));
  }

  /// Saves date, split, notes and end time. Template link and deload flag
  /// are NOT written here (see [setWorkoutDeload]), so a caller that rebuilds
  /// a Workout without them can never clear them.
  Future<void> updateWorkout(Workout w) async {
    final db = await _db;
    final map = w.toMap()
      ..remove('id')
      ..remove('template_id')
      ..remove('is_deload');
    await db.update('workouts', map, where: 'id = ?', whereArgs: [w.id]);
  }

  /// Sets are removed too (ON DELETE CASCADE).
  Future<void> deleteWorkout(int id) async {
    final db = await _db;
    await db.delete('workouts', where: 'id = ?', whereArgs: [id]);
  }

  Future<Workout?> getWorkout(int id) async {
    final db = await _db;
    final rows = await db.query('workouts', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Workout.fromMap(rows.first);
  }

  /// Newest first. For the history screen.
  Future<List<Workout>> getWorkouts({int? limit}) async {
    final db = await _db;
    final rows = await db.query(
      'workouts',
      orderBy: 'date DESC, id DESC',
      limit: limit,
    );
    return rows.map(Workout.fromMap).toList();
  }

  /// Duplicates a past workout (same split and completed sets) dated now.
  /// Returns the new workout id. Kept for completeness; the UI uses templates.
  Future<int> copyWorkout(int sourceId) async {
    final db = await _db;
    return db.transaction((txn) async {
      final src = await txn.query(
        'workouts',
        where: 'id = ?',
        whereArgs: [sourceId],
      );
      if (src.isEmpty) throw StateError('Workout $sourceId not found');
      final original = Workout.fromMap(src.first);

      final newId = await txn.insert('workouts', {
        'date': DateTime.now().millisecondsSinceEpoch,
        'split_name': original.splitName,
        'notes': null,
      });

      final sets = await txn.query(
        'sets',
        where: 'workout_id = ? AND completed = 1',
        whereArgs: [sourceId],
        orderBy: 'id',
      );
      for (final s in sets) {
        await txn.insert('sets', {
          'workout_id': newId,
          'exercise_id': s['exercise_id'],
          'set_number': s['set_number'],
          'reps': s['reps'],
          'weight': s['weight'],
          'completed': 1,
          'is_warmup': s['is_warmup'],
        });
      }
      return newId;
    });
  }

  // --------------------------------------------------------------------- sets

  /// Appends a set to the exercise within a workout, auto-numbering it.
  /// [rir] is the optional reps in reserve.
  Future<int> addSet({
    required int workoutId,
    required int exerciseId,
    required int reps,
    required double weight,
    bool completed = true,
    int? rir,
    bool isWarmup = false,
  }) async {
    final db = await _db;
    return db.transaction((txn) async {
      final r = await txn.rawQuery(
        'SELECT COALESCE(MAX(set_number), 0) + 1 AS next '
            'FROM sets WHERE workout_id = ? AND exercise_id = ?',
        [workoutId, exerciseId],
      );
      final next = r.first['next'] as int;
      return txn.insert('sets', {
        'workout_id': workoutId,
        'exercise_id': exerciseId,
        'set_number': next,
        'reps': reps,
        'weight': weight,
        'completed': completed ? 1 : 0,
        'rir': rir,
        'is_warmup': isWarmup ? 1 : 0,
      });
    });
  }

  /// Also used to tick a planned set off: pass a copy with completed: true.
  Future<void> updateSet(SetLog s) async {
    final db = await _db;
    await db.update('sets', s.toMap(), where: 'id = ?', whereArgs: [s.id]);
  }

  Future<void> deleteSet(int id) async {
    final db = await _db;
    await db.delete('sets', where: 'id = ?', whereArgs: [id]);
  }

  /// Re-insert a deleted set (for the undo snackbar).
  Future<int> restoreSet(SetLog s) async {
    final db = await _db;
    return db.insert('sets', s.toMap()..remove('id'));
  }

  /// Removes planned sets that were never ticked off (used when finishing a
  /// workout that was started from a template).
  Future<void> deleteIncompleteSets(int workoutId) async {
    final db = await _db;
    await db.delete(
      'sets',
      where: 'workout_id = ? AND completed = 0',
      whereArgs: [workoutId],
    );
  }

  /// All sets of a workout, planned and completed, in entry order. Pass
  /// [onlyCompleted] for statistics.
  Future<List<SetLog>> getSetsForWorkout(
      int workoutId, {
        bool onlyCompleted = false,
      }) async {
    final db = await _db;
    final filter = onlyCompleted ? 'AND s.completed = 1' : '';
    final rows = await db.rawQuery(
      '''
      SELECT s.*, e.name AS exercise_name
      FROM sets s JOIN exercises e ON e.id = s.exercise_id
      WHERE s.workout_id = ? $filter
      ORDER BY s.id
    ''',
      [workoutId],
    );
    return rows.map(SetLog.fromMap).toList();
  }

  /// Moves a workout's unticked sets from one exercise to another. Reps are
  /// kept; weights come from [lastWeights] (see [swapWeights]). Completed sets
  /// stay with the original exercise.
  Future<void> swapPlannedSets({
    required int workoutId,
    required int fromId,
    required int toId,
    required List<double> lastWeights,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      final planned = await txn.query(
        'sets',
        where: 'workout_id = ? AND exercise_id = ? AND completed = 0',
        whereArgs: [workoutId, fromId],
        orderBy: 'id',
      );
      final r = await txn.rawQuery(
        'SELECT COALESCE(MAX(set_number), 0) + 1 AS next '
            'FROM sets WHERE workout_id = ? AND exercise_id = ?',
        [workoutId, toId],
      );
      var next = r.first['next'] as int;
      final weights = swapWeights(
        [for (final s in planned) s['is_warmup'] == 1],
        lastWeights,
      );
      for (var i = 0; i < planned.length; i++) {
        await txn.update(
          'sets',
          {'exercise_id': toId, 'set_number': next++, 'weight': weights[i]},
          where: 'id = ?',
          whereArgs: [planned[i]['id']],
        );
      }
    });
  }

  // ------------------------------------------------------ progressive overload

  /// Completed sets from the most recent earlier session that included this
  /// exercise. Powers the "Last: 135 x 8, 135 x 8, 135 x 6" hint.
  Future<List<SetLog>> lastSessionSets(
      int exerciseId, {
        int? excludeWorkoutId,
      }) async {
    final db = await _db;
    final exclude = excludeWorkoutId == null ? '' : 'AND w.id != ?';
    final args = <Object>[
      exerciseId,
      exerciseId,
      ?excludeWorkoutId,
    ];
    final rows = await db.rawQuery('''
      SELECT s.*, e.name AS exercise_name
      FROM sets s JOIN exercises e ON e.id = s.exercise_id
      WHERE s.exercise_id = ? AND s.completed = 1 AND s.is_warmup = 0
        AND s.workout_id = (
          SELECT w.id FROM workouts w
          JOIN sets s2 ON s2.workout_id = w.id
          WHERE w.is_deload = 0 AND s2.exercise_id = ? AND s2.completed = 1
            AND s2.is_warmup = 0 $exclude
          ORDER BY w.date DESC, w.id DESC
          LIMIT 1
        )
      ORDER BY s.set_number
    ''', args);
    return rows.map(SetLog.fromMap).toList();
  }

  /// Heaviest weight and best estimated 1RM per exercise (completed sets only).
  /// [bodyKg] is the lifter's body weight in kg, added to bodyweight lifts.
  Future<List<PersonalRecord>> personalRecords({double bodyKg = 0}) async {
    final db = await _db;
    // Bodyweight lifts store only the added load; add body weight x the
    // exercise's bw_factor to get the load actually moved. bodyKg is a double,
    // so inlining it is safe.
    final load =
        '(s.weight + CASE WHEN e.bodyweight = 1 THEN $bodyKg * e.bw_factor ELSE 0 END)';
    final rows = await db.rawQuery('''
      SELECT e.id AS exercise_id, e.name AS exercise_name,
             MAX($load) AS max_weight,
             MAX(CASE WHEN s.reps <= 1 THEN $load
                      ELSE $load * (1 + s.reps / 30.0) END) AS best_1rm
      FROM sets s JOIN exercises e ON e.id = s.exercise_id
      WHERE s.completed = 1 AND s.is_warmup = 0
      GROUP BY e.id
      ORDER BY e.name COLLATE NOCASE
    ''');
    return rows
        .map(
          (r) => PersonalRecord(
        exerciseId: r['exercise_id'] as int,
        exerciseName: r['exercise_name'] as String,
        maxWeight: (r['max_weight'] as num).toDouble(),
        bestEstimated1RM: (r['best_1rm'] as num).toDouble(),
      ),
    )
        .toList();
  }

  /// Total volume (weight x reps) per workout for one exercise, oldest first.
  Future<List<({DateTime date, double volume})>> volumeHistory(
      int exerciseId, {
        double bodyKg = 0,
      }) async {
    final db = await _db;
    // Bodyweight lifts store only the added load; add body weight x the
    // exercise's bw_factor to get the load actually moved. bodyKg is a double,
    // so inlining it is safe.
    final load =
        '(s.weight + CASE WHEN e.bodyweight = 1 THEN $bodyKg * e.bw_factor ELSE 0 END)';
    final rows = await db.rawQuery(
      '''
      SELECT w.date AS date, SUM($load * s.reps) AS volume
      FROM sets s JOIN workouts w ON w.id = s.workout_id
      JOIN exercises e ON e.id = s.exercise_id
      WHERE s.exercise_id = ? AND s.completed = 1 AND s.is_warmup = 0
      GROUP BY w.id
      ORDER BY w.date
    ''',
      [exerciseId],
    );
    return rows
        .map(
          (r) => (
      date: DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
      volume: (r['volume'] as num).toDouble(),
      ),
    )
        .toList();
  }

  /// Every completed set joined with its workout and exercise, oldest first.
  /// Warm-ups are included (the Data view lists them); [computeMetrics]
  /// leaves them out of every KPI.
  /// Feeds the metrics engine (all KPI maths happens in Dart, not SQL).
  ///
  /// The weight column is the load moved: for bodyweight lifts it already
  /// includes [bodyKg], so the metrics engine needs no special case.
  Future<List<MetricSet>> metricSets({double bodyKg = 0}) async {
    final db = await _db;
    // Bodyweight lifts store only the added load; add body weight x the
    // exercise's bw_factor to get the load actually moved. bodyKg is a double,
    // so inlining it is safe.
    final load =
        '(s.weight + CASE WHEN e.bodyweight = 1 THEN $bodyKg * e.bw_factor ELSE 0 END)';
    final rows = await db.rawQuery('''
      SELECT s.workout_id, w.date, w.split_name, s.exercise_id,
             e.name AS exercise_name, s.set_number, s.reps,
             $load AS weight, s.rir, s.is_warmup
      FROM sets s
      JOIN workouts w ON w.id = s.workout_id
      JOIN exercises e ON e.id = s.exercise_id
      WHERE s.completed = 1
      ORDER BY w.date, w.id, s.id
    ''');
    return rows.map(MetricSet.fromMap).toList();
  }

  /// Start and end time of every workout that has at least one completed set.
  /// Feeds the session length and weekday charts.
  Future<List<SessionTiming>> workoutTimings() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT w.id AS workout_id, w.date AS start_ms, w.ended_at AS end_ms
      FROM workouts w
      WHERE EXISTS (
        SELECT 1 FROM sets s WHERE s.workout_id = w.id AND s.completed = 1
      )
      ORDER BY w.date
    ''');
    return [
      for (final r in rows)
        (
        workoutId: r['workout_id'] as int,
        start: DateTime.fromMillisecondsSinceEpoch(r['start_ms'] as int),
        end: r['end_ms'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r['end_ms'] as int),
        ),
    ];
  }

  // ---------------------------------------------------------------- templates

  /// Templates with their set/exercise counts, A to Z.
  Future<List<WorkoutTemplate>> getTemplates() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT t.*,
        (SELECT COUNT(*) FROM template_sets
           WHERE template_id = t.id) AS set_count,
        (SELECT COUNT(DISTINCT exercise_id) FROM template_sets
           WHERE template_id = t.id) AS exercise_count
      FROM templates t
      ORDER BY t.name COLLATE NOCASE
    ''');
    return rows.map(WorkoutTemplate.fromMap).toList();
  }

  Future<List<TemplateSet>> getTemplateSets(int templateId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT ts.*, e.name AS exercise_name
      FROM template_sets ts JOIN exercises e ON e.id = ts.exercise_id
      WHERE ts.template_id = ?
      ORDER BY ts.id
    ''',
      [templateId],
    );
    return rows.map(TemplateSet.fromMap).toList();
  }

  Future<void> _insertTemplateSets(
      Transaction txn,
      int templateId,
      List<TemplateSet> sets,
      ) async {
    for (final s in sets) {
      await txn.insert('template_sets', {
        'template_id': templateId,
        'exercise_id': s.exerciseId,
        'set_number': s.setNumber,
        'target_reps': s.targetReps,
        'target_weight': s.targetWeight,
        'is_warmup': s.isWarmup ? 1 : 0,
      });
    }
  }

  /// Returns the new template id. Throws a DatabaseException if the name is
  /// already used (case-insensitive).
  Future<int> createTemplate(WorkoutTemplate t, List<TemplateSet> sets) async {
    final db = await _db;
    return db.transaction((txn) async {
      final id = await txn.insert('templates', t.toMap()..remove('id'));
      await _insertTemplateSets(txn, id, sets);
      return id;
    });
  }

  /// Replaces the template's details and all of its sets.
  Future<void> updateTemplate(WorkoutTemplate t, List<TemplateSet> sets) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'templates',
        t.toMap(),
        where: 'id = ?',
        whereArgs: [t.id],
      );
      await txn.delete(
        'template_sets',
        where: 'template_id = ?',
        whereArgs: [t.id],
      );
      await _insertTemplateSets(txn, t.id!, sets);
    });
  }

  /// Its sets are removed too (ON DELETE CASCADE).
  Future<void> deleteTemplate(int id) async {
    final db = await _db;
    await db.delete('templates', where: 'id = ?', whereArgs: [id]);
  }

  /// "Save as template" from a past workout: copies its completed sets as
  /// targets. Returns the new template id; throws a DatabaseException if the
  /// name is already used.
  Future<int> createTemplateFromWorkout(int workoutId, String name) async {
    final db = await _db;
    return db.transaction((txn) async {
      final w = await txn.query(
        'workouts',
        where: 'id = ?',
        whereArgs: [workoutId],
      );
      if (w.isEmpty) throw StateError('Workout $workoutId not found');

      final templateId = await txn.insert('templates', {
        'name': name,
        'split_name': w.first['split_name'],
        'notes': null,
      });

      final sets = await txn.query(
        'sets',
        where: 'workout_id = ? AND completed = 1',
        whereArgs: [workoutId],
        orderBy: 'id',
      );
      for (final s in sets) {
        await txn.insert('template_sets', {
          'template_id': templateId,
          'exercise_id': s['exercise_id'],
          'set_number': s['set_number'],
          'target_reps': s['reps'],
          'target_weight': s['weight'],
          'is_warmup': s['is_warmup'],
        });
      }
      return templateId;
    });
  }

  /// Starts a workout dated now, pre-filled from the template as PLANNED sets
  /// (completed = 0). A working set takes its target from [targets] (keyed by
  /// exercise id and set number, see templateTargets in overload.dart); any
  /// set without one keeps the template's own values. Returns the new id.
  Future<int> startWorkoutFromTemplate(
      int templateId, {
        Map<(int, int), SuggestedSet> targets = const {},
      }) async {
    final db = await _db;
    return db.transaction((txn) async {
      final t = await txn.query(
        'templates',
        where: 'id = ?',
        whereArgs: [templateId],
      );
      if (t.isEmpty) throw StateError('Template $templateId not found');

      final workoutId = await txn.insert('workouts', {
        'date': DateTime.now().millisecondsSinceEpoch,
        'split_name': t.first['split_name'],
        'notes': null,
        'template_id': templateId,
        'is_deload': 0,
      });

      final sets = await txn.query(
        'template_sets',
        where: 'template_id = ?',
        whereArgs: [templateId],
        orderBy: 'id',
      );
      for (final s in sets) {
        final key = (s['exercise_id'] as int, s['set_number'] as int);
        final target = s['is_warmup'] == 1 ? null : targets[key];
        await txn.insert('sets', {
          'workout_id': workoutId,
          'exercise_id': s['exercise_id'],
          'set_number': s['set_number'],
          'reps': target?.reps ?? s['target_reps'],
          'weight': target?.weightKg ?? s['target_weight'],
          'completed': 0,
          'is_warmup': s['is_warmup'],
        });
      }
      return workoutId;
    });
  }

  /// Turns a workout's deload flag on or off.
  Future<void> setWorkoutDeload(int workoutId, bool on) async {
    final db = await _db;
    await db.update(
      'workouts',
      {'is_deload': on ? 1 : 0},
      where: 'id = ?',
      whereArgs: [workoutId],
    );
  }

  /// Re-targets the UNTICKED working sets of a template workout. A planned set
  /// is matched by exercise and set number: it takes its entry in [targets],
  /// else the template's own values. Ticked sets, warm-ups and planned sets
  /// with no matching template set are left alone.
  Future<void> applyTemplateTargets({
    required int workoutId,
    required int templateId,
    required Map<(int, int), SuggestedSet> targets,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'template_sets',
        where: 'template_id = ? AND is_warmup = 0',
        whereArgs: [templateId],
      );
      final template = <(int, int), Map<String, Object?>>{};
      for (final r in rows) {
        template[(r['exercise_id'] as int, r['set_number'] as int)] = r;
      }

      final planned = await txn.query(
        'sets',
        where: 'workout_id = ? AND completed = 0 AND is_warmup = 0',
        whereArgs: [workoutId],
      );
      for (final p in planned) {
        final key = (p['exercise_id'] as int, p['set_number'] as int);
        final target = targets[key];
        if (target != null) {
          await txn.update(
            'sets',
            {'reps': target.reps, 'weight': target.weightKg},
            where: 'id = ?',
            whereArgs: [p['id']],
          );
          continue;
        }
        final tr = template[key];
        if (tr == null) continue;
        await txn.update(
          'sets',
          {'reps': tr['target_reps'], 'weight': tr['target_weight']},
          where: 'id = ?',
          whereArgs: [p['id']],
        );
      }
    });
  }
  // -------------------------------------------------------------- body weight

  /// The whole body weight log, newest first.
  Future<List<BodyWeight>> getBodyWeights() async {
    final db = await _db;
    final rows = await db.query('body_weights', orderBy: 'date DESC, id DESC');
    return rows.map(BodyWeight.fromMap).toList();
  }

  /// Returns the new entry's id.
  Future<int> addBodyWeight(BodyWeight entry) async {
    final db = await _db;
    return db.insert('body_weights', entry.toMap()..remove('id'));
  }

  /// Saves a changed weight or date.
  Future<void> updateBodyWeight(BodyWeight entry) async {
    final db = await _db;
    await db.update(
      'body_weights',
      entry.toMap(),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
  }

  /// Removes one entry from the log.
  Future<void> deleteBodyWeight(int id) async {
    final db = await _db;
    await db.delete('body_weights', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------- export / import

  /// Full backup as a JSON-encodable map.
  Future<Map<String, Object?>> exportData() async {
    final db = await _db;
    return {
      'version': 6,
      'exportedAt': DateTime.now().toIso8601String(),
      'exercises': await db.query('exercises'),
      'exercise_muscles': await db.query('exercise_muscles'),
      'workouts': await db.query('workouts'),
      'sets': await db.query('sets'),
      'templates': await db.query('templates'),
      'template_sets': await db.query('template_sets'),
      'body_weights': await db.query('body_weights'),
    };
  }

  /// Replaces ALL existing data with the backup. Runs in one transaction, so a
  /// bad file leaves the current data untouched. Version 1 backups (no
  /// templates, no completed column) still import. Backups from before
  /// version 5 have no muscle tags, so they are tagged from the seed list by
  /// exercise name afterwards.
  Future<void> importData(Map<String, Object?> data) async {
    final db = await _db;
    await db.transaction((txn) async {
      // Children before parents.
      await txn.delete('template_sets');
      await txn.delete('templates');
      await txn.delete('sets');
      await txn.delete('workouts');
      await txn.delete('exercise_muscles');
      await txn.delete('exercises');
      await txn.delete('body_weights');
      // Parents before children.
      for (final table in [
        'exercises',
        'exercise_muscles',
        // Templates before workouts: workouts reference them.
        'templates',
        'workouts',
        'sets',
        'template_sets',
        'body_weights',
      ]) {
        final rows = (data[table] as List? ?? const [])
            .cast<Map<String, Object?>>();
        for (final row in rows) {
          await txn.insert(table, row);
        }
      }
      // A backup from before version 5 has no muscle tags: tag its exercises
      // from the seed list by name (nothing new is added).
      if (data['exercise_muscles'] == null) {
        await AppDatabase.applySeedTags(txn, insertMissing: false);
      }
    });
  }
}