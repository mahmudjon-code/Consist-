import 'dart:io';
import '../../core/strings.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../core/data_refresh.dart';
import '../../data/app_database.dart';
import '../../data/settings_repository.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _loading = true;
  bool _showStatistics = true;

  String _name = '';
  String? _avatarPath;
  String? _error;

  _ProfileStats _stats = const _ProfileStats.empty();
  List<_Achievement> _achievements = [];
  List<_PersonalAchievement> _personalAchievements = [];

  final SettingsRepository _settingsRepository =
      SettingsRepository();

  Color get _accent => Theme.of(context).colorScheme.primary;
  Color get _card =>
      Theme.of(context).colorScheme.surfaceContainerHighest;
  Color get _border => Theme.of(context).colorScheme.outlineVariant;
  Color get _text => Theme.of(context).colorScheme.onSurface;
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;

  static const String _statisticsSetting =
      'profile_show_statistics';

  static const List<_AchievementDefinition> _achievementDefinitions = [
    _AchievementDefinition(
      id: 'streak_3',
      title: 'Серия 3 дня',
      description: 'Поддерживай серию три дня.',
      icon: Icons.local_fire_department_rounded,
      target: 3,
      type: _AchievementType.longestStreak,
    ),
    _AchievementDefinition(
      id: 'streak_7',
      title: 'Серия 7 дней',
      description: 'Поддерживай серию семь дней.',
      icon: Icons.whatshot_rounded,
      target: 7,
      type: _AchievementType.longestStreak,
    ),
    _AchievementDefinition(
      id: 'streak_30',
      title: 'Серия 30 дней',
      description: 'Поддерживай серию тридцать дней.',
      icon: Icons.military_tech_rounded,
      target: 30,
      type: _AchievementType.longestStreak,
    ),
    _AchievementDefinition(
      id: 'tasks_10',
      title: '10 задач',
      description: 'Выполни десять задач.',
      icon: Icons.task_alt_rounded,
      target: 10,
      type: _AchievementType.completedTasks,
    ),
    _AchievementDefinition(
      id: 'tasks_100',
      title: '100 задач',
      description: 'Выполни сто задач.',
      icon: Icons.workspace_premium_rounded,
      target: 100,
      type: _AchievementType.completedTasks,
    ),
    _AchievementDefinition(
      id: 'tasks_500',
      title: '500 задач',
      description: 'Выполни пятьсот задач.',
      icon: Icons.emoji_events_rounded,
      target: 500,
      type: _AchievementType.completedTasks,
    ),
    _AchievementDefinition(
      id: 'perfect_day',
      title: 'Идеальный день',
      description: 'Выполни все задачи за один день.',
      icon: Icons.stars_rounded,
      target: 1,
      type: _AchievementType.perfectDay,
    ),
    _AchievementDefinition(
      id: 'recorded_7',
      title: '7 активных дней',
      description: 'Сохрани активность в семи днях.',
      icon: Icons.calendar_month_rounded,
      target: 7,
      type: _AchievementType.recordedDays,
    ),
    _AchievementDefinition(
      id: 'recorded_30',
      title: '30 активных дней',
      description: 'Сохрани активность в тридцати днях.',
      icon: Icons.event_available_rounded,
      target: 30,
      type: _AchievementType.recordedDays,
    ),
    _AchievementDefinition(
      id: 'focus_10',
      title: '10 часов фокуса',
      description: 'Накопи десять часов фокусировки.',
      icon: Icons.timer_rounded,
      target: 600,
      type: _AchievementType.focusMinutes,
    ),
  ];

  @override
  void initState() {
    super.initState();
    appDataRevision.addListener(_onAppDataChanged);
    _load();
  }

  @override
  void dispose() {
    appDataRevision.removeListener(_onAppDataChanged);
    super.dispose();
  }

  void _onAppDataChanged() {
    if (mounted) _load();
  }

  String _dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  DateTime _parseDate(String value) {
    final parts = value.substring(0, 10).split('-');

    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  Future<void> _load() async {
    try {
      final db = await AppDatabase.instance.database;

      await db.insert(
        'profile',
        {'id': 1, 'name': ''},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      final profileRows = await db.query(
        'profile',
        where: 'id = ?',
        whereArgs: [1],
        limit: 1,
      );

      if (profileRows.isEmpty) {
        throw StateError(tr(context, 'Профиль не найден.', 'Profile not found.'));
      }

      final profile = profileRows.first;

      final settings = await _settingsRepository.all();

      final showStatistics =
          settings[_statisticsSetting] != '0';

      final taskRows = await db.rawQuery('''
        SELECT
          date,
          COUNT(*) AS total,
          SUM(CASE WHEN done = 1 THEN 1 ELSE 0 END) AS completed,
          SUM(focus_seconds) AS focus
        FROM day_tasks
        GROUP BY date
        ORDER BY date ASC
      ''');

      final habitRows = await db.rawQuery('''
        SELECT date, COUNT(*) AS completed
        FROM habit_log
        GROUP BY date
      ''');

      final sportRows = await db.rawQuery('''
        SELECT DISTINCT date FROM sport_entries
      ''');

      final sleepRows = await db.query(
        'days',
        columns: ['date', 'sleep_minutes'],
        where: 'sleep_minutes IS NOT NULL AND sleep_minutes > 0',
      );
      final habitCreationDates = (await db.query(
        'habits',
        columns: ['created_at'],
      )).map((row) => (row['created_at'] as String).substring(0, 10)).toList();

      final skippedRows = await db.query(
        'days',
        columns: ['date'],
        where: 'skipped = 1',
      );

      final daily = <String, _DailyStats>{};
      final completedDates = <String>{};
      final recordedDates = <String>{};
      final habitDoneByDate = <String, int>{};
      final sportDates = <String>{};
      final sleepByDate = <String, int>{};

      var totalTasks = 0;
      var completedTasks = 0;
      var totalFocus = 0;

      var bestTaskDay = 0;
      var bestTaskDate = '';

      var bestFocusDay = 0;
      var bestFocusDate = '';

      var bestPercent = -1.0;
      var bestPercentDate = '';

      for (final row in taskRows) {
        final date = row['date'] as String;
        final total = (row['total'] as num?)?.toInt() ?? 0;
        final done = (row['completed'] as num?)?.toInt() ?? 0;
        final focus = (row['focus'] as num?)?.toInt() ?? 0;

        daily[date] = _DailyStats(
          total: total,
          completed: done,
          focusSeconds: focus,
        );

        totalTasks += total;
        completedTasks += done;
        totalFocus += focus;

        if (total > 0) {
          recordedDates.add(date);
        }

        if (total > 0 && done == total) {
          completedDates.add(date);
        }

        if (done > bestTaskDay) {
          bestTaskDay = done;
          bestTaskDate = date;
        }

        if (focus > bestFocusDay) {
          bestFocusDay = focus;
          bestFocusDate = date;
        }

        if (total > 0) {
          final percent = done / total * 100;

          if (percent > bestPercent) {
            bestPercent = percent;
            bestPercentDate = date;
          }
        }
      }

      for (final row in habitRows) {
        final date = row['date'] as String;
        habitDoneByDate[date] =
            (row['completed'] as num?)?.toInt() ?? 0;
        recordedDates.add(date);
      }

      for (final row in sportRows) {
        final date = row['date'] as String;
        sportDates.add(date);
        recordedDates.add(date);
      }

      for (final row in sleepRows) {
        final date = row['date'] as String;
        sleepByDate[date] =
            (row['sleep_minutes'] as num?)?.toInt() ?? 0;
        recordedDates.add(date);
      }

      final skippedDates = skippedRows
          .map((row) => row['date'] as String)
          .toSet();

      // Daily productivity combines measurable behavior rather than
      // counting task completion alone. Rest days are not penalized for
      // missing workouts; a recorded workout contributes a small positive
      // component. Seven hours or more earns full sleep credit.
      final productivityDates = <String>{
        ...daily.keys,
        ...habitDoneByDate.keys,
        ...sportDates,
        ...sleepByDate.keys,
      };
      var activeDayPercentTotal = 0.0;
      var activeDayPercentCount = 0;

      for (final date in productivityDates) {
        final components = <({double score, double weight})>[];
        final taskDay = daily[date];
        if (taskDay != null && taskDay.total > 0) {
          components.add((
            score: taskDay.completed / taskDay.total * 100,
            weight: 0.50,
          ));
        }

        final habitsAvailable = habitCreationDates
            .where((createdAt) => createdAt.compareTo(date) <= 0)
            .length;
        if (habitsAvailable > 0) {
          final completedHabits = habitDoneByDate[date] ?? 0;
          components.add((
            score: (completedHabits / habitsAvailable * 100)
                .clamp(0.0, 100.0).toDouble(),
            weight: 0.25,
          ));
        }

        if (sportDates.contains(date)) {
          components.add((score: 100.0, weight: 0.10));
        }

        final sleepMinutes = sleepByDate[date];
        if (sleepMinutes != null && sleepMinutes > 0) {
          components.add((
            score: (sleepMinutes / 420 * 100).clamp(0.0, 100.0).toDouble(),
            weight: 0.15,
          ));
        }

        if (components.isEmpty) continue;
        final totalWeight = components.fold<double>(
          0,
          (sum, item) => sum + item.weight,
        );
        final dayScore = components.fold<double>(
              0,
              (sum, item) => sum + item.score * item.weight,
            ) /
            totalWeight;
        activeDayPercentTotal += dayScore;
        activeDayPercentCount++;
      }

      final average = activeDayPercentCount == 0
          ? 0.0
          : activeDayPercentTotal / activeDayPercentCount;

      final overall = totalTasks == 0
          ? 0.0
          : completedTasks / totalTasks * 100;

      final currentStreak = _calculateCurrentStreak(
        completedDates,
        skippedDates,
      );

      final longestStreak = _calculateLongestStreak(
        completedDates,
        skippedDates,
      );

      final newStats = _ProfileStats(
        totalTasks: totalTasks,
        completedTasks: completedTasks,
        recordedDays: recordedDates.length,
        currentStreak: currentStreak,
        longestStreak: longestStreak,
        averageProductivity: average,
        overallProgress: overall,
        totalFocusSeconds: totalFocus,
        bestTaskDay: bestTaskDay,
        bestTaskDate: bestTaskDate,
        bestFocusDay: bestFocusDay,
        bestFocusDate: bestFocusDate,
        bestPercent: bestPercent < 0 ? 0 : bestPercent,
        bestPercentDate: bestPercentDate,
        perfectDays: completedDates.length,
      );

      await _updateAchievements(db, newStats);

      final achievementRows = await db.query(
        'achievements',
      );
      final personalRows = await db.query(
        'personal_achievements',
        orderBy: 'achieved_at DESC',
      );

      final achievementsById = {
        for (final row in achievementRows)
          row['id'] as String: row,
      };

      final loadedAchievements = _achievementDefinitions.map((definition) {
        final row = achievementsById[definition.id];

        return _Achievement(
          definition: definition,
          unlocked: (row?['unlocked'] as int? ?? 0) == 1,
          progress: (row?['progress'] as num?)?.toDouble() ?? 0,
          unlockedAt: row?['unlocked_at'] as String?,
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        _name = profile['name'] as String? ?? '';
        _avatarPath = profile['avatar_path'] as String?;
        _stats = newStats;
        _showStatistics = showStatistics;
        _achievements = loadedAchievements;
        _personalAchievements = personalRows.map((row) => _PersonalAchievement(
          id: row['id'] as String,
          title: row['title'] as String,
          description: row['description'] as String? ?? '',
          achievedAt: row['achieved_at'] as String,
          category: row['category'] as String? ?? 'personal',
          sourceStreak: row['source_streak'] as int? ?? 0,
        )).toList();
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _updateAchievements(
    Database db,
    _ProfileStats stats,
  ) async {
    await db.transaction((txn) async {
      for (final definition in _achievementDefinitions) {
        final progress = _achievementProgress(definition, stats);
        final unlocked = progress >= definition.target;

        await txn.insert(
          'achievements',
          {
            'id': definition.id,
            'progress': progress,
            'unlocked': unlocked ? 1 : 0,
            'unlocked_at': unlocked
                ? DateTime.now().toIso8601String()
                : null,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        final rows = await txn.query(
          'achievements',
          columns: ['unlocked'],
          where: 'id = ?',
          whereArgs: [definition.id],
          limit: 1,
        );

        final wasUnlocked =
            rows.isNotEmpty && (rows.first['unlocked'] as int? ?? 0) == 1;

        if (unlocked && !wasUnlocked) {
          await txn.update(
            'achievements',
            {
              'progress': progress,
              'unlocked': 1,
              'unlocked_at': DateTime.now().toIso8601String(),
            },
            where: 'id = ?',
            whereArgs: [definition.id],
          );
        } else {
          await txn.update(
            'achievements',
            {'progress': progress},
            where: 'id = ?',
            whereArgs: [definition.id],
          );
        }
      }
    });
  }

  double _achievementProgress(
    _AchievementDefinition definition,
    _ProfileStats stats,
  ) {
    switch (definition.type) {
      case _AchievementType.longestStreak:
        return stats.longestStreak.toDouble();

      case _AchievementType.completedTasks:
        return stats.completedTasks.toDouble();

      case _AchievementType.perfectDay:
        return stats.perfectDays > 0 ? 1 : 0;

      case _AchievementType.recordedDays:
        return stats.recordedDays.toDouble();

      case _AchievementType.focusMinutes:
        return stats.totalFocusSeconds / 60;
    }
  }

  int _calculateCurrentStreak(
    Set<String> completed,
    Set<String> skipped,
  ) {
    var cursor = DateTime.now();

    cursor = DateTime(
      cursor.year,
      cursor.month,
      cursor.day,
    );

    if (!completed.contains(_dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var streak = 0;

    while (true) {
      final key = _dateKey(cursor);

      if (completed.contains(key)) {
        streak++;
      } else if (!skipped.contains(key)) {
        break;
      }

      cursor = cursor.subtract(const Duration(days: 1));
    }

    return streak;
  }

  int _calculateLongestStreak(
    Set<String> completed,
    Set<String> skipped,
  ) {
    if (completed.isEmpty) return 0;

    final dates = completed.map(_parseDate).toList()..sort();

    var cursor = dates.first;
    final last = dates.last;

    var current = 0;
    var longest = 0;

    while (!cursor.isAfter(last)) {
      final key = _dateKey(cursor);

      if (completed.contains(key)) {
        current++;

        if (current > longest) {
          longest = current;
        }
      } else if (!skipped.contains(key)) {
        current = 0;
      }

      cursor = cursor.add(const Duration(days: 1));
    }

    return longest;
  }

  Future<void> _editName() async {
    final controller = TextEditingController(text: _name);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Изменить имя', 'Edit name')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 30,
          decoration: InputDecoration(hintText: tr(context, 'Введите новое имя', 'Enter a new name')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr(context, 'Отмена', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: Text(tr(context, 'Продолжить', 'Continue'))),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty || result == _name) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Подтвердить изменение?', 'Confirm changes?')),
        content: Text(tr(context, 'Изменить имя профиля на «$result»?', 'Change profile name to “$result”?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'Отмена', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr(context, 'Да, изменить', 'Yes, change it'))),
        ],
      ),
    );
    if (confirmed != true) return;

    final db = await AppDatabase.instance.database;
    await db.update('profile', {'name': result}, where: 'id = ?', whereArgs: [1]);
    if (!mounted) return;
    setState(() => _name = result);
    notifyAppDataChanged();
  }

  Future<void> _showAvatarDialog() async {
    final hasAvatar = _avatarPath != null && File(_avatarPath!).existsSync();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Фотография профиля', 'Profile photo')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 58,
              backgroundColor: _accent.withOpacity(0.14),
              backgroundImage: hasAvatar ? FileImage(File(_avatarPath!)) : null,
              child: hasAvatar ? null : Icon(Icons.person_rounded, size: 58, color: _accent),
            ),
            const SizedBox(height: 18),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tr(context, 'Изменить фотографию', 'Change photo')),
              onTap: () {
                Navigator.pop(dialogContext);
                _changeAvatar();
              },
            ),
            if (hasAvatar)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(tr(context, 'Удалить фотографию', 'Remove photo')),
                onTap: () {
                  Navigator.pop(dialogContext);
                  _removeAvatar();
                },
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr(context, 'Закрыть', 'Close'))),
        ],
      ),
    );
  }

  Future<void> _changeAvatar() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1000,
      );
      if (picked == null) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(tr(context, 'Использовать это фото?', 'Use this photo?')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(radius: 58, backgroundImage: FileImage(File(picked.path))),
              const SizedBox(height: 12),
              Text(tr(context, 'Фотография будет установлена в профиль.', 'This photo will be set as your profile picture.')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'Отмена', 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr(context, 'Подтвердить', 'Confirm'))),
          ],
        ),
      );
      if (confirmed != true) return;

      final directory = await getDatabasesPath();
      var extension = p.extension(picked.path);
      if (extension.isEmpty) extension = '.jpg';
      final destination = p.join(directory, 'profile_avatar_${DateTime.now().millisecondsSinceEpoch}$extension');
      await File(picked.path).copy(destination);

      final db = await AppDatabase.instance.database;
      final oldPath = _avatarPath;
      await db.update('profile', {'avatar_path': destination}, where: 'id = ?', whereArgs: [1]);
      if (oldPath != null && oldPath != destination) {
        final oldFile = File(oldPath);
        if (await oldFile.exists()) await oldFile.delete();
      }
      if (!mounted) return;
      setState(() => _avatarPath = destination);
      notifyAppDataChanged();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(context, 'Не удалось изменить фотографию: $e', 'Could not change photo: $e'))));
    }
  }

  Future<void> _removeAvatar() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Удалить фотографию?', 'Remove photo?')),
        content: Text(tr(context, 'Вместо неё будет отображаться стандартный значок профиля.', 'The default profile icon will be shown instead.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'Отмена', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr(context, 'Удалить', 'Delete'))),
        ],
      ),
    );
    if (confirmed != true) return;
    final oldPath = _avatarPath;
    final db = await AppDatabase.instance.database;
    await db.update('profile', {'avatar_path': null}, where: 'id = ?', whereArgs: [1]);
    if (oldPath != null) {
      final file = File(oldPath);
      if (await file.exists()) await file.delete();
    }
    if (!mounted) return;
    setState(() => _avatarPath = null);
    notifyAppDataChanged();
  }

  Future<void> _addPersonalAchievement() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Новое достижение', 'New achievement')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: titleController, autofocus: true, maxLength: 60,
              decoration: InputDecoration(labelText: tr(context, 'Что ты достиг?', 'What did you achieve?'))),
            const SizedBox(height: 8),
            TextField(controller: descriptionController, maxLength: 160, maxLines: 2,
              decoration: InputDecoration(labelText: tr(context, 'Описание (необязательно)', 'Description (optional)'))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'Отмена', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr(context, 'Добавить', 'Add'))),
        ],
      ),
    );
    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    titleController.dispose();
    descriptionController.dispose();
    if (result != true || title.isEmpty) return;

    final db = await AppDatabase.instance.database;
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final date = DateTime.now().toIso8601String();
    await db.insert('personal_achievements', {
      'id': id, 'title': title, 'description': description,
      'achieved_at': date, 'source_habit_id': null,
      'source_streak': 0, 'category': 'personal',
    });
    notifyAppDataChanged();
    await _load();
  }

  bool _canDeletePersonalAchievement(_PersonalAchievement achievement) {
    final addedAt = DateTime.tryParse(achievement.achievedAt)?.toLocal();
    if (addedAt == null) return false;
    final now = DateTime.now();
    return addedAt.year == now.year &&
        addedAt.month == now.month &&
        addedAt.day == now.day;
  }

  Future<void> _deletePersonalAchievement(_PersonalAchievement achievement) async {
    if (!_canDeletePersonalAchievement(achievement)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Удалить достижение?', 'Delete achievement?')),
        content: Text(tr(context, '«${achievement.title}» будет удалено из профиля.', '“${achievement.title}” will be removed from your profile.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr(context, 'Отмена', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(tr(context, 'Удалить', 'Delete'))),
        ],
      ),
    );
    if (confirmed != true) return;
    final db = await AppDatabase.instance.database;
    await db.delete('personal_achievements', where: 'id = ?', whereArgs: [achievement.id]);
    if (!mounted) return;
    setState(() => _personalAchievements.removeWhere((item) => item.id == achievement.id));
    notifyAppDataChanged();
  }

  Future<void> _toggleStatistics(bool value) async {
    try {
      await _settingsRepository.set(
        _statisticsSetting,
        value ? '1' : '0',
      );

      if (!mounted) return;

      setState(() => _showStatistics = value);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Не удалось сохранить настройку: $e', 'Could not save setting: $e')),
        ),
      );
    }
  }

  String _formatDate(String value) {
    if (value.isEmpty) return '—';

    final date = _parseDate(value);

    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.'
        '${date.year}';
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;

    final english = !ref.read(stringsProvider).ru;
    if (hours == 0) return english ? '$minutes min' : '$minutes мин';

    return english ? '$hours h $minutes min' : '$hours ч $minutes мин';
  }

  String _formatAchievementDate(String? value) {
    if (value == null || value.isEmpty) return '';

    return _formatDate(value);
  }

  Widget _panel({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(
    String title, {
    String? subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: _text,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                color: _muted,
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _profileHeader() {
    final hasAvatar = _avatarPath != null && File(_avatarPath!).existsSync();
    return _panel(
      child: Row(children: [
        GestureDetector(
          onTap: _showAvatarDialog,
          child: Stack(children: [
            CircleAvatar(
              radius: 39,
              backgroundColor: _accent.withOpacity(0.16),
              backgroundImage: hasAvatar ? FileImage(File(_avatarPath!)) : null,
              child: hasAvatar ? null : Icon(Icons.person_rounded, color: _accent, size: 40),
            ),
            Positioned(right: 0, bottom: 0, child: Container(
              width: 25, height: 25,
              decoration: BoxDecoration(color: _accent, shape: BoxShape.circle, border: Border.all(color: _card, width: 2)),
              child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 13),
            )),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(_name.isEmpty ? tr(context, 'Ваш профиль', 'Your profile') : _name, maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _text, fontSize: 19, fontWeight: FontWeight.w800))),
            IconButton(
              tooltip: tr(context, 'Изменить имя', 'Edit name'),
              visualDensity: VisualDensity.compact,
              onPressed: _editName,
              icon: Icon(Icons.edit_outlined, color: _accent, size: 19),
            ),
          ]),
          Text(tr(context, 'Личный профиль', 'Personal profile'), style: TextStyle(color: _muted, fontSize: 11)),
          const SizedBox(height: 5),
          Text(
            tr(context, 'Нажми на фотографию, чтобы посмотреть или изменить её.', 'Tap the photo to view or change it.'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            softWrap: true,
            style: TextStyle(color: _muted, fontSize: 10, height: 1.25),
          ),
        ])),
      ]),
    );
  }

  Widget _statCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _accent, size: 20),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              color: _text,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            style: TextStyle(
              color: _text,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            softWrap: true,
            style: TextStyle(
              color: _muted,
              fontSize: 10,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statistics() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          tr(context, 'Общая статистика', 'Overall statistics'),
          subtitle: tr(context, 'Результаты за всё время использования', 'Results across all time'),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.25,
          children: [
            _statCard(
              icon: Icons.task_alt_rounded,
              title: tr(context, 'Выполнено задач', 'Completed tasks'),
              value: '${_stats.completedTasks}',
              subtitle: tr(context, 'Из ${_stats.totalTasks} задач', 'of ${_stats.totalTasks} tasks'),
            ),
            _statCard(
              icon: Icons.local_fire_department_rounded,
              title: tr(context, 'Текущая серия', 'Current streak'),
              value: '${_stats.currentStreak}',
              subtitle: tr(context, 'Дней подряд', 'Consecutive days'),
            ),
            _statCard(
              icon: Icons.calendar_month_rounded,
              title: tr(context, 'Активные дни', 'Active days'),
              value: '${_stats.recordedDays}',
              subtitle: tr(context, 'С сохранённой активностью', 'With recorded activity'),
            ),
            _statCard(
              icon: Icons.trending_up_rounded,
              title: tr(context, 'Средняя продуктивность', 'Average productivity'),
              value: '${_stats.averageProductivity.round()}%',
              subtitle: tr(context, 'Задачи, привычки, спорт и сон', 'Tasks, habits, sport and sleep'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    color: _accent,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      tr(context, 'Общее время фокусировки', 'Total focus time'),
                      style: TextStyle(
                        color: _text,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Text(
                    _formatDuration(_stats.totalFocusSeconds),
                    style: TextStyle(
                      color: _accent,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (_stats.overallProgress / 100)
                      .clamp(0.0, 1.0)
                      .toDouble(),
                  minHeight: 8,
                  backgroundColor: _border,
                  color: _accent,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(context, 'Общий процент выполнения задач', 'Overall task completion rate'),
                      style: TextStyle(
                        color: _muted,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  Text(
                    '${_stats.overallProgress.round()}%',
                    style: TextStyle(
                      color: _text,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _recordRow({
    required IconData icon,
    required String title,
    required String value,
    required String date,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _accent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              color: _accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: _text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  date,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              color: _accent,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _personalRecords() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          tr(context, 'Личные рекорды', 'Personal records'),
          subtitle: tr(context, 'Твои лучшие результаты', 'Your best results'),
        ),
        _panel(
          child: Column(
            children: [
              _recordRow(
                icon: Icons.emoji_events_outlined,
                title: tr(context, 'Самая длинная серия', 'Longest streak'),
                value: tr(context, '${_stats.longestStreak} дн.', '${_stats.longestStreak} days'),
                date: tr(context, 'За всё время', 'All time'),
              ),
              Divider(color: _border, height: 1),
              _recordRow(
                icon: Icons.stars_outlined,
                title: tr(context, 'Лучший день по продуктивности', 'Most productive day'),
                value: '${_stats.bestPercent.round()}%',
                date: _formatDate(_stats.bestPercentDate),
              ),
              Divider(color: _border, height: 1),
              _recordRow(
                icon: Icons.task_alt_rounded,
                title: tr(context, 'Больше всего задач за день', 'Most tasks in one day'),
                value: '${_stats.bestTaskDay}',
                date: _formatDate(_stats.bestTaskDate),
              ),
              Divider(color: _border, height: 1),
              _recordRow(
                icon: Icons.timer_rounded,
                title: tr(context, 'Рекорд фокусировки за день', 'Longest focus day'),
                value: _formatDuration(_stats.bestFocusDay),
                date: _formatDate(_stats.bestFocusDate),
              ),
              Divider(color: _border, height: 1),
              _recordRow(
                icon: Icons.check_circle_outline,
                title: tr(context, 'Идеальные дни', 'Perfect days'),
                value: '${_stats.perfectDays}',
                date: tr(context, 'Все задачи выполнены', 'All tasks completed'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _achievementsSection() {
    final unlockedCount =
        _achievements.where((item) => item.unlocked).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          tr(context, 'Достижения', 'Achievements'),
          subtitle: tr(context, '$unlockedCount из ${_achievementDefinitions.length} наград открыто', '$unlockedCount of ${_achievementDefinitions.length} awards unlocked'),
        ),
        _panel(
          child: Column(
            children: [
              Row(
                children: [
                  Icon(
                    Icons.emoji_events_rounded,
                    color: _accent,
                    size: 22,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      tr(context, 'Коллекция достижений', 'Achievement collection'),
                      style: TextStyle(
                        color: _text,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Text(
                    '$unlockedCount/${_achievementDefinitions.length}',
                    style: TextStyle(
                      color: _accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _achievements.isEmpty
                      ? 0
                      : unlockedCount / _achievements.length,
                  minHeight: 7,
                  backgroundColor: _border,
                  color: _accent,
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < _achievements.length; i++) ...[
                _achievementTile(_achievements[i]),
                if (i != _achievements.length - 1)
                  Divider(color: _border, height: 1),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _achievementTitle(_AchievementDefinition definition) {
    if (ref.read(stringsProvider).ru) return definition.title;
    const titles = {
      'streak_3': '3-day streak', 'streak_7': '7-day streak',
      'streak_30': '30-day streak', 'tasks_10': '10 tasks',
      'tasks_100': '100 tasks', 'tasks_500': '500 tasks',
      'perfect_day': 'Perfect day', 'recorded_7': '7 active days',
      'recorded_30': '30 active days', 'focus_10': '10 hours of focus',
    };
    return titles[definition.id] ?? definition.title;
  }

  String _achievementDescription(_AchievementDefinition definition) {
    if (ref.read(stringsProvider).ru) return definition.description;
    const descriptions = {
      'streak_3': 'Maintain a streak for three days.',
      'streak_7': 'Maintain a streak for seven days.',
      'streak_30': 'Maintain a streak for thirty days.',
      'tasks_10': 'Complete ten tasks.',
      'tasks_100': 'Complete one hundred tasks.',
      'tasks_500': 'Complete five hundred tasks.',
      'perfect_day': 'Complete every task in one day.',
      'recorded_7': 'Record activity on seven days.',
      'recorded_30': 'Record activity on thirty days.',
      'focus_10': 'Accumulate ten hours of focus time.',
    };
    return descriptions[definition.id] ?? definition.description;
  }

  Widget _achievementTile(_Achievement achievement) {
    final definition = achievement.definition;
    final progress = achievement.progress
        .clamp(0.0, definition.target.toDouble())
        .toDouble();

    final progressValue = definition.target == 0
        ? 0.0
        : (progress / definition.target).clamp(0.0, 1.0).toDouble();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: achievement.unlocked
                  ? _accent.withOpacity(0.16)
                  : _border.withOpacity(0.45),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              definition.icon,
              color: achievement.unlocked ? _accent : _muted,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _achievementTitle(definition),
                        style: TextStyle(
                          color: _text,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (achievement.unlocked)
                      Icon(
                        Icons.check_circle_rounded,
                        color: _accent,
                        size: 17,
                      )
                    else
                      Icon(
                        Icons.lock_outline_rounded,
                        color: _muted,
                        size: 16,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _achievementDescription(definition),
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progressValue,
                    minHeight: 5,
                    backgroundColor: _border,
                    color: achievement.unlocked
                        ? _accent
                        : _muted.withOpacity(0.55),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        achievement.unlocked
                            ? tr(context, 'Открыто', 'Unlocked')
                            : '${progress.toStringAsFixed(achievement.progress % 1 == 0 ? 0 : 1)} / ${definition.target}',
                        style: TextStyle(
                          color: achievement.unlocked
                              ? _accent
                              : _muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (achievement.unlocked &&
                        achievement.unlockedAt != null)
                      Text(
                        _formatAchievementDate(
                          achievement.unlockedAt,
                        ),
                        style: TextStyle(
                          color: _muted,
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _personalAchievementsSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionTitle(
        tr(context, 'Личные достижения', 'Personal achievements'),
        subtitle: tr(context, 'Привычки, книги и важные результаты, которые ты сам отметил.', 'Habits, books and important milestones you have recorded.'),
      ),
      _panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.workspace_premium_rounded, color: _accent, size: 22),
          const SizedBox(width: 9),
          Expanded(child: Text(tr(context, 'Моя коллекция', 'My collection'), style: TextStyle(color: _text, fontWeight: FontWeight.w800))),
          Text('${_personalAchievements.length}', style: TextStyle(color: _accent, fontWeight: FontWeight.w800)),
          IconButton(onPressed: _addPersonalAchievement, icon: Icon(Icons.add_circle_outline, color: _accent),
            tooltip: tr(context, 'Добавить достижение', 'Add achievement')),
        ]),
        if (_personalAchievements.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(tr(context, 'Здесь будут твои личные победы. Например: «Закончил читать книгу “...”».', 'Your personal milestones will appear here. For example: “Finished reading a book.”'),
              style: TextStyle(color: _muted, fontSize: 12, height: 1.4)))
        else
          for (var i = 0; i < _personalAchievements.length; i++) ...[
            if (i > 0) Divider(color: _border, height: 18),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 38, height: 38,
                decoration: BoxDecoration(color: _accent.withOpacity(0.13), borderRadius: BorderRadius.circular(12)),
                child: Icon(_personalAchievements[i].category == 'habit'
                  ? Icons.repeat_rounded : Icons.emoji_events_rounded, color: _accent)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_personalAchievements[i].title, style: TextStyle(color: _text, fontWeight: FontWeight.w800, fontSize: 13)),
                if (_personalAchievements[i].description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(_personalAchievements[i].description, style: TextStyle(color: _muted, fontSize: 11)),
                ],
                const SizedBox(height: 4),
                Text(_formatDate(_personalAchievements[i].achievedAt),
                  style: TextStyle(color: _muted, fontSize: 10)),
              ])),
              if (_canDeletePersonalAchievement(_personalAchievements[i]))
                IconButton(
                  onPressed: () =>
                      _deletePersonalAchievement(_personalAchievements[i]),
                  tooltip: tr(context, 'Удалить сегодня', 'Delete today'),
                  icon: Icon(Icons.delete_outline, color: _muted, size: 18),
                ),
            ]),
          ],
      ])),
    ]);
  }

  Widget _profileSettings() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          tr(context, 'Настройки профиля', 'Profile settings'),
          subtitle: tr(context, 'Персонализация и отображение данных', 'Personalization and data display'),
        ),
        _panel(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _showStatistics,
            activeColor: _accent,
            title: Text(
              tr(context, 'Показывать статистику', 'Show statistics'),
              style: TextStyle(
                color: _text,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              tr(context, 'Скрывает или показывает блок общей статистики.', 'Show or hide the overall statistics section.'),
              style: TextStyle(
                color: _muted,
                fontSize: 10,
              ),
            ),
            onChanged: _toggleStatistics,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(stringsProvider);
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: _accent),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 38),
              const SizedBox(height: 12),
              Text(tr(context, 'Не удалось загрузить профиль', 'Could not load profile')),
              const SizedBox(height: 6),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _muted,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _load();
                },
                child: Text(tr(context, 'Повторить', 'Retry')),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          _profileHeader(),
          if (_showStatistics) ...[
            const SizedBox(height: 24),
            _statistics(),
          ],
          const SizedBox(height: 24),
          _personalRecords(),
          const SizedBox(height: 24),
          _achievementsSection(),
          const SizedBox(height: 24),
          _personalAchievementsSection(),
          const SizedBox(height: 24),
          _profileSettings(),
        ],
      ),
    );
  }
}

class _PersonalAchievement {
  const _PersonalAchievement({
    required this.id,
    required this.title,
    required this.description,
    required this.achievedAt,
    required this.category,
    required this.sourceStreak,
  });
  final String id;
  final String title;
  final String description;
  final String achievedAt;
  final String category;
  final int sourceStreak;
}

enum _AchievementType {
  longestStreak,
  completedTasks,
  perfectDay,
  recordedDays,
  focusMinutes,
}

class _AchievementDefinition {
  const _AchievementDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.target,
    required this.type,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final double target;
  final _AchievementType type;
}

class _Achievement {
  const _Achievement({
    required this.definition,
    required this.unlocked,
    required this.progress,
    required this.unlockedAt,
  });

  final _AchievementDefinition definition;
  final bool unlocked;
  final double progress;
  final String? unlockedAt;
}

class _DailyStats {
  const _DailyStats({
    required this.total,
    required this.completed,
    required this.focusSeconds,
  });

  final int total;
  final int completed;
  final int focusSeconds;
}

class _ProfileStats {
  const _ProfileStats({
    required this.totalTasks,
    required this.completedTasks,
    required this.recordedDays,
    required this.currentStreak,
    required this.longestStreak,
    required this.averageProductivity,
    required this.overallProgress,
    required this.totalFocusSeconds,
    required this.bestTaskDay,
    required this.bestTaskDate,
    required this.bestFocusDay,
    required this.bestFocusDate,
    required this.bestPercent,
    required this.bestPercentDate,
    required this.perfectDays,
  });

  const _ProfileStats.empty()
      : totalTasks = 0,
        completedTasks = 0,
        recordedDays = 0,
        currentStreak = 0,
        longestStreak = 0,
        averageProductivity = 0,
        overallProgress = 0,
        totalFocusSeconds = 0,
        bestTaskDay = 0,
        bestTaskDate = '',
        bestFocusDay = 0,
        bestFocusDate = '',
        bestPercent = 0,
        bestPercentDate = '',
        perfectDays = 0;

  final int totalTasks;
  final int completedTasks;
  final int recordedDays;
  final int currentStreak;
  final int longestStreak;
  final double averageProductivity;
  final double overallProgress;
  final int totalFocusSeconds;
  final int bestTaskDay;
  final String bestTaskDate;
  final int bestFocusDay;
  final String bestFocusDate;
  final double bestPercent;
  final String bestPercentDate;
  final int perfectDays;
}
