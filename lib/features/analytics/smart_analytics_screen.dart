import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data_refresh.dart';
import '../../core/strings.dart';
import '../../data/app_database.dart';

class SmartAnalyticsScreen extends ConsumerStatefulWidget {
  const SmartAnalyticsScreen({super.key});

  @override
  ConsumerState<SmartAnalyticsScreen> createState() => _SmartAnalyticsScreenState();
}

class _SmartAnalyticsScreenState extends ConsumerState<SmartAnalyticsScreen> {
  bool loading = true;
  Map<String, int> stats = {};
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
    final db = await AppDatabase.instance.database;
    final current = (await db.rawQuery("""
      SELECT COUNT(*) total,
             COALESCE(SUM(CASE WHEN done=1 THEN 1 ELSE 0 END),0) done,
             COALESCE(SUM(focus_seconds),0) focus
      FROM day_tasks
      WHERE date >= date('now','localtime','-6 days')
        AND date <= date('now','localtime')
    """)).first;
    final previous = (await db.rawQuery("""
      SELECT COUNT(*) total,
             COALESCE(SUM(CASE WHEN done=1 THEN 1 ELSE 0 END),0) done
      FROM day_tasks
      WHERE date >= date('now','localtime','-13 days')
        AND date < date('now','localtime','-6 days')
    """)).first;
    final habits = (await db.rawQuery("""
      SELECT COUNT(*) n FROM habit_log
      WHERE date >= date('now','localtime','-6 days')
        AND date <= date('now','localtime')
    """)).first;
    final sport = (await db.rawQuery("""
      SELECT COUNT(DISTINCT date) n FROM (
        SELECT date FROM sport_entries
        WHERE date >= date('now','localtime','-6 days')
          AND date <= date('now','localtime')
        UNION
        SELECT date FROM sport_timed_records
        WHERE date >= date('now','localtime','-6 days')
          AND date <= date('now','localtime')
      )
    """)).first;
    final skills = (await db.rawQuery("""
      SELECT COALESCE(SUM(minutes),0) minutes, COUNT(*) sessions
      FROM skill_log
      WHERE date >= date('now','localtime','-6 days')
        AND date <= date('now','localtime')
    """)).first;
    final active = (await db.rawQuery("""
      SELECT COUNT(*) n FROM (
        SELECT date FROM day_tasks WHERE date >= date('now','localtime','-6 days')
        AND date <= date('now','localtime')
        UNION SELECT date FROM habit_log WHERE date >= date('now','localtime','-6 days')
        AND date <= date('now','localtime')
        UNION SELECT date FROM sport_entries WHERE date >= date('now','localtime','-6 days')
        AND date <= date('now','localtime')
        UNION SELECT date FROM sport_timed_records WHERE date >= date('now','localtime','-6 days')
        AND date <= date('now','localtime')
        UNION SELECT date FROM skill_log WHERE date >= date('now','localtime','-6 days')
        AND date <= date('now','localtime')
      )
    """)).first;

    if (!mounted) return;
    setState(() {
      stats = {
        'total': (current['total'] as num?)?.toInt() ?? 0,
        'done': (current['done'] as num?)?.toInt() ?? 0,
        'focus': (current['focus'] as num?)?.toInt() ?? 0,
        'previousTotal': (previous['total'] as num?)?.toInt() ?? 0,
        'previousDone': (previous['done'] as num?)?.toInt() ?? 0,
        'habits': (habits['n'] as num?)?.toInt() ?? 0,
        'sport': (sport['n'] as num?)?.toInt() ?? 0,
        'skillMinutes': (skills['minutes'] as num?)?.toInt() ?? 0,
        'skillSessions': (skills['sessions'] as num?)?.toInt() ?? 0,
        'active': (active['n'] as num?)?.toInt() ?? 0,
      };
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = stats['total'] ?? 0;
    final done = stats['done'] ?? 0;
    final previousTotal = stats['previousTotal'] ?? 0;
    final previousDone = stats['previousDone'] ?? 0;
    final pct = total == 0 ? 0 : (done * 100 / total).round();
    final previousPct = previousTotal == 0
        ? 0
        : (previousDone * 100 / previousTotal).round();
    final delta = pct - previousPct;
    final hasPrevious = previousTotal > 0;
    final focusMinutes = (stats['focus'] ?? 0) ~/ 60;
    final skillMinutes = stats['skillMinutes'] ?? 0;

    final items = <List<Object>>[
      [en ? 'Task completion' : 'Выполнение задач', pct.toString() + '%', Icons.task_alt],
      [en ? 'Focus time' : 'Время фокуса', focusMinutes.toString() + 'm', Icons.timer],
      [en ? 'Active days' : 'Активные дни', (stats['active'] ?? 0).toString() + '/7', Icons.bolt],
      [en ? 'Habit check-ins' : 'Привычки', (stats['habits'] ?? 0).toString(), Icons.repeat],
      [en ? 'Training days' : 'Дни тренировок', (stats['sport'] ?? 0).toString(), Icons.fitness_center],
      [en ? 'Skill practice' : 'Практика навыков', skillMinutes.toString() + 'm', Icons.school],
    ];

    return Scaffold(
      appBar: AppBar(title: Text(en ? 'Smart Analytics' : 'Умная аналитика')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text(en ? 'Last 7 days' : 'Последние 7 дней',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    childAspectRatio: 1.55,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    children: items.map((item) => Card(
                      child: Padding(
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(item[2] as IconData, color: cs.primary),
                            const SizedBox(height: 8),
                            Text(item[1] as String, style: Theme.of(context).textTheme.titleLarge),
                            Text(item[0] as String, style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    )).toList(),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(en ? 'Task completion rate' : 'Доля выполненных задач'),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 10),
                          const SizedBox(height: 8),
                          Text(done.toString() + ' / ' + total.toString()),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(en ? 'Compared with previous 7 days' : 'Сравнение с предыдущими 7 днями',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Text(
                            hasPrevious
                                ? (delta > 0 ? '+' : '') + delta.toString() + ' pp'
                                : (en ? 'Not enough previous data yet' : 'Пока недостаточно данных для сравнения'),
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color: !hasPrevious ? cs.onSurfaceVariant : delta >= 0 ? Colors.green : cs.error,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            hasPrevious
                                ? (en ? 'Previous period: ' : 'Предыдущий период: ') + previousPct.toString() + '%'
                                : (en ? 'Comparison will appear after task history is available.' : 'Сравнение появится, когда накопится история задач.'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(en ? 'Smart insight' : 'Полезный вывод',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 7),
                          Text(
                            pct >= 80
                                ? (en ? 'Strong execution this week. Keep the same sustainable pace.' : 'На этой неделе высокий процент выполнения. Сохраняй устойчивый темп.')
                                : pct < 40
                                    ? (en ? 'Choose one important task and complete it before adding more.' : 'Выбери одну важную задачу и заверши её, прежде чем добавлять новые.')
                                    : (en ? 'You are building consistency. Focus on repeating small actions.' : 'Ты формируешь регулярность. Сосредоточься на повторении небольших действий.'),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            en
                                ? (stats['skillSessions'] ?? 0).toString() + ' skill practice sessions · ' + skillMinutes.toString() + ' minutes'
                                : (stats['skillSessions'] ?? 0).toString() + ' занятий навыками · ' + skillMinutes.toString() + ' минут',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    en ? 'All calculations use local app data.' : 'Все расчёты выполняются по локальным данным приложения.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
    );
  }
}
