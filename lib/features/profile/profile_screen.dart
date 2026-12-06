import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../data/app_database.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _loading = true;
  String _name = '';
  String? _avatarPath;
  String? _error;

  _ProfileStats _stats = const _ProfileStats.empty();

  Color get _accent => Theme.of(context).colorScheme.primary;
  Color get _card =>
      Theme.of(context).colorScheme.surfaceContainerHighest;
  Color get _border => Theme.of(context).colorScheme.outlineVariant;
  Color get _text => Theme.of(context).colorScheme.onSurface;
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _dateKey(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  DateTime _parseDate(String value) {
    final parts = value.split('-');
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

      final profile = profileRows.first;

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
        SELECT DISTINCT date FROM habit_log
      ''');

      final sportRows = await db.rawQuery('''
        SELECT DISTINCT date FROM sport_entries
      ''');

      final skippedRows = await db.query(
        'days',
        columns: ['date'],
        where: 'skipped = 1',
      );

      final daily = <String, _DailyStats>{};
      final completedDates = <String>{};
      final recordedDates = <String>{};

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
        recordedDates.add(row['date'] as String);
      }

      for (final row in sportRows) {
        recordedDates.add(row['date'] as String);
      }

      final skippedDates = skippedRows
          .map((row) => row['date'] as String)
          .toSet();

      var activeDayPercentTotal = 0.0;
      var activeDayPercentCount = 0;

      for (final day in daily.values) {
        if (day.total > 0) {
          activeDayPercentTotal +=
              day.completed / day.total * 100;
          activeDayPercentCount++;
        }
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

      if (!mounted) return;

      setState(() {
        _name = profile['name'] as String? ?? '';
        _avatarPath = profile['avatar_path'] as String?;
        _stats = _ProfileStats(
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

  int _calculateCurrentStreak(
    Set<String> completed,
    Set<String> skipped,
  ) {
    var cursor = DateTime.now();
    cursor = DateTime(cursor.year, cursor.month, cursor.day);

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
        if (current > longest) longest = current;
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
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Имя профиля'),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 30,
            decoration: const InputDecoration(
              hintText: 'Введите имя',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  controller.text.trim(),
                );
              },
              child: const Text('Сохранить'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (result == null || result.isEmpty) return;

    final db = await AppDatabase.instance.database;

    await db.update(
      'profile',
      {'name': result},
      where: 'id = ?',
      whereArgs: [1],
    );

    if (!mounted) return;

    setState(() => _name = result);
  }

  Future<void> _changeAvatar() async {
    try {
      final picker = ImagePicker();

      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1000,
      );

      if (picked == null) return;

      final directory = await getDatabasesPath();
      var extension = p.extension(picked.path);

      if (extension.isEmpty) {
        extension = '.jpg';
      }

      final fileName =
          'profile_avatar_${DateTime.now().millisecondsSinceEpoch}'
          '$extension';

      final destination = p.join(directory, fileName);

      await File(picked.path).copy(destination);

      final db = await AppDatabase.instance.database;

      await db.update(
        'profile',
        {'avatar_path': destination},
        where: 'id = ?',
        whereArgs: [1],
      );

      if (!mounted) return;

      setState(() => _avatarPath = destination);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Не удалось изменить фотографию: $e'),
        ),
      );
    }
  }

  Future<void> _removeAvatar() async {
    final db = await AppDatabase.instance.database;

    await db.update(
      'profile',
      {'avatar_path': null},
      where: 'id = ?',
      whereArgs: [1],
    );

    if (_avatarPath != null) {
      final file = File(_avatarPath!);
      if (await file.exists()) {
        await file.delete();
      }
    }

    if (!mounted) return;
    setState(() => _avatarPath = null);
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

    if (hours == 0) return '$minutes мин';
    return '$hours ч $minutes мин';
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

  Widget _sectionTitle(String title, {String? subtitle}) {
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
              style: TextStyle(color: _muted, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _profileHeader() {
    final hasAvatar = _avatarPath != null &&
        File(_avatarPath!).existsSync();

    return _panel(
      child: Row(
        children: [
          GestureDetector(
            onTap: _changeAvatar,
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 37,
                  backgroundColor: _accent.withOpacity(0.16),
                  backgroundImage: hasAvatar
                      ? FileImage(File(_avatarPath!))
                      : null,
                  child: hasAvatar
                      ? null
                      : Icon(
                          Icons.person_rounded,
                          color: _accent,
                          size: 38,
                        ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 25,
                    height: 25,
                    decoration: BoxDecoration(
                      color: _accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: _card, width: 2),
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: Colors.white,
                      size: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name.isEmpty ? 'Ваш профиль' : _name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _text,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Personal profile',
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 7,
                  children: [
                    _smallAction(
                      icon: Icons.edit_outlined,
                      label: 'Имя',
                      onTap: _editName,
                    ),
                    if (hasAvatar)
                      _smallAction(
                        icon: Icons.delete_outline,
                        label: 'Фото',
                        onTap: _removeAvatar,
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

  Widget _smallAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 9,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: _accent.withOpacity(0.10),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _accent, size: 14),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: _accent,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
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
            style: TextStyle(color: _muted, fontSize: 10),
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
          'Общая статистика',
          subtitle: 'Результаты за всё время использования',
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.45,
          children: [
            _statCard(
              icon: Icons.task_alt_rounded,
              title: 'Выполнено задач',
              value: '${_stats.completedTasks}',
              subtitle: 'Из ${_stats.totalTasks} задач',
            ),
            _statCard(
              icon: Icons.local_fire_department_rounded,
              title: 'Текущая серия',
              value: '${_stats.currentStreak}',
              subtitle: 'Дней подряд',
            ),
            _statCard(
              icon: Icons.calendar_month_rounded,
              title: 'Активные дни',
              value: '${_stats.recordedDays}',
              subtitle: 'С сохранённой активностью',
            ),
            _statCard(
              icon: Icons.trending_up_rounded,
              title: 'Средняя продуктивность',
              value: '${_stats.averageProductivity.round()}%',
              subtitle: 'Среднее по дням с задачами',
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
                  Icon(Icons.timer_outlined, color: _accent),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Общее время фокусировки',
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
                      'Общий процент выполнения задач',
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
            child: Icon(icon, color: _accent, size: 20),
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
                  style: TextStyle(color: _muted, fontSize: 10),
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
          'Личные рекорды',
          subtitle: 'Твои лучшие результаты',
        ),
        _panel(
          child: Column(
            children: [
              _recordRow(
                icon: Icons.emoji_events_outlined,
                title: 'Самая длинная серия',
                value: '${_stats.longestStreak} дн.',
                date: 'За всё время',
              ),
              Divider(color: _border, height: 1),
              _recordRow(
                icon: Icons.stars_outlined,
                title: 'Лучший день по продуктивности',
                value: '${_stats.bestPercent.round()}%',
                date: _formatDate(_stats.bestPercentDate),
              ),
              Divider(color: _border, height: 1),
              _recordRow(
                icon: Icons.task_alt_rounded,
                title: 'Больше всего задач за день',
                value: '${_stats.bestTaskDay}',
                date: _formatDate(_stats.bestTaskDate),
              ),
              Divider(color: _border, height: 1),
              _recordRow(
                icon: Icons.timer_rounded,
                title: 'Рекорд фокусировки за день',
                value: _formatDuration(_stats.bestFocusDay),
                date: _formatDate(_stats.bestFocusDate),
              ),
              Divider(color: _border, height: 1),
              _recordRow(
                icon: Icons.check_circle_outline,
                title: 'Идеальные дни',
                value: '${_stats.perfectDays}',
                date: 'Все задачи выполнены',
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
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
              const Text('Не удалось загрузить профиль'),
              const SizedBox(height: 6),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontSize: 11),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  setState(() => _loading = true);
                  _load();
                },
                child: const Text('Повторить'),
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
          const SizedBox(height: 24),
          _statistics(),
          const SizedBox(height: 24),
          _personalRecords(),
        ],
      ),
    );
  }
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
