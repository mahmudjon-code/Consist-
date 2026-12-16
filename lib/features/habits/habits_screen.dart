import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/dates.dart';
import '../../core/data_refresh.dart';
import '../../core/strings.dart';
import '../../data/app_database.dart';
import 'skills_section.dart';
import '../settings/notification_service.dart';

class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  List<Map<String, dynamic>> _habits = [];
  Set<String> _completed = {};
  Map<String, Set<String>> _history = {};
  Set<String> _promotedHabitIds = {};

  bool _loading = true;
  bool _saving = false;
  int _selectedView = 0;

  final TextEditingController _controller = TextEditingController();

  static const int _daysToShow = 28;

  @override
  void initState() {
    super.initState();
    appDataRevision.addListener(_onAppDataChanged);
    _load();
  }

  @override
  void dispose() {
    appDataRevision.removeListener(_onAppDataChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onAppDataChanged() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    try {
      final db = await AppDatabase.instance.database;

      final habits = await db.query(
        'habits',
        orderBy: 'position ASC, created_at ASC',
      );

      final logs = await db.query('habit_log');
      final personalAchievements = await db.query(
        'personal_achievements', columns: ['source_habit_id'],
        where: "category = 'habit'",
      );
      final promotedIds = personalAchievements
          .map((row) => row['source_habit_id'] as String?)
          .whereType<String>().toSet();

      final history = <String, Set<String>>{};

      for (final row in logs) {
        final date = row['date'] as String;
        final id = row['habit_id'] as String;
        history.putIfAbsent(date, () => <String>{}).add(id);
      }

      if (!mounted) return;

      final activeHabitNames = <String>[];
      final pendingHabitNames = <String>[];
      final protectionEndingNames = <String>[];
      for (final habit in habits) {
        final id = habit['id'] as String;
        final name = habit['name'] as String? ?? '';
        if (_streakFromHistory(id, history) > 0) {
          activeHabitNames.add(name);
          if (!(history[todayKey()]?.contains(id) ?? false)) {
            pendingHabitNames.add(name);
          }
          final daysSince = _daysSinceLastCompletion(id, history);
          if (daysSince >= 2 && daysSince <= 3) {
            protectionEndingNames.add(name);
          }
        }
      }
      unawaited(
        NotificationService.scheduleHabitStreakReminders(
          habitNames: activeHabitNames,
          pendingTodayNames: pendingHabitNames,
          protectionEndingNames: protectionEndingNames,
          english: !ref.read(stringsProvider).ru,
        ),
      );

      setState(() {
        _habits = habits;
        _history = history;
        _promotedHabitIds = promotedIds;
        _completed = Set<String>.from(
          history[todayKey()] ?? <String>{},
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message(tr(context, 'Не удалось загрузить привычки: $e', 'Could not load habits: $e'));
    }
  }

  Future<void> _toggle(String id) async {
    final db = await AppDatabase.instance.database;
    final today = todayKey();
    final wasCompleted = _completed.contains(id);

    try {
      if (wasCompleted) {
        await db.delete(
          'habit_log',
          where: 'date = ? AND habit_id = ?',
          whereArgs: [today, id],
        );
      } else {
        await db.insert(
          'habit_log',
          {'date': today, 'habit_id': id},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      notifyAppDataChanged();
      final activeHabitNames = <String>[];
      final pendingHabitNames = <String>[];
      final protectionEndingNames = <String>[];
      for (final habit in _habits) {
        final habitId = habit['id'] as String;
        final name = habit['name'] as String? ?? '';
        final done = habitId == id ? !wasCompleted : _completed.contains(habitId);
        final streak = _currentStreak(habitId);
        if (streak > 0 || (habitId == id && !wasCompleted)) {
          activeHabitNames.add(name);
          if (!done) pendingHabitNames.add(name);
          final daysSince = _daysSinceLastCompletion(habitId, _history);
          if (daysSince >= 2 && daysSince <= 3) {
            protectionEndingNames.add(name);
          }
        }
      }
      unawaited(
        NotificationService.scheduleHabitStreakReminders(
          habitNames: activeHabitNames,
          pendingTodayNames: pendingHabitNames,
          protectionEndingNames: protectionEndingNames,
          english: !ref.read(stringsProvider).ru,
        ),
      );
      if (!mounted) return;

      setState(() {
        if (wasCompleted) {
          _completed.remove(id);
          _history[today]?.remove(id);
        } else {
          _completed.add(id);
          _history.putIfAbsent(today, () => <String>{}).add(id);
        }
      });
    } catch (e) {
      _message(tr(context, 'Не удалось обновить привычку: $e', 'Could not update habit: $e'));
    }
  }

  Future<void> _addHabit() async {
    if (_saving) return;

    final name = _controller.text.trim();

    if (name.isEmpty) {
      _message(tr(context, 'Введи название привычки.', 'Enter a habit name.'));
      return;
    }

    setState(() => _saving = true);

    try {
      final db = await AppDatabase.instance.database;

      final result = await db.rawQuery(
        'SELECT COALESCE(MAX(position), -1) AS last_position FROM habits',
      );

      final position = (result.first['last_position'] as int) + 1;
      final id = DateTime.now().microsecondsSinceEpoch.toString();

      await db.insert('habits', {
        'id': id,
        'name': name,
        'created_at': DateTime.now().toIso8601String(),
        'position': position,
      });

      _controller.clear();
      notifyAppDataChanged();
      await _load();
    } catch (e) {
      _message(tr(context, 'Не удалось добавить привычку: $e', 'Could not add habit: $e'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editHabit(String id, String oldName) async {
    final editController = TextEditingController(text: oldName);

    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          ref.read(stringsProvider).ru
              ? tr(context, 'Изменить привычку', 'Edit habit')
              : 'Edit habit',
        ),
        content: TextField(
          controller: editController,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 60,
          decoration: InputDecoration(
            hintText: ref.read(stringsProvider).ru
                ? tr(context, 'Название привычки', 'Habit name')
                : 'Habit name',
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(dialogContext, value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              ref.read(stringsProvider).ru ? tr(context, 'Отмена', 'Cancel') : 'Cancel',
            ),
          ),
          FilledButton(
            onPressed: () {
              final value = editController.text.trim();
              if (value.isNotEmpty) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: Text(
              ref.read(stringsProvider).ru ? tr(context, 'Сохранить', 'Save') : 'Save',
            ),
          ),
        ],
      ),
    );

    editController.dispose();

    if (newName == null || newName.isEmpty || newName == oldName) {
      return;
    }

    try {
      final db = await AppDatabase.instance.database;

      await db.update(
        'habits',
        {'name': newName},
        where: 'id = ?',
        whereArgs: [id],
      );

      notifyAppDataChanged();
      await _load();
    } catch (e) {
      _message(tr(context, 'Не удалось изменить привычку: $e', 'Could not edit habit: $e'));
    }
  }

  Future<void> _deleteHabit(String id, String name) async {
    final s = ref.read(stringsProvider);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.ru ? tr(context, 'Удалить привычку?', 'Delete habit?') : 'Delete habit?'),
        content: Text(
          s.ru
              ? tr(context, '«$name» будет удалена вместе с историей.', '“$name” and its history will be deleted.')
              : '"$name" and its history will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.ru ? tr(context, 'Отмена', 'Cancel') : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.ru ? tr(context, 'Удалить', 'Delete') : 'Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final db = await AppDatabase.instance.database;

      await db.delete(
        'habits',
        where: 'id = ?',
        whereArgs: [id],
      );

      notifyAppDataChanged();
      await _load();
    } catch (e) {
      _message(tr(context, 'Не удалось удалить привычку: $e', 'Could not delete habit: $e'));
    }
  }

  List<DateTime> _completedDates(String id, Map<String, Set<String>> history) {
    final dates = <DateTime>[];
    for (final entry in history.entries) {
      if (!entry.value.contains(id)) continue;
      final parts = entry.key.split('-');
      if (parts.length != 3) continue;
      dates.add(DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      ));
    }
    dates.sort();
    return dates;
  }

  int _streakFromHistory(String id, Map<String, Set<String>> history) {
    final dates = _completedDates(id, history);
    if (dates.isEmpty) return 0;

    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final last = dates.last;
    final daysSinceLast = todayDate.difference(last).inDays;
    // Two consecutive missed days are protected. On the third missed day,
    // the current streak ends unless the habit has been completed again.
    if (daysSinceLast > 3) return 0;

    var streak = 1;
    DateTime previous = dates.first;
    DateTime? lastFreezeUsed;

    for (var i = 1; i < dates.length; i++) {
      final current = dates[i];
      final gap = current.difference(previous).inDays;
      if (gap == 1) {
        streak++;
      } else if (gap >= 2 &&
          gap <= 3 &&
          (lastFreezeUsed == null ||
              current.difference(lastFreezeUsed).inDays >= 14)) {
        // The gap represents one or two protected days. A protection period
        // can be used only once in any 14-day interval.
        streak += gap;
        lastFreezeUsed = previous.add(const Duration(days: 1));
      } else {
        streak = 1;
        if (lastFreezeUsed != null &&
            current.difference(lastFreezeUsed).inDays >= 14) {
          lastFreezeUsed = null;
        }
      }
      previous = current;
    }

    final currentGap = todayDate.difference(previous).inDays;
    if (currentGap >= 2 && currentGap <= 3) {
      if (lastFreezeUsed == null ||
          todayDate.difference(lastFreezeUsed).inDays >= 14) {
        streak += currentGap - 1;
      } else {
        return 0;
      }
    }
    return streak;
  }

  int _daysSinceLastCompletion(
    String id,
    Map<String, Set<String>> history,
  ) {
    final dates = _completedDates(id, history);
    if (dates.isEmpty) return 999999;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(dates.last).inDays;
  }

  int _currentStreak(String id) => _streakFromHistory(id, _history);

  int _bestStreak(String id) {
    final dates = <DateTime>[];

    for (final entry in _history.entries) {
      if (entry.value.contains(id)) {
        final parts = entry.key.split('-');

        if (parts.length == 3) {
          dates.add(DateTime(
            int.parse(parts[0]),
            int.parse(parts[1]),
            int.parse(parts[2]),
          ));
        }
      }
    }

    dates.sort();

    var best = 0;
    var current = 0;
    DateTime? previous;
    DateTime? lastFreezeUsed;

    for (final day in dates) {
      if (previous == null) {
        current = 1;
      } else {
        final gap = day.difference(previous).inDays;
        if (gap == 1) {
          current++;
        } else if (gap >= 2 &&
            gap <= 3 &&
            (lastFreezeUsed == null ||
                day.difference(lastFreezeUsed).inDays >= 14)) {
          current += gap;
          lastFreezeUsed = previous.add(const Duration(days: 1));
        } else {
          current = 1;
          if (lastFreezeUsed != null &&
              day.difference(lastFreezeUsed).inDays >= 14) {
            lastFreezeUsed = null;
          }
        }
      }

      if (current > best) best = current;
      previous = day;
    }

    return best;
  }

  Future<void> _promoteHabit(String id, String name, int best) async {
    final ru = ref.read(stringsProvider).ru;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(ru ? tr(context, 'Добавить в достижения?', 'Add to achievements?') : 'Add to achievements?'),
        content: Text(ru
          ? tr(context, 'Ты поддерживал привычку «$name» $best дней подряд. Сохранить это как личное достижение в профиле?', 'You maintained “$name” for $best consecutive days. Save this as a personal achievement in your profile?')
          : 'You kept “$name” for $best consecutive days. Save this as a personal achievement in your profile?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(ru ? tr(context, 'Пока нет', 'Not now') : 'Not now')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(ru ? tr(context, 'Да, добавить', 'Yes, add') : 'Yes, add')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final db = await AppDatabase.instance.database;
      await db.insert('personal_achievements', {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'title': ru ? tr(context, 'Сформировал привычку: $name', 'Built a habit: $name') : 'Built a habit: $name',
        'description': ru
          ? tr(context, 'Поддерживал эту привычку $best дней подряд.', 'Maintained this habit for $best consecutive days.')
          : 'Maintained this habit for $best consecutive days.',
        'achieved_at': DateTime.now().toIso8601String(),
        'source_habit_id': id,
        'source_streak': best,
        'category': 'habit',
      });
      if (!mounted) return;
      setState(() => _promotedHabitIds.add(id));
      notifyAppDataChanged();
      _message(ru ? tr(context, 'Достижение добавлено в профиль.', 'Achievement added to profile.') : 'Achievement added to your profile.');
    } catch (e) {
      _message(ru ? tr(context, 'Не удалось сохранить достижение: $e', 'Could not save achievement: $e') : 'Could not save achievement: $e');
    }
  }

  Widget _buildStreakMilestone(
    int current, int best, ThemeData theme, ColorScheme scheme, Color accent, bool ru,
  ) {
    const milestones = [7, 14, 30, 60, 100, 365];
    final next = milestones.firstWhere((v) => v > current, orElse: () => ((current ~/ 100) + 1) * 100);
    final previous = milestones.lastWhere((v) => v <= current, orElse: () => 0);
    final progress = ((current - previous) / (next - previous)).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: accent.withOpacity(0.08), borderRadius: BorderRadius.circular(13)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.flag_rounded, color: accent, size: 17),
          const SizedBox(width: 7),
          Expanded(child: Text(
            current == 0 ? (ru ? tr(context, 'Начни серию сегодня', 'Start your streak today') : 'Start your streak today')
                : (ru ? tr(context, 'Серия продолжается — $current дней', 'Streak continues — $current days') : 'Your streak continues — $current days'),
            style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
          )),
          if (current >= 14) Icon(Icons.workspace_premium_rounded, color: accent, size: 18),
        ]),
        const SizedBox(height: 8),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
          value: progress, minHeight: 6, color: accent, backgroundColor: scheme.outlineVariant,
        )),
        const SizedBox(height: 5),
        Text(
          ru
              ? 'Защита серии: до 2 пропущенных дней один раз в 14 дней.'
              : 'Streak protection: up to 2 missed days once every 14 days.',
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurface.withOpacity(0.58),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          current >= 365
              ? (ru ? tr(context, 'Годовая серия! Следующая цель: $next дней', 'One-year streak! Next goal: $next days') : 'One-year streak! Next goal: $next days')
              : (ru ? tr(context, 'Следующая отметка: $next дней · рекорд: $best', 'Next milestone: $next days · best: $best') : 'Next milestone: $next days · best: $best'),
          style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurface.withOpacity(0.65)),
        ),
      ]),
    );
  }

  void _message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Widget _buildProgressCard(
    BuildContext context,
    int completed,
    int total,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = scheme.primary;
    final progress = total == 0 ? 0.0 : completed / total;
    final s = ref.watch(stringsProvider);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.ru ? tr(context, 'Прогресс сегодня', 'Today\'s progress') : 'Today progress',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: scheme.outlineVariant,
              color: accent,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            s.ru
                ? tr(context, '$completed из $total привычек выполнено', '$completed of $total habits completed')
                : '$completed of $total habits completed',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurface.withOpacity(0.65),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistory(String id, BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = scheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          ref.watch(stringsProvider).ru
              ? tr(context, 'Последние 28 дней · серия не ограничена', 'Last 28 days · unlimited streak')
              : 'Last 28 days · streak has no limit',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurface.withOpacity(0.65),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 9),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _daysToShow,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.2,
          ),
          itemBuilder: (context, index) {
            final day = DateTime.now().subtract(
              Duration(days: _daysToShow - 1 - index),
            );

            final completed =
                _history[dateKey(day)]?.contains(id) ?? false;

            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: completed
                        ? accent
                        : scheme.outlineVariant,
                    shape: BoxShape.circle,
                  ),
                  child: completed
                      ? Icon(
                          Icons.check,
                          size: 14,
                          color: scheme.onPrimary,
                        )
                      : null,
                ),
                const SizedBox(height: 3),
                Text(
                  '${day.day}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(stringsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = scheme.primary;

    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: accent),
      );
    }

    final completedCount = _completed.length;
    final totalCount = _habits.length;

    return RefreshIndicator(
      color: accent,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          Text(
            s.habits,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            s.ru
                ? tr(context, 'То, что ты повторяешь каждый день. Отмечай выполнение.', 'Things you repeat every day. Track your completion.')
                : 'Things you repeat every day. Tick them once a day.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurface.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 18),
          SegmentedButton<int>(
            segments: [
              ButtonSegment(value: 0, icon: const Icon(Icons.repeat_rounded), label: Text(s.ru ? tr(context, 'Привычки', 'Habits') : 'Habits')),
              ButtonSegment(value: 1, icon: const Icon(Icons.auto_awesome_rounded), label: Text(s.ru ? tr(context, 'Навыки', 'Skills') : 'Skills')),
            ],
            selected: {_selectedView},
            onSelectionChanged: (selection) => setState(() => _selectedView = selection.first),
          ),
          if (_selectedView == 1) ...[
            const SizedBox(height: 16),
            const SkillsSection(),
          ] else ...[
            _buildProgressCard(
              context,
              completedCount,
              totalCount,
            ),

          const SizedBox(height: 20),

          if (_habits.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  Icon(Icons.repeat, size: 36, color: accent),
                  const SizedBox(height: 12),
                  Text(
                    s.ru ? tr(context, 'Пока нет привычек', 'No habits yet') : 'No habits yet',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    s.ru
                        ? tr(context, 'Добавь первую привычку ниже.', 'Add your first habit below.')
                        : 'Add your first habit below.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            )
          else
            ..._habits.map((habit) {
              final id = habit['id'] as String;
              final name = habit['name'] as String;
              final done = _completed.contains(id);
              final current = _currentStreak(id);
              final best = _bestStreak(id);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Checkbox(
                          value: done,
                          activeColor: accent,
                          onChanged: (_) => _toggle(id),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: done
                                  ? scheme.onSurface.withOpacity(0.5)
                                  : scheme.onSurface,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: s.ru ? tr(context, 'Изменить', 'Edit') : 'Edit',
                          onPressed: () => _editHabit(id, name),
                          icon: Icon(
                            Icons.edit_outlined,
                            color: scheme.onSurface.withOpacity(0.55),
                          ),
                        ),
                        IconButton(
                          tooltip: s.ru ? tr(context, 'Удалить', 'Delete') : 'Delete',
                          onPressed: () => _deleteHabit(id, name),
                          icon: Icon(
                            Icons.delete_outline,
                            color: scheme.onSurface.withOpacity(0.55),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    _buildHistory(id, context),

                    const SizedBox(height: 12),

                    const SizedBox(height: 12),
                    _buildStreakMilestone(current, best, theme, scheme, accent, s.ru),
                    if (best >= 22 && !_promotedHabitIds.contains(id)) ...[
                      const SizedBox(height: 10),
                      SizedBox(width: double.infinity, child: OutlinedButton.icon(
                        onPressed: () => _promoteHabit(id, name, best),
                        icon: const Icon(Icons.workspace_premium_outlined),
                        label: Text(s.ru ? tr(context, '22 дня: добавить в достижения профиля', '22 days: add to profile achievements') : '22 days: add to profile achievements'),
                      )),
                    ] else if (_promotedHabitIds.contains(id)) ...[
                      const SizedBox(height: 8),
                      Row(children: [
                        Icon(Icons.verified_rounded, color: accent, size: 16),
                        const SizedBox(width: 6),
                        Text(s.ru ? tr(context, 'Сохранено в личных достижениях', 'Saved to personal achievements') : 'Saved to personal achievements',
                          style: theme.textTheme.labelSmall?.copyWith(color: accent, fontWeight: FontWeight.w700)),
                      ]),
                    ],
                    Row(
                      children: [
                        Icon(
                          Icons.local_fire_department_outlined,
                          size: 17,
                          color: accent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${s.ru ? 'Серия' : 'Streak'}: $current',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(width: 16),
                        Icon(
                          Icons.emoji_events_outlined,
                          size: 16,
                          color: scheme.onSurface.withOpacity(0.55),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${s.ru ? 'Рекорд' : 'Best'}: $best',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.ru ? tr(context, 'Новая привычка', 'New habit') : 'New habit',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  textCapitalization: TextCapitalization.sentences,
                  maxLength: 60,
                  onSubmitted: (_) => _addHabit(),
                  decoration: InputDecoration(
                    hintText: s.ru
                        ? tr(context, 'Например, читать каждый день', 'For example, read every day')
                        : 'For example, read every day',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _addHabit,
                    icon: const Icon(Icons.add),
                    label: Text(
                      s.ru ? tr(context, 'Добавить привычку', 'Add habit') : 'Add habit',
                    ),
                  ),
                ),
              ],
            ),
          ),
          ],
        ],
      ),
    );
  }
}
