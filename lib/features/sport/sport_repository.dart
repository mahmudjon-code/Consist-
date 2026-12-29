import 'package:sqflite/sqflite.dart';

import '../../data/app_database.dart';

class SportExercise {
  const SportExercise({
    required this.id,
    required this.name,
    required this.unit,
    required this.isCustom,
    required this.position,
  });

  final String id;
  final String name;
  final String unit;
  final bool isCustom;
  final int position;

  bool get usesReps => unit == 'reps';

  bool get usesMinutes => unit == 'min';

  String get unitLabel => usesReps ? 'повторений' : 'минут';

  factory SportExercise.fromMap(Map<String, Object?> row) {
    return SportExercise(
      id: row['id'] as String,
      name: row['name'] as String,
      unit: row['unit'] as String,
      isCustom: (row['custom'] as int? ?? 0) == 1,
      position: (row['position'] as int?) ?? 0,
    );
  }
}

class SportEntry {
  const SportEntry({
    required this.id,
    required this.exerciseId,
    required this.date,
    required this.amount,
    required this.createdAt,
    this.durationSeconds,
  });

  final int id;
  final String exerciseId;
  final String date;
  final double amount;
  final String createdAt;

  /// Non-null only for a saved 30-second, 1-minute, or 2-minute repetition test.
  final int? durationSeconds;

  factory SportEntry.fromMap(Map<String, Object?> row) {
    return SportEntry(
      id: row['id'] as int,
      exerciseId: row['exercise_id'] as String,
      date: row['date'] as String,
      amount: (row['amount'] as num).toDouble(),
      createdAt: row['created_at'] as String,
    );
  }

  /// Converts a timed benchmark into the common history/statistics model.
  /// Negative IDs keep timed-record IDs separate from sport_entries IDs.
  factory SportEntry.fromTimedRecord(SportTimedRecord record) {
    return SportEntry(
      id: -record.id,
      exerciseId: record.exerciseId,
      date: record.date,
      amount: record.repetitions.toDouble(),
      createdAt: record.createdAt,
      durationSeconds: record.durationSeconds,
    );
  }
}

class SportTimedRecord {
  const SportTimedRecord({
    required this.id,
    required this.exerciseId,
    required this.date,
    required this.durationSeconds,
    required this.repetitions,
    required this.createdAt,
  });
  final int id;
  final String exerciseId;
  final String date;
  final int durationSeconds;
  final int repetitions;
  final String createdAt;

  factory SportTimedRecord.fromMap(Map<String, Object?> row) {
    return SportTimedRecord(
      id: row['id'] as int,
      exerciseId: row['exercise_id'] as String,
      date: row['date'] as String,
      durationSeconds: row['duration_seconds'] as int,
      repetitions: row['repetitions'] as int,
      createdAt: row['created_at'] as String,
    );
  }
}

class SportData {
  const SportData({
    required this.exercises,
    required this.entries,
    required this.timedRecords,
    required this.today,
  });
  final List<SportExercise> exercises;
  final List<SportEntry> entries;
  final List<SportTimedRecord> timedRecords;
  final String today;

  /// A unified view of manual entries and timed repetition-test results.
  /// Timed records remain stored in their own table; this getter only merges
  /// them for totals, weekly statistics, and history without duplicating rows.
  List<SportEntry> get allEntries => [
        ...entries,
        ...timedRecords.map(SportEntry.fromTimedRecord),
      ];

  int? bestTimedRecord(String exerciseId, int durationSeconds) {
    final matching = timedRecords.where(
      (record) => record.exerciseId == exerciseId &&
          record.durationSeconds == durationSeconds,
    );
    if (matching.isEmpty) return null;
    return matching.map((record) => record.repetitions).reduce(
          (a, b) => a > b ? a : b,
        );
  }

  List<SportEntry> get todayEntries {
    return allEntries.where((entry) => entry.date == today).toList();
  }

  double totalForExerciseToday(String exerciseId) {
    return todayEntries
        .where((entry) => entry.exerciseId == exerciseId)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
  }

  List<SportEntry> entriesForExercise(String exerciseId) {
    return allEntries
        .where((entry) => entry.exerciseId == exerciseId)
        .toList();
  }

  double totalForExercise(String exerciseId) {
    return entriesForExercise(exerciseId)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
  }

  /// Total amount recorded on the last [days] calendar days, including today.
  double totalForExerciseLastDays(String exerciseId, {int days = 7}) {
    final todayDate = DateTime.tryParse(today);
    if (todayDate == null) return 0;
    final start = todayDate.subtract(Duration(days: days - 1));
    return allEntries.where((entry) {
      if (entry.exerciseId != exerciseId) return false;
      final date = DateTime.tryParse(entry.date);
      return date != null &&
          !date.isBefore(start) &&
          !date.isAfter(todayDate);
    }).fold<double>(0, (sum, entry) => sum + entry.amount);
  }

  /// Number of distinct training days on the last [days] calendar days.
  int activeDaysForExercise(String exerciseId, {int days = 7}) {
    final todayDate = DateTime.tryParse(today);
    if (todayDate == null) return 0;
    final start = todayDate.subtract(Duration(days: days - 1));
    return allEntries
        .where((entry) {
          if (entry.exerciseId != exerciseId) return false;
          final date = DateTime.tryParse(entry.date);
          return date != null &&
              !date.isBefore(start) &&
              !date.isAfter(todayDate);
        })
        .map((entry) => entry.date)
        .toSet()
        .length;
  }

  double totalForDate(String date) {
    return allEntries
        .where((entry) => entry.date == date)
        .fold<double>(0, (sum, entry) => sum + entry.amount);
  }

  List<SportEntry> get recentEntries {
    final result = [...allEntries];

    result.sort((a, b) {
      final dateComparison = b.date.compareTo(a.date);

      if (dateComparison != 0) {
        return dateComparison;
      }

      return b.createdAt.compareTo(a.createdAt);
    });

    return result;
  }
}

class SportRepository {
  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  String todayKey() => _dateKey(DateTime.now());

  Future<SportData> loadSport() async {
    final db = await AppDatabase.instance.database;

    final exercisesRows = await db.query(
      'sport_exercises',
      orderBy: 'position ASC, rowid ASC',
    );

    final cutoff = DateTime.now().subtract(
      const Duration(days: 366),
    );

    final entriesRows = await db.query(
      'sport_entries',
      where: 'date >= ?',
      whereArgs: [_dateKey(cutoff)],
      orderBy: 'date DESC, created_at DESC, id DESC',
    );
    final timedRows = await db.query(
      'sport_timed_records',
      where: 'date >= ?',
      whereArgs: [_dateKey(cutoff)],
      orderBy: 'date DESC, created_at DESC, id DESC',
    );

    return SportData(
      exercises: exercisesRows.map(SportExercise.fromMap).toList(),
      entries: entriesRows.map(SportEntry.fromMap).toList(),
      timedRecords: timedRows.map(SportTimedRecord.fromMap).toList(),
      today: todayKey(),
    );
  }

  Future<void> addEntry({
    required String exerciseId,
    required double amount,
  }) async {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Amount must be greater than zero.',
      );
    }

    final db = await AppDatabase.instance.database;

    final exercise = await db.query(
      'sport_exercises',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [exerciseId],
      limit: 1,
    );

    if (exercise.isEmpty) {
      throw StateError('sport_exercise_not_found');
    }

    await db.insert('sport_entries', {
      'date': todayKey(),
      'exercise_id': exerciseId,
      'amount': amount,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> addTimedRecord({
    required String exerciseId,
    required int durationSeconds,
    required int repetitions,
  }) async {
    if (![30, 60, 120].contains(durationSeconds)) {
      throw ArgumentError.value(durationSeconds, 'durationSeconds');
    }
    if (repetitions <= 0) {
      throw ArgumentError.value(repetitions, 'repetitions');
    }
    final db = await AppDatabase.instance.database;
    final exercise = await db.query(
      'sport_exercises',
      columns: ['unit'],
      where: 'id = ?',
      whereArgs: [exerciseId],
      limit: 1,
    );
    if (exercise.isEmpty) throw StateError('sport_exercise_not_found');
    if (exercise.first['unit'] != 'reps') {
      throw StateError('timed_record_requires_repetitions');
    }
    await db.insert('sport_timed_records', {
      'date': todayKey(),
      'exercise_id': exerciseId,
      'duration_seconds': durationSeconds,
      'repetitions': repetitions,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> addExercise({
    required String name,
    required String unit,
  }) async {
    final cleanName = name.trim();

    if (cleanName.isEmpty) {
      throw ArgumentError('Exercise name cannot be empty.');
    }

    if (unit != 'reps' && unit != 'min') {
      throw ArgumentError.value(
        unit,
        'unit',
        'Unsupported unit.',
      );
    }

    final db = await AppDatabase.instance.database;

    final existing = await db.query(
      'sport_exercises',
      columns: ['id'],
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: [cleanName],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      throw StateError('sport_exercise_already_exists');
    }

    final position = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COALESCE(MAX(position), -1) + 1 '
            'FROM sport_exercises',
          ),
        ) ??
        0;

    await db.insert('sport_exercises', {
      'id': 'custom_${DateTime.now().microsecondsSinceEpoch}',
      'name': cleanName,
      'unit': unit,
      'custom': 1,
      'position': position,
    });
  }

  Future<void> deleteExercise(String exerciseId) async {
    final db = await AppDatabase.instance.database;

    await db.transaction((txn) async {
      final rows = await txn.query(
        'sport_exercises',
        columns: ['custom'],
        where: 'id = ?',
        whereArgs: [exerciseId],
        limit: 1,
      );

      if (rows.isEmpty) {
        throw StateError('sport_exercise_not_found');
      }

      final isCustom = (rows.first['custom'] as int? ?? 0) == 1;

      if (!isCustom) {
        throw StateError('default_exercise_cannot_be_deleted');
      }

      await txn.delete(
        'sport_exercises',
        where: 'id = ?',
        whereArgs: [exerciseId],
      );
    });
  }

  /// Keeps the weekly-plan checkbox in sync when its linked sport record
  /// is removed from the sport history.
  Future<void> _clearPlanCheckForEntry(Transaction txn, int entryId) async {
    final links = await txn.query(
      'sport_weekly_plan_check_entries',
      where: 'entry_id = ?',
      whereArgs: [entryId],
    );
    for (final link in links) {
      await txn.update(
        'sport_weekly_plan_checks',
        {'completed': 0},
        where: 'date = ? AND item_id = ? AND set_number = ?',
        whereArgs: [link['date'], link['item_id'], link['set_number']],
      );
    }
  }

  /// Removes the latest entry for this exercise today only.
  ///
  /// Other exercises and previous days are not affected.
  Future<void> undoLastEntry(String exerciseId) async {
    final db = await AppDatabase.instance.database;
    final today = todayKey();

    // Undo whichever kind of record was saved most recently today.
    await db.transaction((txn) async {
      final regularRows = await txn.query(
        'sport_entries',
        columns: ['id', 'created_at'],
        where: 'exercise_id = ? AND date = ?',
        whereArgs: [exerciseId, today],
        orderBy: 'created_at DESC, id DESC',
        limit: 1,
      );
      final timedRows = await txn.query(
        'sport_timed_records',
        columns: ['id', 'created_at'],
        where: 'exercise_id = ? AND date = ?',
        whereArgs: [exerciseId, today],
        orderBy: 'created_at DESC, id DESC',
        limit: 1,
      );

      if (regularRows.isEmpty && timedRows.isEmpty) return;

      final regularTime = regularRows.isEmpty
          ? ''
          : regularRows.first['created_at'].toString();
      final timedTime = timedRows.isEmpty
          ? ''
          : timedRows.first['created_at'].toString();
      final undoTimed = regularRows.isEmpty ||
          (timedRows.isNotEmpty && timedTime.compareTo(regularTime) > 0);

      if (undoTimed) {
        await txn.delete(
          'sport_timed_records',
          where: 'id = ? AND date = ?',
          whereArgs: [timedRows.first['id'], today],
        );
      } else {
        final entryId = regularRows.first['id'] as int;
        await _clearPlanCheckForEntry(txn, entryId);
        await txn.delete(
          'sport_entries',
          where: 'id = ? AND date = ?',
          whereArgs: [entryId, today],
        );
      }
    });
  }

  /// A workout entry can only be deleted on the calendar day it was created.
  /// The repository enforces this too, so old entries cannot be removed by
  /// calling the provider directly or from another screen.
  Future<void> deleteEntry(int entryId) async {
    final db = await AppDatabase.instance.database;
    final today = todayKey();

    await db.transaction((txn) async {
      // Timed records use negative IDs in the unified history model.
      if (entryId < 0) {
        final timedId = -entryId;
        final rows = await txn.query(
          'sport_timed_records',
          columns: ['date'],
          where: 'id = ?',
          whereArgs: [timedId],
          limit: 1,
        );

        if (rows.isEmpty) return;
        if (rows.first['date'] != today) {
          throw StateError('sport_entry_not_today');
        }

        await txn.delete(
          'sport_timed_records',
          where: 'id = ? AND date = ?',
          whereArgs: [timedId, today],
        );
        return;
      }

      final rows = await txn.query(
        'sport_entries',
        columns: ['date'],
        where: 'id = ?',
        whereArgs: [entryId],
        limit: 1,
      );

      if (rows.isEmpty) return;
      if (rows.first['date'] != today) {
        throw StateError('sport_entry_not_today');
      }

      await _clearPlanCheckForEntry(txn, entryId);
      await txn.delete(
        'sport_entries',
        where: 'id = ? AND date = ?',
        whereArgs: [entryId, today],
      );
    });
  }
}
