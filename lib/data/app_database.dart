import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local-only SQLite database for Consist.
///
/// Version 2 expands the original starter schema without deleting
/// existing user data. All schema changes must use migrations.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const int schemaVersion = 10;

  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;

    final dir = await getDatabasesPath();

    final db = await openDatabase(
      p.join(dir, 'consist.db'),
      version: schemaVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );

    _db = db;
    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    await _createTables(db);
    await _createWeeklyWorkoutTables(db);
    await _insertDefaults(db);
  }

  Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createTables(db);
      await _ensureVersion2Columns(db);
      await _insertDefaults(db);
    }
    if (oldVersion < 3) {
      await _createSkillTables(db);
    }
    if (oldVersion < 4) {
      await _createPersonalAchievementTable(db);
    }
    if (oldVersion < 5) {
      await _createSportTimedRecordsTable(db);
      await _insertAdditionalSportExercises(db);
    }
    if (oldVersion < 6) {
      await _upgradeToVersion6(db);
    }
    if (oldVersion < 7) {
      await _upgradeSportTimedRecordsDurationConstraint(db);
    }
    if (oldVersion < 8) {
      await _createWeeklyWorkoutTables(db);
    }
    if (oldVersion < 9) {
      await _upgradeWeeklyWorkoutDurations(db);
    }
    if (oldVersion < 10) {
      await _upgradeWeeklyWorkoutCheckEntries(db);
    }
  }

  /// Creates missing tables. Existing tables and rows are not replaced.
  /// Additive migration for the Consist 1.6 habits and skills system.
  /// Existing rows are preserved; no old table is dropped or rewritten.
  Future<void> _upgradeToVersion6(Database db) async {
    await _ensureColumn(db, 'habits', 'habit_type', "TEXT NOT NULL DEFAULT 'simple'");
    await _ensureColumn(db, 'habits', 'target_value', 'REAL NOT NULL DEFAULT 1');
    await _ensureColumn(db, 'habits', 'unit', "TEXT NOT NULL DEFAULT 'times'");
    await _ensureColumn(db, 'habits', 'completion_threshold', 'INTEGER NOT NULL DEFAULT 100');
    await _ensureColumn(db, 'habits', 'schedule_days', "TEXT NOT NULL DEFAULT '1,2,3,4,5,6,7'");
    await _ensureColumn(db, 'habits', 'is_paused', 'INTEGER NOT NULL DEFAULT 0');
    await _ensureColumn(db, 'habits', 'pause_until', 'TEXT');
    await _ensureColumn(db, 'habits', 'pause_started_at', 'TEXT');
    await _ensureColumn(db, 'habit_log', 'actual_value', 'REAL');
    await _ensureColumn(db, 'habit_log', 'note', "TEXT NOT NULL DEFAULT ''");

    await db.execute('''
      CREATE TABLE IF NOT EXISTS habit_daily_values (
        date TEXT NOT NULL,
        habit_id TEXT NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
        actual_value REAL NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (date, habit_id)
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_habit_daily_values_date ON habit_daily_values(date)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS habit_pause_periods (
        id TEXT PRIMARY KEY,
        habit_id TEXT NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
        started_on TEXT NOT NULL,
        ended_on TEXT
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_habit_pause_periods_habit ON habit_pause_periods(habit_id, started_on)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS habit_skill_links (
        habit_id TEXT NOT NULL REFERENCES habits(id) ON DELETE CASCADE,
        skill_id TEXT NOT NULL REFERENCES skills(id) ON DELETE CASCADE,
        created_at TEXT NOT NULL,
        PRIMARY KEY (habit_id, skill_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS skill_sessions (
        id TEXT PRIMARY KEY,
        skill_id TEXT NOT NULL REFERENCES skills(id) ON DELETE CASCADE,
        date TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL DEFAULT 0 CHECK (duration_seconds >= 0),
        started_at TEXT,
        ended_at TEXT,
        note TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT 'manual',
        source_habit_id TEXT
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_skill_sessions_skill_date ON skill_sessions(skill_id, date)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS skill_goals (
        id TEXT PRIMARY KEY,
        skill_id TEXT NOT NULL REFERENCES skills(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        goal_type TEXT NOT NULL DEFAULT 'measurable',
        target_value REAL,
        current_value REAL NOT NULL DEFAULT 0,
        unit TEXT NOT NULL DEFAULT '',
        due_date TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        created_at TEXT NOT NULL,
        completed_at TEXT
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_skill_goals_skill_status ON skill_goals(skill_id, status)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS skill_criteria (
        id TEXT PRIMARY KEY,
        skill_id TEXT NOT NULL REFERENCES skills(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        criterion_type TEXT NOT NULL DEFAULT 'result',
        weight INTEGER NOT NULL DEFAULT 0,
        required INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0,
        active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS skill_results (
        id TEXT PRIMARY KEY,
        skill_id TEXT NOT NULL REFERENCES skills(id) ON DELETE CASCADE,
        criterion_id TEXT REFERENCES skill_criteria(id) ON DELETE SET NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        evidence_url TEXT,
        achieved_at TEXT NOT NULL,
        confirmed INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_skill_results_skill_date ON skill_results(skill_id, achieved_at)');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS skill_level_history (
        id TEXT PRIMARY KEY,
        skill_id TEXT NOT NULL REFERENCES skills(id) ON DELETE CASCADE,
        level INTEGER NOT NULL,
        started_at TEXT NOT NULL,
        completed_at TEXT,
        progress_snapshot REAL NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _createTables(Database db) async {
    // App settings.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // User profile.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        name TEXT NOT NULL DEFAULT '',
        avatar_path TEXT
      )
    ''');

    // Calendar days and daily review.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS days (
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
        note TEXT NOT NULL DEFAULT '',
        summary TEXT NOT NULL DEFAULT ''
      )
    ''');

    // Tasks belonging to a specific day.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS day_tasks (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL REFERENCES days(date) ON DELETE CASCADE,
        title TEXT NOT NULL,
        difficulty INTEGER NOT NULL DEFAULT 1,
        category INTEGER NOT NULL DEFAULT 0,
        done INTEGER NOT NULL DEFAULT 0,
        starred INTEGER NOT NULL DEFAULT 0,
        focus_seconds INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0,
        minutes INTEGER NOT NULL DEFAULT 0,
        moved INTEGER NOT NULL DEFAULT 0,
        category_key TEXT,
        source_template_id TEXT,
        created_at TEXT
      )
    ''');

    // Reusable daily task templates.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS task_templates (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        difficulty INTEGER NOT NULL DEFAULT 1,
        category INTEGER NOT NULL DEFAULT 0,
        minutes INTEGER NOT NULL DEFAULT 0,
        category_key TEXT,
        position INTEGER NOT NULL DEFAULT 0,
        enabled INTEGER NOT NULL DEFAULT 1
      )
    ''');

    // Quick-add tasks.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS quick_tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        difficulty INTEGER NOT NULL DEFAULT 1,
        category INTEGER NOT NULL DEFAULT 0,
        minutes INTEGER NOT NULL DEFAULT 0,
        category_key TEXT,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Unfinished tasks carried to another day.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS carry_queue (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        difficulty INTEGER NOT NULL DEFAULT 1,
        category INTEGER NOT NULL DEFAULT 0,
        minutes INTEGER NOT NULL DEFAULT 0,
        category_key TEXT,
        starred INTEGER NOT NULL DEFAULT 0,
        source_date TEXT,
        created_at TEXT NOT NULL,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Habits.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS habits (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // A row means that a habit was completed on that date.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS habit_log (
        date TEXT NOT NULL,
        habit_id TEXT NOT NULL
          REFERENCES habits(id) ON DELETE CASCADE,
        PRIMARY KEY (date, habit_id)
      )
    ''');

    // Skill development tracks and their practice history.
    await _createSkillTables(db);

    // Sports exercises.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sport_exercises (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        unit TEXT NOT NULL CHECK (unit IN ('reps', 'min')),
        custom INTEGER NOT NULL DEFAULT 0,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Individual sports records.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sport_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        exercise_id TEXT NOT NULL
          REFERENCES sport_exercises(id) ON DELETE CASCADE,
        amount REAL NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // Timed repetition benchmarks, separate from ordinary workout volume.
    await _createSportTimedRecordsTable(db);

    // Weekly workout plan and per-set completion history.
    await _createWeeklyWorkoutTables(db);

    // Focus sessions.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS focus_sessions (
        id TEXT PRIMARY KEY,
        task_id TEXT,
        date TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL DEFAULT 0,
        started_at TEXT,
        ended_at TEXT,
        completed INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Persisted focus/timer state.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS runtime_state (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // Weekly goals.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS weekly_goals (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        target REAL NOT NULL DEFAULT 0,
        current REAL NOT NULL DEFAULT 0,
        unit TEXT NOT NULL DEFAULT '',
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL,
        active INTEGER NOT NULL DEFAULT 1,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // User-curated personal achievements.
    await _createPersonalAchievementTable(db);

    // Achievement records.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS achievements (
        id TEXT PRIMARY KEY,
        unlocked_at TEXT,
        progress REAL NOT NULL DEFAULT 0,
        unlocked INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // App metadata, including backup format version.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // Indexes for common date-based queries.
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_day_tasks_date
      ON day_tasks(date)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_sport_entries_date
      ON sport_entries(date)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_habit_log_date
      ON habit_log(date)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_focus_sessions_date
      ON focus_sessions(date)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_carry_queue_position
      ON carry_queue(position)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_weekly_goals_dates
      ON weekly_goals(start_date, end_date)
    ''');
    // Fresh installs must receive the same v6 schema as upgraded installs.
    await _upgradeToVersion6(db);

  }

  Future<void> _upgradeWeeklyWorkoutDurations(Database db) async {
    await _ensureColumn(db, 'sport_weekly_plan_items', 'duration_seconds', 'INTEGER');
    await db.execute('''
      UPDATE sport_weekly_plan_items
      SET duration_seconds = reps_count * 60
      WHERE duration_seconds IS NULL
        AND exercise_id IN (
          SELECT id FROM sport_exercises WHERE unit = 'min'
        )
    ''');
  }

  Future<void> _createWeeklyWorkoutTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sport_weekly_plan_days (
        weekday INTEGER PRIMARY KEY CHECK (weekday BETWEEN 1 AND 7),
        configured INTEGER NOT NULL DEFAULT 0 CHECK (configured IN (0, 1)),
        is_rest INTEGER NOT NULL DEFAULT 0 CHECK (is_rest IN (0, 1))
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sport_weekly_plan_items (
        id TEXT PRIMARY KEY,
        weekday INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),
        exercise_id TEXT NOT NULL REFERENCES sport_exercises(id) ON DELETE CASCADE,
        sets_count INTEGER NOT NULL CHECK (sets_count BETWEEN 1 AND 10),
        reps_count INTEGER NOT NULL CHECK (reps_count BETWEEN 1 AND 100),
        duration_seconds INTEGER,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sport_weekly_plan_checks (
        date TEXT NOT NULL,
        item_id TEXT NOT NULL REFERENCES sport_weekly_plan_items(id) ON DELETE CASCADE,
        set_number INTEGER NOT NULL CHECK (set_number BETWEEN 1 AND 10),
        completed INTEGER NOT NULL DEFAULT 0 CHECK (completed IN (0, 1)),
        PRIMARY KEY (date, item_id, set_number)
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_sport_weekly_plan_weekday ON sport_weekly_plan_items(weekday, position)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_sport_weekly_checks_date ON sport_weekly_plan_checks(date)');
    await _createWeeklyWorkoutCheckEntriesTable(db);
  }

  Future<void> _createWeeklyWorkoutCheckEntriesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sport_weekly_plan_check_entries (
        date TEXT NOT NULL,
        item_id TEXT NOT NULL,
        set_number INTEGER NOT NULL,
        entry_id INTEGER NOT NULL REFERENCES sport_entries(id) ON DELETE CASCADE,
        PRIMARY KEY (date, item_id, set_number),
        UNIQUE (entry_id)
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_weekly_check_entries_entry ON sport_weekly_plan_check_entries(entry_id)');
  }

  /// Backfills already completed plan sets into the canonical sport history.
  /// Each legacy checked set is imported exactly once and linked for future undo.
  Future<void> _upgradeWeeklyWorkoutCheckEntries(Database db) async {
    await _createWeeklyWorkoutCheckEntriesTable(db);
    final completed = await db.rawQuery('''
      SELECT
        c.date, c.item_id, c.set_number,
        i.exercise_id, i.reps_count, i.duration_seconds,
        e.unit
      FROM sport_weekly_plan_checks c
      INNER JOIN sport_weekly_plan_items i ON i.id = c.item_id
      INNER JOIN sport_exercises e ON e.id = i.exercise_id
      LEFT JOIN sport_weekly_plan_check_entries m
        ON m.date = c.date
        AND m.item_id = c.item_id
        AND m.set_number = c.set_number
      WHERE c.completed = 1 AND m.entry_id IS NULL
    ''');
    await db.transaction((txn) async {
      for (final row in completed) {
        final unit = row['unit'] as String;
        final amount = unit == 'min'
            ? ((row['duration_seconds'] as num?)?.toDouble() ??
                ((row['reps_count'] as num).toDouble() * 60)) / 60
            : (row['reps_count'] as num).toDouble();
        final date = row['date'] as String;
        final entryId = await txn.insert('sport_entries', {
          'date': date,
          'exercise_id': row['exercise_id'],
          'amount': amount,
          'created_at': '${date}T12:00:00.000',
        });
        await txn.insert('sport_weekly_plan_check_entries', {
          'date': date,
          'item_id': row['item_id'],
          'set_number': row['set_number'],
          'entry_id': entryId,
        });
      }
    });
  }

  Future<void> _createSportTimedRecordsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sport_timed_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        exercise_id TEXT NOT NULL
          REFERENCES sport_exercises(id) ON DELETE CASCADE,
        duration_seconds INTEGER NOT NULL CHECK (duration_seconds IN (30, 60, 120)),
        repetitions INTEGER NOT NULL CHECK (repetitions > 0),
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_sport_timed_records_exercise_duration
      ON sport_timed_records(exercise_id, duration_seconds, repetitions DESC)
    ''');
  }

  /// Version 7: timed repetition tests support 30, 60 and 120 seconds.
  /// Rebuild the table because SQLite cannot alter an existing CHECK constraint.
  /// Existing records are copied before the old table is replaced.
  Future<void> _upgradeSportTimedRecordsDurationConstraint(Database db) async {
    await db.execute('''
      CREATE TABLE sport_timed_records_v7 (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        exercise_id TEXT NOT NULL
          REFERENCES sport_exercises(id) ON DELETE CASCADE,
        duration_seconds INTEGER NOT NULL CHECK (duration_seconds IN (30, 60, 120)),
        repetitions INTEGER NOT NULL CHECK (repetitions > 0),
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      INSERT INTO sport_timed_records_v7
        (id, date, exercise_id, duration_seconds, repetitions, created_at)
      SELECT id, date, exercise_id, duration_seconds, repetitions, created_at
      FROM sport_timed_records
    ''');
    await db.execute('DROP TABLE sport_timed_records');
    await db.execute('ALTER TABLE sport_timed_records_v7 RENAME TO sport_timed_records');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_sport_timed_records_exercise_duration
      ON sport_timed_records(exercise_id, duration_seconds, repetitions DESC)
    ''');
  }

  Future<void> _createSkillTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS skills (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT '',
        suggested_minutes INTEGER NOT NULL DEFAULT 15,
        created_at TEXT NOT NULL,
        position INTEGER NOT NULL DEFAULT 0,
        active INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS skill_log (
        id TEXT PRIMARY KEY,
        skill_id TEXT NOT NULL REFERENCES skills(id) ON DELETE CASCADE,
        date TEXT NOT NULL,
        minutes INTEGER NOT NULL DEFAULT 0,
        note TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_skill_log_skill_date ON skill_log(skill_id, date)');
  }

  /// Adds columns missing from the original version 1 tables.
  /// This avoids dropping or recreating existing tables.
  Future<void> _ensureVersion2Columns(Database db) async {
    await _ensureColumn(
      db,
      'days',
      'summary',
      "TEXT NOT NULL DEFAULT ''",
    );

    await _ensureColumn(
      db,
      'day_tasks',
      'minutes',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(
      db,
      'day_tasks',
      'moved',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(
      db,
      'day_tasks',
      'category_key',
      'TEXT',
    );
    await _ensureColumn(
      db,
      'day_tasks',
      'source_template_id',
      'TEXT',
    );
    await _ensureColumn(
      db,
      'day_tasks',
      'created_at',
      'TEXT',
    );

    await _ensureColumn(
      db,
      'task_templates',
      'minutes',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(
      db,
      'task_templates',
      'category_key',
      'TEXT',
    );
    await _ensureColumn(
      db,
      'task_templates',
      'position',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(
      db,
      'task_templates',
      'enabled',
      'INTEGER NOT NULL DEFAULT 1',
    );

    await _ensureColumn(
      db,
      'quick_tasks',
      'minutes',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _ensureColumn(
      db,
      'quick_tasks',
      'category_key',
      'TEXT',
    );
    await _ensureColumn(
      db,
      'quick_tasks',
      'position',
      'INTEGER NOT NULL DEFAULT 0',
    );

    await _ensureColumn(
      db,
      'habits',
      'position',
      'INTEGER NOT NULL DEFAULT 0',
    );
  }

  Future<void> _createPersonalAchievementTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS personal_achievements (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        achieved_at TEXT NOT NULL,
        source_habit_id TEXT,
        source_streak INTEGER NOT NULL DEFAULT 0,
        category TEXT NOT NULL DEFAULT 'personal'
      )
    ''');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_personal_achievements_date ON personal_achievements(achieved_at)');
  }

  Future<void> _ensureColumn(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');

    final exists = columns.any(
      (row) => row['name'] == column,
    );

    if (!exists) {
      await db.execute(
        'ALTER TABLE $table ADD COLUMN $column $definition',
      );
    }
  }

  Future<void> _insertDefaults(Database db) async {
    await db.insert(
      'profile',
      {'id': 1, 'name': ''},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    const defaults = <String, String>{
      'accent': 'violet',
      'theme': 'dark',
      'lang': 'ru',
      'retention_days': '30',
      'focus_goal': '60',
      'streak_threshold': '1',
    };

    for (final entry in defaults.entries) {
      await db.insert(
        'settings',
        {
          'key': entry.key,
          'value': entry.value,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await db.insert(
      'app_meta',
      {'key': 'backup_version', 'value': '1'},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    const exercises = [
      ['pushups', 'Push-ups', 'reps'],
      ['squats', 'Squats', 'reps'],
      ['halfpush', 'Half push-ups', 'reps'],
      ['dumbbell', 'Dumbbell lifts', 'reps'],
      ['handstand', 'Handstand', 'min'],
      ['plank', 'Plank', 'min'],
      ['pullups', 'Pull-ups', 'reps'],
      ['lunges', 'Lunges', 'reps'],
      ['crunches', 'Crunches', 'reps'],
      ['burpees', 'Burpees', 'reps'],
      ['jumping_jacks', 'Jumping jacks', 'reps'],
    ];

    for (var i = 0; i < exercises.length; i++) {
      await db.insert(
        'sport_exercises',
        {
          'id': exercises[i][0],
          'name': exercises[i][1],
          'unit': exercises[i][2],
          'custom': 0,
          'position': i,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> _insertAdditionalSportExercises(Database db) async {
    const exercises = [
      ['pullups', 'Pull-ups', 'reps'],
      ['lunges', 'Lunges', 'reps'],
      ['crunches', 'Crunches', 'reps'],
      ['burpees', 'Burpees', 'reps'],
      ['jumping_jacks', 'Jumping jacks', 'reps'],
    ];
    for (var i = 0; i < exercises.length; i++) {
      await db.insert(
        'sport_exercises',
        {
          'id': exercises[i][0],
          'name': exercises[i][1],
          'unit': exercises[i][2],
          'custom': 0,
          'position': i + 6,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  Future<void> close() async {
    final db = _db;
    if (db == null) return;

    await db.close();
    _db = null;
  }
}
