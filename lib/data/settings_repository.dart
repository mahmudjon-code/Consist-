import 'package:sqflite/sqflite.dart';

import 'app_database.dart';

class SettingsRepository {
  Future<Map<String, String>> all() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  Future<void> set(String key, String value) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
