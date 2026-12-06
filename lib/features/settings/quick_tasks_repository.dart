
import 'package:sqflite/sqflite.dart';

import '../../data/app_database.dart';

class QuickTask {
  const QuickTask({
    required this.id,
    required this.title,
    required this.category,
    required this.difficulty,
    required this.minutes,
    required this.position,
  });

  final String id;
  final String title;
  final int category;
  final int difficulty;
  final int minutes;
  final int position;

  factory QuickTask.fromMap(Map<String, Object?> row) {
    return QuickTask(
      id: row['id'] as String,
      title: row['title'] as String,
      category: (row['category'] as int?) ?? 0,
      difficulty: (row['difficulty'] as int?) ?? 1,
      minutes: (row['minutes'] as int?) ?? 0,
      position: (row['position'] as int?) ?? 0,
    );
  }
}

class QuickTasksRepository {
  static const _seedKey = 'quick_tasks_seeded';

  Future<Database> get _database =>
      AppDatabase.instance.database;

  Future<void> ensureSeeded() async {
    final db = await _database;

    await db.transaction((txn) async {
      final marker = await txn.query(
        'settings',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [_seedKey],
        limit: 1,
      );

      if (marker.isNotEmpty) return;

      const defaults = [
        {
          'title': 'Читать 10 минут',
          'category': 1,
          'difficulty': 1,
          'minutes': 10,
        },
        {
          'title': 'Читать 15 минут',
          'category': 1,
          'difficulty': 1,
          'minutes': 15,
        },
        {
          'title': 'Читать 15–40 минут',
          'category': 1,
          'difficulty': 1,
          'minutes': 40,
        },
        {
          'title': 'Написать два изложения',
          'category': 1,
          'difficulty': 1,
          'minutes': 30,
        },
        {
          'title': 'Пройти тест',
          'category': 1,
          'difficulty': 1,
          'minutes': 30,
        },
        {
          'title': 'Снять один ролик для YouTube',
          'category': 3,
          'difficulty': 3,
          'minutes': 30,
        },
      ];

      for (var i = 0; i < defaults.length; i++) {
        final item = defaults[i];

        await txn.insert('quick_tasks', {
          'id': 'quick_default_$i',
          ...item,
          'position': i,
        });
      }

      await txn.insert(
        'settings',
        {
          'key': _seedKey,
          'value': '1',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<List<QuickTask>> loadAll() async {
    final db = await _database;
    await ensureSeeded();

    final rows = await db.query(
      'quick_tasks',
      orderBy: 'position ASC, rowid ASC',
    );

    return rows.map(QuickTask.fromMap).toList();
  }

  Future<void> add({
    required String title,
    required int category,
    required int difficulty,
    required int minutes,
  }) async {
    final db = await _database;
    final cleanTitle = title.trim();

    if (cleanTitle.isEmpty) {
      throw ArgumentError('Название задачи не может быть пустым.');
    }

    final count = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM quick_tasks'),
        ) ??
        0;

    await db.insert('quick_tasks', {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'title': cleanTitle,
      'category': category,
      'difficulty': difficulty,
      'minutes': minutes,
      'position': count,
    });
  }

  Future<void> update({
    required String id,
    required String title,
    required int category,
    required int difficulty,
    required int minutes,
  }) async {
    final db = await _database;
    final cleanTitle = title.trim();

    if (cleanTitle.isEmpty) {
      throw ArgumentError('Название задачи не может быть пустым.');
    }

    await db.update(
      'quick_tasks',
      {
        'title': cleanTitle,
        'category': category,
        'difficulty': difficulty,
        'minutes': minutes,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> delete(String id) async {
    final db = await _database;

    await db.delete(
      'quick_tasks',
      where: 'id = ?',
      whereArgs: [id],
    );

    await _normalizePositions(db);
  }

  Future<void> reorder(List<QuickTask> tasks) async {
    final db = await _database;

    await db.transaction((txn) async {
      for (var i = 0; i < tasks.length; i++) {
        await txn.update(
          'quick_tasks',
          {'position': i},
          where: 'id = ?',
          whereArgs: [tasks[i].id],
        );
      }
    });
  }

  Future<void> _normalizePositions(DatabaseExecutor db) async {
    final rows = await db.query(
      'quick_tasks',
      columns: ['id'],
      orderBy: 'position ASC, rowid ASC',
    );

    await db.transaction((txn) async {
      for (var i = 0; i < rows.length; i++) {
        await txn.update(
          'quick_tasks',
          {'position': i},
          where: 'id = ?',
          whereArgs: [rows[i]['id']],
        );
      }
    });
  }
}
