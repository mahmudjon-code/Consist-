import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/dates.dart';
import '../../core/strings.dart';
import '../../data/app_database.dart';

class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  List<Map<String, dynamic>> _habits = [];
  Set<String> _completed = {};
  Map<String, Set<String>> _history = {};

  bool _loading = true;
  final TextEditingController _controller = TextEditingController();

  static const int _daysToShow = 14;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final db = await AppDatabase.instance.database;

      final habits = await db.query(
        'habits',
        orderBy: 'position ASC, created_at ASC',
      );

      final logs = await db.query('habit_log');

      final history = <String, Set<String>>{};

      for (final row in logs) {
        final date = row['date'] as String;
        final id = row['habit_id'] as String;
        history.putIfAbsent(date, () => <String>{}).add(id);
      }

      if (!mounted) return;

      setState(() {
        _habits = habits;
        _history = history;
        _completed = Set<String>.from(
          history[todayKey()] ?? <String>{},
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Не удалось загрузить привычки: $e');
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
      _message('Не удалось обновить привычку: $e');
    }
  }

  Future<void> _addHabit() async {
    final name = _controller.text.trim();

    if (name.isEmpty) {
      _message('Введи название привычки.');
      return;
    }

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
      await _load();
    } catch (e) {
      _message('Не удалось добавить привычку: $e');
    }
  }

  Future<void> _deleteHabit(String id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить привычку?'),
        content: Text('«$name» будет удалена вместе с историей.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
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

      await _load();
    } catch (e) {
      _message('Не удалось удалить привычку: $e');
    }
  }

  int _currentStreak(String id) {
    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);

    if (!(_history[dateKey(day)]?.contains(id) ?? false)) {
      day = day.subtract(const Duration(days: 1));
    }

    var streak = 0;

    while (_history[dateKey(day)]?.contains(id) ?? false) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }

    return streak;
  }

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

    for (final day in dates) {
      if (previous != null &&
          day.difference(previous).inDays == 1) {
        current++;
      } else {
        current = 1;
      }

      if (current > best) best = current;
      previous = day;
    }

    return best;
  }

  void _message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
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
                ? 'То, что ты повторяешь каждый день. Отмечай выполнение.'
                : 'Things you repeat every day. Tick them once a day.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurface.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 24),

          if (_habits.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: scheme.outlineVariant,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.repeat,
                    size: 36,
                    color: accent,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.ru
                        ? 'Пока нет привычек'
                        : 'No habits yet',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    s.ru
                        ? 'Добавь первую привычку ниже.'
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
                  border: Border.all(
                    color: scheme.outlineVariant,
                  ),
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
                          tooltip: s.ru ? 'Удалить' : 'Delete',
                          onPressed: () => _deleteHabit(id, name),
                          icon: Icon(
                            Icons.delete_outline,
                            color: scheme.onSurface.withOpacity(0.55),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    Row(
                      children: List.generate(_daysToShow, (index) {
                        final day = DateTime.now().subtract(
                          Duration(days: _daysToShow - 1 - index),
                        );
                        final completed =
                            _history[dateKey(day)]?.contains(id) ?? false;

                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                            ),
                            child: Container(
                              height: 7,
                              decoration: BoxDecoration(
                                color: completed
                                    ? accent
                                    : scheme.outlineVariant,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),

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
                  s.ru ? 'Новая привычка' : 'New habit',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _addHabit(),
                  decoration: InputDecoration(
                    hintText: s.ru
                        ? 'Например, читать каждый день'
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
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _addHabit,
                    icon: const Icon(Icons.add),
                    label: Text(
                      s.ru ? 'Добавить привычку' : 'Add habit',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

