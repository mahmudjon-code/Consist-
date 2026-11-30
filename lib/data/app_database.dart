import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Single local SQLite database. All personal data stays on the device.
///
/// Rules for future versions:
///  * Never drop or rewrite old tables in a migration; only add.
///  * Bump [schemaVersion] and add a step in [_onUpgrade].
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const int schemaVersion = 1;
  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;
    final dir = await getDatabasesPath();
    final db = await openDatabase(
      p.join(dir, 'consist.db'),
      version: schemaVersion,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    _db = db;
    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE settings(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )''');

    batch.execute('''
      CREATE TABLE profile(
        id INTEGER PRIMARY KEY CHECK (id = 1),
        name TEXT NOT NULL DEFAULT '',
        avatar_path TEXT
      )''');
    batch.insert('profile', {'id': 1, 'name': ''});

    // One row per calendar day. A closed day is read-only (enforced in repositories).
    batch.execute('''
      CREATE TABLE days(
        date TEXT PRIMARY KEY,
        closed INTEGER NOT NULL DEFAULT 0,
        skipped INTEGER NOT NULL DEFAULT 0,
        pct INTEGER,
        done_count INTEGER NOT NULL DEFAULT 0,
        total_count INTEGER NOT NULL DEFAULT 0,
        sleep_minutes INTEGER,
        bedtime TEXT,
        wake_time TEXT,
        mood INTEGER,
        energy INTEGER,
        note TEXT NOT NULL DEFAULT ''
      )''');

    batch.execute('''
      CREATE TABLE day_tasks(
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL REFERENCES days(date) ON DELETE CASCADE,
        title TEXT NOT NULL,
        difficulty INTEGER NOT NULL DEFAULT 1,
        category INTEGER NOT NULL DEFAULT 0,
        done INTEGER NOT NULL DEFAULT 0,
        starred INTEGER NOT NULL DEFAULT 0,
        focus_seconds INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('CREATE INDEX idx_day_tasks_date ON day_tasks(date)');

    batch.execute('''
      CREATE TABLE task_templates(
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        difficulty INTEGER NOT NULL DEFAULT 1,
        category INTEGER NOT NULL DEFAULT 0
      )''');

    batch.execute('''
      CREATE TABLE quick_tasks(
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        difficulty INTEGER NOT NULL DEFAULT 1,
        category INTEGER NOT NULL DEFAULT 0
      )''');

    batch.execute('''
      CREATE TABLE habits(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )''');
    batch.execute('''
      CREATE TABLE habit_log(
        date TEXT NOT NULL,
        habit_id TEXT NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
        PRIMARY KEY(date, habit_id)
      )''');

    batch.execute('''
      CREATE TABLE sport_exercises(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        unit TEXT NOT NULL CHECK (unit IN ('reps','min')),
        custom INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0
      )''');
    batch.execute('''
      CREATE TABLE sport_entries(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        exercise_id TEXT NOT NULL REFERENCES sport_exercises(id) ON DELETE CASCADE,
        amount REAL NOT NULL,
        created_at TEXT NOT NULL
      )''');
    batch.execute('CREATE INDEX idx_sport_entries_date ON sport_entries(date)');

    // Default settings.
    batch.insert('settings', {'key': 'accent', 'value': 'violet'});
    batch.insert('settings', {'key': 'theme', 'value': 'dark'});
    batch.insert('settings', {'key': 'lang', 'value': 'ru'});

    // Default sport exercises (amounts in reps, or minutes for timed ones).
    const exercises = [
      ['pushups', 'Push-ups', 'reps'],
      ['squats', 'Squats', 'reps'],
      ['halfpush', 'Half push-ups', 'reps'],
      ['dumbbell', 'Dumbbell lifts', 'reps'],
      ['handstand', 'Handstand', 'min'],
      ['plank', 'Plank', 'min'],
    ];
    for (var i = 0; i < exercises.length; i++) {
      batch.insert('sport_exercises', {
        'id': exercises[i][0],
        'name': exercises[i][1],
        'unit': exercises[i][2],
        'custom': 0,
        'position': i,
      });
    }

    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Future migrations go here, e.g.:
    // if (oldVersion < 2) { await db.execute('ALTER TABLE ... ADD COLUMN ...'); }
  }
}
