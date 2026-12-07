
import 'package:sqflite/sqflite.dart';

import '../../data/app_database.dart';
import 'today_repository.dart';

class TomorrowPlanRepository {
  String tomorrowKey() {
    final date = DateTime.now().add(const Duration(days: 1));
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Future<void> _ensureDay(
    DatabaseExecutor db,
    String date,
  ) async {
    await db.insert(
      'days',
      {'date': date},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<TodayTask>> loadTasks(String date) async {
    final db = await AppDatabase.instance.database;

    await _ensureDay(db, date);

    final rows = await db.query(
      'day_tasks',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'position ASC, rowid ASC',
    );

    return rows.map(TodayTask.fromMap).toList();
  }

  Future<void> addTask({
    required String date,
    required String title,
    required int category,
    required int difficulty,
    required int minutes,
  }) async {
    final cleanTitle = title.trim();

    if (cleanTitle.isEmpty) {
      throw ArgumentError('Название задачи не может быть пустым.');
    }

    final db = await AppDatabase.instance.database;

    await _ensureDay(db, date);

    final count = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM day_tasks WHERE date = ?',
        [date],
      ),
    ) ?? 0;

    await db.insert('day_tasks', {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'date': date,
      'title': cleanTitle,
      'difficulty': difficulty,
      'category': category,
      'done': 0,
      'starred': 0,
      'minutes': minutes,
      'focus_seconds': 0,
      'position': count,
      'moved': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updateTask({
    required String date,
    required String id,
    required String title,
    required int category,
    required int difficulty,
    required int minutes,
  }) async {
    final cleanTitle = title.trim();

    if (cleanTitle.isEmpty) {
      throw ArgumentError('Название задачи не может быть пустым.');
    }

    final db = await AppDatabase.instance.database;

    await db.update(
      'day_tasks',
      {
        'title': cleanTitle,
        'category': category,
        'difficulty': difficulty,
        'minutes': minutes,
      },
      where: 'id = ? AND date = ? AND done = 0',
      whereArgs: [id, date],
    );
  }

  Future<void> deleteTask({
    required String date,
    required String id,
  }) async {
    final db = await AppDatabase.instance.database;

    await db.delete(
      'day_tasks',
      where: 'id = ? AND date = ? AND done = 0',
      whereArgs: [id, date],
    );
  }
}
