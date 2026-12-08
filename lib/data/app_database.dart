// lib/data/app_database.dart
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Opens the SQLite database, creates the schema and runs migrations.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const _dbName = 'gym_tracker.db';

  /// v1: exercises, workouts, sets
  /// v2: sets.completed, templates, template_sets
  /// v3: sets.rir, exercises.rep_min, exercises.rep_max
  /// v4: workouts.ended_at (timer), exercises.bodyweight (pull-ups, dips)
  static const _dbVersion = 4;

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

  /// Fresh install: creates the latest schema directly (v4).
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE COLLATE NOCASE,
        default_split TEXT NOT NULL,
        rep_min INTEGER NOT NULL DEFAULT 8,
        rep_max INTEGER NOT NULL DEFAULT 12,
        bodyweight INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE workouts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date INTEGER NOT NULL,
        split_name TEXT NOT NULL,
        notes TEXT,
        ended_at INTEGER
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
        rir INTEGER
      )
    ''');
    await db.execute('CREATE INDEX idx_sets_workout ON sets(workout_id)');
    await db.execute('CREATE INDEX idx_sets_exercise ON sets(exercise_id)');
    await db.execute('CREATE INDEX idx_workouts_date ON workouts(date)');

    await _createTemplateTables(db);
    await _seedExercises(db);
  }

  /// Upgrades an existing database step by step. User data is preserved.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Every existing set was really performed, so it defaults to completed.
      await db.execute(
        'ALTER TABLE sets ADD COLUMN completed INTEGER NOT NULL DEFAULT 1',
      );
      await _createTemplateTables(db);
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
  }

  /// Shared by onCreate (fresh install) and the v1 -> v2 migration.
  Future<void> _createTemplateTables(Database db) async {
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
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_template_sets_template ON template_sets(template_id)',
    );
  }

  /// Inserts the starter exercises on a fresh install.
  Future<void> _seedExercises(Database db) async {
    const seed = <String, List<String>>{
      'Push': [
        'Bench Press',
        'Incline Dumbbell Press',
        'Overhead Press',
        'Lateral Raise',
        'Triceps Pushdown',
        'Dips',
      ],
      'Pull': [
        'Deadlift',
        'Barbell Row',
        'Pull-Up',
        'Lat Pulldown',
        'Face Pull',
        'Barbell Curl',
      ],
      'Legs': [
        'Squat',
        'Romanian Deadlift',
        'Leg Press',
        'Leg Curl',
        'Leg Extension',
        'Calf Raise',
      ],
    };
    final batch = db.batch();
    seed.forEach((split, names) {
      for (final name in names) {
        batch.insert('exercises', {
          'name': name,
          'default_split': split,
          'bodyweight': (name == 'Pull-Up' || name == 'Dips') ? 1 : 0,
        });
      }
    });
    await batch.commit(noResult: true);
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
