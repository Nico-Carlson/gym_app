// lib/data/app_database.dart
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'seed_exercises.dart';

/// Opens the SQLite database, creates the schema and runs migrations.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const _dbName = 'gym_tracker.db';

  /// v1: exercises, workouts, sets
  /// v2: sets.completed, templates, template_sets
  /// v3: sets.rir, exercises.rep_min, exercises.rep_max
  /// v4: workouts.ended_at (timer), exercises.bodyweight (pull-ups, dips)
  /// v5: exercise_muscles (muscle tags), exercises.equipment / bw_factor,
  ///     sets.is_warmup, template_sets.is_warmup, body_weights (weight log)
  /// v6: workouts.template_id, workouts.is_deload (template targets, deload)
  static const _dbVersion = 6;

  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Fresh install: creates the latest schema directly (v6).
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        default_split TEXT NOT NULL,
        rep_min INTEGER NOT NULL DEFAULT 8,
        rep_max INTEGER NOT NULL DEFAULT 12,
        bodyweight INTEGER NOT NULL DEFAULT 0,
        bw_factor REAL NOT NULL DEFAULT 1.0,
        equipment TEXT NOT NULL DEFAULT 'other'
      )
    ''');
    await db.execute('''
      CREATE TABLE workouts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date INTEGER NOT NULL,
        split_name TEXT NOT NULL,
        notes TEXT,
        ended_at INTEGER,
        template_id INTEGER
          REFERENCES templates(id) ON DELETE SET NULL,
        is_deload INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        workout_id INTEGER NOT NULL
          REFERENCES workouts(id) ON DELETE CASCADE,
        exercise_id INTEGER NOT NULL
          REFERENCES exercises(id) ON DELETE RESTRICT,
        set_number INTEGER NOT NULL,
        reps INTEGER NOT NULL,
        weight REAL NOT NULL,
        completed INTEGER NOT NULL DEFAULT 1,
        rir INTEGER,
        is_warmup INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX idx_sets_workout ON sets(workout_id)');
    await db.execute('CREATE INDEX idx_sets_exercise ON sets(exercise_id)');
    await db.execute('CREATE INDEX idx_workouts_date ON workouts(date)');

    await _createTemplateTables(db, withWarmup: true);
    await _createV5Tables(db);
    await applySeedTags(db, insertMissing: true);
  }

  /// Upgrades an existing database step by step. User data is preserved.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Every existing set was really performed, so it defaults to completed.
      await db.execute(
        'ALTER TABLE sets ADD COLUMN completed INTEGER NOT NULL DEFAULT 1',
      );
      await _createTemplateTables(db, withWarmup: false);
    }
    if (oldVersion < 3) {
      // RIR is optional (NULL = not logged); rep range defaults to 8-12.
      await db.execute('ALTER TABLE sets ADD COLUMN rir INTEGER');
      await db.execute(
        'ALTER TABLE exercises ADD COLUMN rep_min INTEGER NOT NULL DEFAULT 8',
      );
      await db.execute(
        'ALTER TABLE exercises ADD COLUMN rep_max INTEGER NOT NULL DEFAULT 12',
      );
    }
    if (oldVersion < 4) {
      // ended_at NULL = still in progress or finished before the timer existed.
      await db.execute('ALTER TABLE workouts ADD COLUMN ended_at INTEGER');
      await db.execute(
        'ALTER TABLE exercises ADD COLUMN bodyweight INTEGER NOT NULL DEFAULT 0',
      );
      // The two starter bodyweight lifts (names compare case-insensitively).
      await db.execute(
        "UPDATE exercises SET bodyweight = 1 WHERE name IN ('Pull-Up', 'Dips')",
      );
    }
    if (oldVersion < 5) {
      await db.execute(
        "ALTER TABLE exercises ADD COLUMN equipment TEXT NOT NULL DEFAULT 'other'",
      );
      // 1.0 keeps today's behaviour for existing bodyweight lifts (full body
      // weight counts); the seed list then sets the right fraction by name.
      await db.execute(
        'ALTER TABLE exercises ADD COLUMN bw_factor REAL NOT NULL DEFAULT 1.0',
      );
      // Every existing set stays a working set; the user flags warm-ups later.
      await db.execute(
        'ALTER TABLE sets ADD COLUMN is_warmup INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE template_sets ADD COLUMN is_warmup INTEGER NOT NULL DEFAULT 0',
      );
      await _createV5Tables(db);
      // Tag the exercises the user already has (by name) and add the starters
      // they do not have yet. Custom exercises stay untagged ("Unassigned").
      await applySeedTags(db, insertMissing: true);
    }
    if (oldVersion < 6) {
      // NULL template_id = blank workout (or template since deleted).
      // is_deload 0 = normal session. Existing workouts keep both defaults.
      await db.execute(
        'ALTER TABLE workouts ADD COLUMN template_id INTEGER '
            'REFERENCES templates(id) ON DELETE SET NULL',
      );
      await db.execute(
        'ALTER TABLE workouts ADD COLUMN is_deload INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// Shared by onCreate (fresh install) and the v1 -> v2 migration. The
  /// migration path creates the v2 shape; v5 then adds `is_warmup` itself.
  Future<void> _createTemplateTables(
      Database db, {
        required bool withWarmup,
      }) async {
    await db.execute('''
      CREATE TABLE templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        split_name TEXT NOT NULL,
        notes TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE template_sets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        template_id INTEGER NOT NULL
          REFERENCES templates(id) ON DELETE CASCADE,
        exercise_id INTEGER NOT NULL
          REFERENCES exercises(id) ON DELETE RESTRICT,
        set_number INTEGER NOT NULL,
        target_reps INTEGER NOT NULL,
        target_weight REAL NOT NULL
        ${withWarmup ? ', is_warmup INTEGER NOT NULL DEFAULT 0' : ''}
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_template_sets_template ON template_sets(template_id)',
    );
  }

  /// New tables of schema v5: muscle tags and the body weight log.
  Future<void> _createV5Tables(Database db) async {
    // One row per (exercise, muscle). role = 'primary' counts 1.0 per set,
    // 'secondary' 0.5 (see kPrimaryMuscleWeight / kSecondaryMuscleWeight).
    await db.execute('''
      CREATE TABLE exercise_muscles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        exercise_id INTEGER NOT NULL
          REFERENCES exercises(id) ON DELETE CASCADE,
        muscle TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role IN ('primary', 'secondary')),
        UNIQUE (exercise_id, muscle)
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_exercise_muscles_exercise '
          'ON exercise_muscles(exercise_id)',
    );
    // Dated body weight entries (kg). Not used by the UI until step 8c.
    await db.execute('''
      CREATE TABLE body_weights (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date INTEGER NOT NULL,
        weight_kg REAL NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_body_weights_date ON body_weights(date)');
  }

  /// Matches [kSeedExercises] to the exercises table BY NAME (names are
  /// case-insensitive).
  ///
  ///  * Exercise exists and has no muscle tags yet: writes its tags, equipment
  ///    and body-weight fraction (an existing bodyweight flag is never
  ///    cleared). Name, split and rep range are left alone.
  ///  * Exercise exists and is already tagged: skipped, so it is safe to call
  ///    more than once and never overwrites the user's own edits.
  ///  * Exercise is missing: inserted when [insertMissing] is true.
  ///
  /// Works on a Database or a Transaction (the backup import uses it too).
  static Future<void> applySeedTags(
      DatabaseExecutor db, {
        required bool insertMissing,
      }) async {
    for (final s in kSeedExercises) {
      final found = await db.query(
        'exercises',
        columns: ['id'],
        where: 'name = ?',
        whereArgs: [s.name],
        limit: 1,
      );
      final int id;
      if (found.isEmpty) {
        if (!insertMissing) continue;
        id = await db.insert('exercises', s.toRow());
      } else {
        id = found.first['id'] as int;
        final tagged = await db.query(
          'exercise_muscles',
          columns: ['id'],
          where: 'exercise_id = ?',
          whereArgs: [id],
          limit: 1,
        );
        if (tagged.isNotEmpty) continue;
        await db.rawUpdate(
          'UPDATE exercises SET equipment = ?, bw_factor = ?, '
              'bodyweight = CASE WHEN bodyweight = 1 THEN 1 ELSE ? END '
              'WHERE id = ?',
          [s.equipment.name, s.bwFactor, s.bodyweight ? 1 : 0, id],
        );
      }
      for (final m in s.primary) {
        await db.insert('exercise_muscles', {
          'exercise_id': id,
          'muscle': m.name,
          'role': 'primary',
        });
      }
      for (final m in s.secondary) {
        await db.insert('exercise_muscles', {
          'exercise_id': id,
          'muscle': m.name,
          'role': 'secondary',
        });
      }
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}