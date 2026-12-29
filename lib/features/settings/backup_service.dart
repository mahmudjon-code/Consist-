
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/app_database.dart';

class BackupService {
  static const String _format = 'consist_backup';
  static const int _formatVersion = 1;
  static const MethodChannel _backupChannel = MethodChannel('com.mahmudjon.consist/backup');

  // All application data tables.
  static const List<String> _tables = [
    'settings',
    'profile',
    'days',
    'day_tasks',
    'task_templates',
    'quick_tasks',
    'carry_queue',
    'habits',
    'habit_log',
    'skills',
    'skill_log',
    'sport_exercises',
    'sport_entries',
    'sport_timed_records',
    'sport_weekly_plan_days',
    'sport_weekly_plan_items',
    'sport_weekly_plan_checks',
    'focus_sessions',
    'runtime_state',
    'weekly_goals',
    'achievements',
    'personal_achievements',
    'app_meta',
  ];

  // Delete child records before their parent records.
  static const List<String> _deleteOrder = [
    'day_tasks',
    'habit_log',
    'skill_log',
    'sport_weekly_plan_checks',
    'sport_weekly_plan_items',
    'sport_weekly_plan_days',
    'sport_timed_records',
    'sport_entries',
    'days',
    'habits',
    'skills',
    'sport_exercises',
    'settings',
    'profile',
    'task_templates',
    'quick_tasks',
    'carry_queue',
    'focus_sessions',
    'runtime_state',
    'weekly_goals',
    'achievements',
    'personal_achievements',
    'app_meta',
  ];

  // Insert parent records before child records.
  static const List<String> _insertOrder = [
    'settings',
    'profile',
    'days',
    'task_templates',
    'quick_tasks',
    'carry_queue',
    'habits',
    'skills',
    'sport_exercises',
    'focus_sessions',
    'runtime_state',
    'weekly_goals',
    'achievements',
    'personal_achievements',
    'app_meta',
    'day_tasks',
    'habit_log',
    'skill_log',
    'sport_entries',
    'sport_timed_records',
    'sport_weekly_plan_days',
    'sport_weekly_plan_items',
    'sport_weekly_plan_checks',
  ];

  /// Creates a JSON backup containing all application tables.
  ///
  /// Returns the saved file path, or null if the user cancels.
  static Future<String?> createBackup({bool english = false}) async {
    final db = await AppDatabase.instance.database;

    final Map<String, dynamic> data = {};

    for (final table in _tables) {
      data[table] = await db.query(table);
    }

    final backup = <String, dynamic>{
      'format': _format,
      'formatVersion': _formatVersion,
      'schemaVersion': AppDatabase.schemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'data': data,
    };

    final jsonString = const JsonEncoder.withIndent('  ')
        .convert(backup);

    final bytes = Uint8List.fromList(
      utf8.encode(jsonString),
    );

    final savedLocation = await FilePicker.platform.saveFile(
      dialogTitle: english ? 'Save Consist backup' : 'Сохранить резервную копию Consist',
      fileName:
          'consist_backup_${DateTime.now().toIso8601String().replaceAll(':', '-')}.json',
      type: FileType.custom,
      allowedExtensions: ['json'],
      bytes: bytes,
    );

    if (savedLocation == null) return null;

    return await _backupChannel.invokeMethod<String>(
          'ensureJsonExtension',
          {'uri': savedLocation},
        ) ??
        savedLocation;
  }

  /// Restores data from a previously created JSON backup.
  ///
  /// Returns false if the user cancels file selection.
  /// All database changes happen inside one transaction.
  static Future<bool> restoreBackup({bool english = false}) async {
    // Use Android's native ACTION_OPEN_DOCUMENT picker with the
    // application/json MIME type so unrelated files are not listed.
    final selected = await _backupChannel.invokeMethod<Map<dynamic, dynamic>>(
      'pickJsonBackup',
      {'english': english},
    );

    if (selected == null) return false;

    final fileName = selected['name'] as String? ?? '';
    if (!fileName.toLowerCase().endsWith('.json')) {
      throw Exception(english ? 'Choose a .json file.' : 'Выбери файл с расширением .json.');
    }

    final rawBytes = selected['bytes'];
    if (rawBytes is! Uint8List || rawBytes.isEmpty) {
      throw Exception(english ? 'Could not read the backup file.' : 'Не удалось прочитать файл резервной копии.');
    }
    final bytes = rawBytes;

    final dynamic decoded;

    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } catch (_) {
      throw Exception(english ? 'The file is not valid JSON.' : 'Файл не является корректным JSON.');
    }

    if (decoded is! Map) {
      throw Exception(english ? 'Invalid backup format.' : 'Неверный формат резервной копии.');
    }

    final backup = Map<String, dynamic>.from(decoded);

    if (backup['format'] != _format) {
      throw Exception(english ? 'This is not a Consist backup.' : 'Это не резервная копия Consist.');
    }

    if (backup['formatVersion'] != _formatVersion) {
      throw Exception(english ? 'This backup format version is not supported.' : 'Версия формата резервной копии не поддерживается.');
    }

    final backupSchema = backup['schemaVersion'];
    if (backupSchema is! int || backupSchema > AppDatabase.schemaVersion || backupSchema < 2) {
      throw Exception(english ? 'The database version in this backup is not supported.' : 'Версия базы данных в копии не поддерживается.');
    }

    final rawData = backup['data'];

    if (rawData is! Map) {
      throw Exception(english ? 'The backup contains no data.' : 'В резервной копии отсутствуют данные.');
    }

    final data = Map<String, dynamic>.from(rawData);

    // Validate every table and every row before changing the database.
    final Map<String, List<Map<String, dynamic>>> validatedData = {};

    for (final table in _tables) {
      final rawRows = data[table];

      if (rawRows == null && ((backupSchema < 3 &&
          (table == 'skills' || table == 'skill_log')) ||
          (backupSchema < 4 && table == 'personal_achievements') ||
          (backupSchema < 5 && table == 'sport_timed_records') ||
          (backupSchema < 8 && (table == 'sport_weekly_plan_days' ||
              table == 'sport_weekly_plan_items' ||
              table == 'sport_weekly_plan_checks')))) {
        validatedData[table] = <Map<String, dynamic>>[];
        continue;
      }
      if (rawRows is! List) {
        throw Exception(english ? 'Missing table in backup: $table' : 'В резервной копии отсутствует таблица: $table');
      }

      final rows = <Map<String, dynamic>>[];

      for (final rawRow in rawRows) {
        if (rawRow is! Map) {
          throw Exception(
            english ? 'Invalid record in table $table.' : 'Некорректная запись в таблице $table.',
          );
        }

        rows.add(Map<String, dynamic>.from(rawRow));
      }

      validatedData[table] = rows;
    }

    final db = await AppDatabase.instance.database;

    // Version 9 stores timed weekly-plan targets as seconds. Convert older
    // backups before insertion so existing minute-based plans keep their meaning.
    if (backupSchema < 9) {
      final exerciseUnits = <String, String>{
        for (final row in validatedData['sport_exercises']!)
          row['id'].toString(): row['unit'].toString(),
      };
      for (final row in validatedData['sport_weekly_plan_items']!) {
        final exerciseId = row['exercise_id']?.toString();
        if (exerciseUnits[exerciseId] == 'min') {
          final oldMinutes = row['reps_count'];
          if (oldMinutes is num) {
            row['duration_seconds'] = oldMinutes.toInt() * 60;
          }
        } else {
          row['duration_seconds'] = null;
        }
      }
    }

    // If any insert fails, SQLite rolls back the entire restore.
    await db.transaction((txn) async {
      for (final table in _deleteOrder) {
        await txn.delete(table);
      }

      for (final table in _insertOrder) {
        final rows = validatedData[table]!;

        for (final row in rows) {
          await txn.insert(
            table,
            row,
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
        }
      }
    });

    return true;
  }
}
