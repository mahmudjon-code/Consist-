import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/data_refresh.dart';
import '../../core/strings.dart';
import '../../data/app_database.dart';

class AchievementSystemScreen extends ConsumerStatefulWidget {
  const AchievementSystemScreen({super.key});

  @override
  ConsumerState<AchievementSystemScreen> createState() => _AchievementSystemScreenState();
}

class _AchievementSystemScreenState extends ConsumerState<AchievementSystemScreen> {
  bool loading = true;
  List<_Award> awards = [];
  bool get en => !ref.watch(stringsProvider).ru;

  @override
  void initState() {
    super.initState();
    appDataRevision.addListener(_onDataChanged);
    load();
  }

  void _onDataChanged() {
    if (mounted) load();
  }

  @override
  void dispose() {
    appDataRevision.removeListener(_onDataChanged);
    super.dispose();
  }

  Future<void> load() async {
    final english = !ref.read(stringsProvider).ru;
    final db = await AppDatabase.instance.database;
    final tasks = (await db.rawQuery(
      'SELECT COUNT(*) n FROM day_tasks WHERE done=1',
    )).first['n'] as num? ?? 0;
    final focus = (await db.rawQuery(
      'SELECT COALESCE(SUM(duration_seconds),0) n FROM focus_sessions WHERE completed=1',
    )).first['n'] as num? ?? 0;
    final sport = (await db.rawQuery(
      'SELECT COUNT(DISTINCT date) n FROM sport_entries',
    )).first['n'] as num? ?? 0;
    final habits = (await db.rawQuery(
      'SELECT COUNT(*) n FROM habit_log',
    )).first['n'] as num? ?? 0;
    final active = (await db.rawQuery("""
      SELECT COUNT(*) n FROM (
        SELECT date FROM day_tasks WHERE done=1
        UNION SELECT date FROM habit_log
        UNION SELECT date FROM sport_entries
        UNION SELECT date FROM skill_log
      )
    """)).first['n'] as num? ?? 0;
    final skillMinutes = (await db.rawQuery(
      'SELECT COALESCE(SUM(minutes),0) n FROM skill_log',
    )).first['n'] as num? ?? 0;

    final definitions = [
      _Award('first_task', english ? 'First step' : 'Первый шаг',
          english ? 'Complete your first task.' : 'Выполни первую задачу.', tasks, 1, Icons.flag),
      _Award('tasks_10', english ? 'Getting started' : 'Начало пути',
          english ? 'Complete 10 tasks.' : 'Выполни 10 задач.', tasks, 10, Icons.task_alt),
      _Award('tasks_50', english ? 'Reliable' : 'Надёжность',
          english ? 'Complete 50 tasks.' : 'Выполни 50 задач.', tasks, 50, Icons.verified),
      _Award('tasks_100', english ? 'Momentum' : 'Инерция',
          english ? 'Complete 100 tasks.' : 'Выполни 100 задач.', tasks, 100, Icons.bolt),
      _Award('focus_10h', english ? 'Deep work' : 'Глубокая работа',
          english ? 'Complete 10 hours of focus.' : 'Набери 10 часов фокуса.', focus / 3600, 10, Icons.timer),
      _Award('sport_10', english ? 'Training rhythm' : 'Ритм тренировок',
          english ? 'Train on 10 days.' : 'Тренируйся в 10 разные дни.', sport, 10, Icons.fitness_center),
      _Award('habits_50', english ? 'Habit builder' : 'Строитель привычек',
          english ? 'Complete 50 habits.' : 'Выполни 50 привычек.', habits, 50, Icons.repeat),
      _Award('active_30', english ? 'Consistent month' : 'Месяц регулярности',
          english ? 'Be active on 30 days.' : 'Будь активен 30 дней.', active, 30, Icons.calendar_month),
      _Award('skills_10h', english ? 'Skill builder' : 'Мастер навыков',
          english ? 'Practice skills for 10 hours.' : 'Набери 10 часов практики навыков.', skillMinutes / 60, 10, Icons.school),
    ];

    final previous = await db.query('achievements');
    final old = {for (final row in previous) row['id'] as String: row};
    for (final award in definitions) {
      final unlocked = award.value >= award.target;
      await db.insert(
        'achievements',
        {
          'id': award.id,
          'progress': award.value.clamp(0, award.target),
          'unlocked': unlocked ? 1 : 0,
          'unlocked_at': unlocked
              ? (old[award.id]?['unlocked_at'] as String? ?? DateTime.now().toIso8601String())
              : null,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    if (mounted) {
      setState(() {
        awards = definitions;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final unlocked = awards.where((award) => award.value >= award.target).length;

    return Scaffold(
      appBar: AppBar(title: Text(en ? 'Achievements' : 'Достижения')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(Icons.workspace_premium, size: 38, color: cs.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(en ? 'Your milestones' : 'Твои достижения',
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text(en
                                    ? unlocked.toString() + ' of ' + awards.length.toString() + ' unlocked'
                                    : unlocked.toString() + ' из ' + awards.length.toString() + ' открыто'),
                              ],
                            ),
                          ),
                          Text((unlocked * 100 / awards.length).round().toString() + '%',
                              style: Theme.of(context).textTheme.titleLarge),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...awards.map((award) {
                    final done = award.value >= award.target;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Icon(award.icon, color: done ? cs.primary : cs.onSurfaceVariant, size: 30),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(award.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  Text(award.description, style: Theme.of(context).textTheme.bodySmall),
                                  const SizedBox(height: 7),
                                  LinearProgressIndicator(
                                    value: (award.value / award.target).clamp(0.0, 1.0).toDouble(),
                                  ),
                                  Text(
                                    award.value.clamp(0, award.target).toString() + ' / ' + award.target.toString(),
                                    style: Theme.of(context).textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ),
                            Icon(done ? Icons.check_circle : Icons.lock_outline,
                                color: done ? cs.primary : cs.onSurfaceVariant),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}

class _Award {
  const _Award(this.id, this.title, this.description, this.value, this.target, this.icon);

  final String id;
  final String title;
  final String description;
  final num value;
  final num target;
  final IconData icon;
}
