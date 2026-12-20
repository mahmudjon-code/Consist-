import 'package:sqflite/sqflite.dart';

import '../../data/app_database.dart';

class TodayTask {
  const TodayTask({
    required this.id,
    required this.title,
    required this.difficulty,
    required this.category,
    required this.done,
    required this.starred,
    required this.minutes,
    required this.focusSeconds,
  });

  final String id;
  final String title;
  final int difficulty;
  final int category;
  final bool done;
  final bool starred;
  final int minutes;
  final int focusSeconds;

  factory TodayTask.fromMap(Map<String, Object?> row) {
    return TodayTask(
      id: row['id'] as String,
      title: row['title'] as String,
      difficulty: (row['difficulty'] as int?) ?? 1,
      category: (row['category'] as int?) ?? 0,
      done: (row['done'] as int? ?? 0) == 1,
      starred: (row['starred'] as int? ?? 0) == 1,
      minutes: (row['minutes'] as int?) ?? 0,
      focusSeconds: (row['focus_seconds'] as int?) ?? 0,
    );
  }
}

class _DayHistory {
  const _DayHistory({
    required this.streak,
    required this.completedDates,
    required this.skippedDates,
  });

  final int streak;
  final Set<String> completedDates;
  final Set<String> skippedDates;
}

class TodayData {
  const TodayData({
    required this.date,
    required this.tasks,
    required this.skipped,
    required this.sleepMinutes,
    required this.bedtime,
    required this.wakeTime,
    required this.nextBedtime,
    required this.mood,
    required this.energy,
    required this.note,
    required this.streak,
    required this.completedDates,
    required this.skippedDates,
  });

  final String date;
  final List<TodayTask> tasks;
  final bool skipped;
  final int? sleepMinutes;
  final String? bedtime;
  final String? wakeTime;
  final String? nextBedtime;
  final int? mood;
  final int? energy;
  final String note;

  final int streak;
  final Set<String> completedDates;
  final Set<String> skippedDates;

  int get doneCount => tasks.where((task) => task.done).length;

  int get remainingCount => tasks.length - doneCount;

  int get percent => tasks.isEmpty
      ? 0
      : (doneCount * 100 / tasks.length).round();

  List<TodayTask> get orderedTasks {
    final list = [...tasks];

    list.sort((a, b) {
      if (a.done != b.done) return a.done ? 1 : -1;
      if (a.starred != b.starred) return a.starred ? -1 : 1;
      return 0;
    });

    return list;
  }

  factory TodayData.fromRows(
    String date,
    Map<String, Object?> day,
    List<Map<String, Object?>> rows,
    _DayHistory history,
    String? nextBedtime,
  ) {
    return TodayData(
      date: date,
      tasks: rows.map(TodayTask.fromMap).toList(),
      skipped: (day['skipped'] as int? ?? 0) == 1,
      sleepMinutes: day['sleep_minutes'] as int?,
      bedtime: day['bedtime'] as String?,
      wakeTime: day['wake_time'] as String?,
      nextBedtime: nextBedtime,
      mood: day['mood'] as int?,
      energy: day['energy'] as int?,
      note: (day['note'] as String?) ?? '',
      streak: history.streak,
      completedDates: history.completedDates,
      skippedDates: history.skippedDates,
    );
  }
}

class TodayRepository {
  String todayKey() {
    return _dateKey(DateTime.now());
  }

  String tomorrowKey() {
    return _dateKey(
      DateTime.now().add(const Duration(days: 1)),
    );
  }

  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Future<void> _ensureDay(DatabaseExecutor db, String date) async {
    await db.insert(
      'days',
      {'date': date},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<_DayHistory> _loadHistory(
    Database db,
    DateTime today,
  ) async {
    final progressRows = await db.rawQuery('''
      SELECT
        date,
        COUNT(*) AS total_count,
        SUM(CASE WHEN done = 1 THEN 1 ELSE 0 END) AS done_count
      FROM day_tasks
      GROUP BY date
    ''');

    final completedDates = <String>{};

    for (final row in progressRows) {
      final date = row['date'] as String;
      final total = (row['total_count'] as num?)?.toInt() ?? 0;
      final done = (row['done_count'] as num?)?.toInt() ?? 0;

      if (total > 0 && done == total) {
        completedDates.add(date);
      }
    }

    final skippedRows = await db.query(
      'days',
      columns: ['date'],
      where: 'skipped = 1',
    );

    final skippedDates = skippedRows
        .map((row) => row['date'] as String)
        .toSet();

    // If today is not complete yet, the current streak
    // is calculated through yesterday.
    var cursor = DateTime(today.year, today.month, today.day);
    final todayKey = _dateKey(cursor);

    if (!completedDates.contains(todayKey)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var streak = 0;

    while (true) {
      final key = _dateKey(cursor);

      if (completedDates.contains(key)) {
        streak++;
      } else if (!skippedDates.contains(key)) {
        break;
      }

      cursor = cursor.subtract(const Duration(days: 1));
    }

    return _DayHistory(
      streak: streak,
      completedDates: completedDates,
      skippedDates: skippedDates,
    );
  }

  Future<TodayData> loadToday() async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now();
    final date = _dateKey(now);

    await db.transaction((txn) async {
      await _ensureDay(txn, date);
      await _materializeDailyTasks(txn, date);
    });

    final day = await db.query(
      'days',
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );

    final nextDate = _dateKey(now.add(const Duration(days: 1)));
    final nextDayRows = await db.query(
      'days',
      columns: ['bedtime'],
      where: 'date = ?',
      whereArgs: [nextDate],
      limit: 1,
    );

    final rows = await db.query(
      'day_tasks',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'position ASC, rowid ASC',
    );

    final history = await _loadHistory(db, now);

    return TodayData.fromRows(
      date,
      day.first,
      rows,
      history,
      nextDayRows.isEmpty ? null : nextDayRows.first['bedtime'] as String?,
    );
  }

  Future<void> _materializeDailyTasks(
    DatabaseExecutor db,
    String date,
  ) async {
    final templates = await db.query(
      'task_templates',
      where: 'enabled = 1',
      orderBy: 'position ASC',
    );

    for (final template in templates) {
      final templateId = template['id'] as String;
      final existing = await db.query(
        'day_tasks',
        columns: ['id'],
        where: 'date = ? AND source_template_id = ?',
        whereArgs: [date, templateId],
        limit: 1,
      );
      if (existing.isNotEmpty) continue;

      final count = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM day_tasks WHERE date = ?',
          [date],
        ),
      ) ?? 0;

      await db.insert('day_tasks', {
        'id': 'daily_${templateId}_$date',
        'date': date,
        'title': template['title'],
        'difficulty': template['difficulty'],
        'category': template['category'],
        'done': 0,
        'starred': 0,
        'minutes': template['minutes'],
        'focus_seconds': 0,
        'position': count,
        'category_key': template['category_key'],
        'source_template_id': templateId,
        'created_at': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<List<Map<String, Object?>>> loadDailyTemplates() async {
    final db = await AppDatabase.instance.database;
    return db.query('task_templates', orderBy: 'position ASC');
  }

  Future<void> setDailyTemplateEnabled(
    String id,
    bool enabled,
  ) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'task_templates',
      {'enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> addTask({
    required String title,
    required int difficulty,
    required int category,
    required int minutes,
    bool repeatDaily = false,
  }) async {
    final db = await AppDatabase.instance.database;
    final date = todayKey();

    await db.transaction((txn) async {
      await _ensureDay(txn, date);

      String? templateId;
      if (repeatDaily) {
        templateId = DateTime.now().microsecondsSinceEpoch.toString();
        await txn.insert('task_templates', {
          'id': templateId,
          'title': title.trim(),
          'difficulty': difficulty,
          'category': category,
          'minutes': minutes,
          'position': Sqflite.firstIntValue(
                await txn.rawQuery('SELECT COUNT(*) FROM task_templates'),
              ) ?? 0,
          'enabled': 1,
        });
      }

      final count = Sqflite.firstIntValue(
        await txn.rawQuery(
          'SELECT COUNT(*) FROM day_tasks WHERE date = ?',
          [date],
        ),
      ) ?? 0;

      await txn.insert('day_tasks', {
        'id': templateId == null
            ? DateTime.now().microsecondsSinceEpoch.toString()
            : 'daily_${templateId}_$date',
        'date': date,
        'title': title.trim(),
        'difficulty': difficulty,
        'category': category,
        'done': 0,
        'starred': 0,
        'minutes': minutes,
        'focus_seconds': 0,
        'position': count,
        'source_template_id': templateId,
        'created_at': DateTime.now().toIso8601String(),
      });
    });
  }

  Future<void> moveTaskToTomorrow(String id) async {
    final db = await AppDatabase.instance.database;
    final today = todayKey();
    final tomorrow = tomorrowKey();

    await db.transaction((txn) async {
      await _ensureDay(txn, tomorrow);

      final rows = await txn.query(
        'day_tasks',
        where: 'id = ? AND date = ?',
        whereArgs: [id, today],
        limit: 1,
      );

      if (rows.isEmpty) {
        throw StateError('task_not_found');
      }

      final task = rows.first;

      if ((task['done'] as int? ?? 0) == 1) {
        throw StateError('task_already_done');
      }

      final count = Sqflite.firstIntValue(
        await txn.rawQuery(
          'SELECT COUNT(*) FROM day_tasks WHERE date = ?',
          [tomorrow],
        ),
      ) ?? 0;

      final changed = await txn.update(
        'day_tasks',
        {
          'date': tomorrow,
          'moved': 1,
          'position': count,
        },
        where: 'id = ? AND date = ?',
        whereArgs: [id, today],
      );

      if (changed != 1) {
        throw StateError('task_move_failed');
      }
    });
  }

  Future<void> addFocusSeconds(
    String taskId,
    int seconds,
  ) async {
    if (seconds <= 0) return;

    final db = await AppDatabase.instance.database;

    await db.rawUpdate(
      '''
      UPDATE day_tasks
      SET focus_seconds = focus_seconds + ?
      WHERE id = ? AND date = ?
      ''',
      [seconds, taskId, todayKey()],
    );
  }

  Future<void> toggleTask(TodayTask task) async {
    final db = await AppDatabase.instance.database;

    await db.update(
      'day_tasks',
      {'done': task.done ? 0 : 1},
      where: 'id = ? AND date = ?',
      whereArgs: [task.id, todayKey()],
    );
  }

  Future<void> completeTask(String taskId) async {
    final db = await AppDatabase.instance.database;
    await db.update(
      'day_tasks',
      {'done': 1},
      where: 'id = ? AND date = ?',
      whereArgs: [taskId, todayKey()],
    );
  }

  Future<void> deleteTask(String id) async {
    final db = await AppDatabase.instance.database;
    final date = todayKey();

    await db.transaction((txn) async {
      final rows = await txn.query(
        'day_tasks',
        columns: ['source_template_id'],
        where: 'id = ? AND date = ?',
        whereArgs: [id, date],
        limit: 1,
      );

      if (rows.isEmpty) return;

      final templateId = rows.first['source_template_id'] as String?;
      if (templateId != null) {
        // Deleting today's recurring copy also pauses future copies.
        // The template remains available in Daily tasks and can be resumed.
        await txn.update(
          'task_templates',
          {'enabled': 0},
          where: 'id = ?',
          whereArgs: [templateId],
        );
      }

      await txn.delete(
        'day_tasks',
        where: 'id = ? AND date = ?',
        whereArgs: [id, date],
      );
    });
  }

  Future<void> cycleDifficulty(TodayTask task) async {
    final db = await AppDatabase.instance.database;

    await db.update(
      'day_tasks',
      {'difficulty': (task.difficulty + 1) % 4},
      where: 'id = ? AND date = ?',
      whereArgs: [task.id, todayKey()],
    );
  }

  Future<void> togglePriority(TodayTask task) async {
    final db = await AppDatabase.instance.database;

    if (!task.starred && !task.done) {
      final count = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM day_tasks '
          'WHERE date = ? AND starred = 1 AND done = 0',
          [todayKey()],
        ),
      ) ?? 0;

      if (count >= 3) {
        throw StateError('priority_limit');
      }
    }

    await db.update(
      'day_tasks',
      {'starred': task.starred ? 0 : 1},
      where: 'id = ? AND date = ?',
      whereArgs: [task.id, todayKey()],
    );
  }

  Future<void> saveBedtimeForTomorrow(String bedtime) async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now();
    final date = now.hour < 12 ? todayKey() : tomorrowKey();

    await _ensureDay(db, date);

    await db.update(
      'days',
      {'bedtime': bedtime},
      where: 'date = ?',
      whereArgs: [date],
    );
  }

  Future<void> saveWakeTime(String wakeTime) async {
    final db = await AppDatabase.instance.database;
    final date = todayKey();

    await _ensureDay(db, date);

    final rows = await db.query(
      'days',
      columns: ['bedtime'],
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );

    final bedtime = rows.isEmpty ? null : rows.first['bedtime'] as String?;
    int? sleepMinutes;

    if (bedtime != null) {
      final startParts = bedtime.split(':');
      final endParts = wakeTime.split(':');

      if (startParts.length == 2 && endParts.length == 2) {
        final start = int.parse(startParts[0]) * 60 + int.parse(startParts[1]);
        final end = int.parse(endParts[0]) * 60 + int.parse(endParts[1]);
        var difference = end - start;
        if (difference <= 0) difference += 24 * 60;
        if (difference > 0 && difference <= 24 * 60) {
          sleepMinutes = difference;
        }
      }
    }

    await db.update(
      'days',
      {
        'wake_time': wakeTime,
        'sleep_minutes': sleepMinutes,
      },
      where: 'date = ?',
      whereArgs: [date],
    );
  }

  Future<void> saveWrapUp({
    required int? mood,
    required int? energy,
    required String note,
  }) async {
    final db = await AppDatabase.instance.database;
    final date = todayKey();

    await _ensureDay(db, date);

    await db.update(
      'days',
      {
        'mood': mood,
        'energy': energy,
        'note': note,
      },
      where: 'date = ?',
      whereArgs: [date],
    );
  }

  Future<void> toggleSkip() async {
    final db = await AppDatabase.instance.database;
    final date = todayKey();

    await _ensureDay(db, date);

    final rows = await db.query(
      'days',
      columns: ['skipped'],
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );

    final skipped = (rows.first['skipped'] as int? ?? 0) == 1;

    await db.update(
      'days',
      {'skipped': skipped ? 0 : 1},
      where: 'date = ?',
      whereArgs: [date],
    );
  }
}
