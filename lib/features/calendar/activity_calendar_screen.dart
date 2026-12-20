import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data_refresh.dart';
import '../../core/strings.dart';
import '../../data/app_database.dart';

class ActivityCalendarScreen extends ConsumerStatefulWidget {
  const ActivityCalendarScreen({super.key});

  @override
  ConsumerState<ActivityCalendarScreen> createState() => _ActivityCalendarScreenState();
}

class _ActivityCalendarScreenState extends ConsumerState<ActivityCalendarScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime selected = DateTime.now();
  Map<String, List<int>> data = {};
  bool loading = true;
  bool get en => !ref.watch(stringsProvider).ru;

  String key(DateTime date) =>
      date.year.toString().padLeft(4, '0') + '-' +
      date.month.toString().padLeft(2, '0') + '-' +
      date.day.toString().padLeft(2, '0');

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
    final start = key(DateTime(month.year, month.month, 1));
    final end = key(DateTime(month.year, month.month + 1, 0));
    final next = <String, List<int>>{};

    final tasks = await db.rawQuery(
      'SELECT date, COUNT(*) total, SUM(CASE WHEN done=1 THEN 1 ELSE 0 END) done FROM day_tasks WHERE date BETWEEN ? AND ? GROUP BY date',
      [start, end],
    );
    final habits = await db.rawQuery(
      'SELECT date, COUNT(*) n FROM habit_log WHERE date BETWEEN ? AND ? GROUP BY date',
      [start, end],
    );
    final sport = await db.rawQuery(
      'SELECT date, COUNT(*) n FROM sport_entries WHERE date BETWEEN ? AND ? GROUP BY date',
      [start, end],
    );
    final skills = await db.rawQuery(
      'SELECT date, COUNT(*) sessions, COALESCE(SUM(minutes),0) minutes FROM skill_log WHERE date BETWEEN ? AND ? GROUP BY date',
      [start, end],
    );

    for (final row in tasks) {
      next[row['date'] as String] = [
        (row['total'] as num?)?.toInt() ?? 0,
        (row['done'] as num?)?.toInt() ?? 0,
        0, 0, 0, 0,
      ];
    }
    for (final row in habits) {
      next.putIfAbsent(row['date'] as String, () => [0, 0, 0, 0, 0, 0])[2] =
          (row['n'] as num?)?.toInt() ?? 0;
    }
    for (final row in sport) {
      next.putIfAbsent(row['date'] as String, () => [0, 0, 0, 0, 0, 0])[3] =
          (row['n'] as num?)?.toInt() ?? 0;
    }
    for (final row in skills) {
      final values = next.putIfAbsent(row['date'] as String, () => [0, 0, 0, 0, 0, 0]);
      values[4] = (row['sessions'] as num?)?.toInt() ?? 0;
      values[5] = (row['minutes'] as num?)?.toInt() ?? 0;
    }

    if (mounted) {
      setState(() {
        data = next;
        loading = false;
      });
    }
  }

  void shift(int delta) {
    setState(() {
      month = DateTime(month.year, month.month + delta);
      final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
      final day = selected.day > daysInMonth ? daysInMonth : selected.day;
      selected = DateTime(month.year, month.month, day);
      loading = true;
    });
    load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(month.year, month.month, 1).weekday;
    final count = DateTime(month.year, month.month + 1, 0).day;
    final values = data[key(selected)] ?? [0, 0, 0, 0, 0, 0];

    return Scaffold(
      appBar: AppBar(title: Text(en ? 'Activity Calendar' : 'Календарь активности')),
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
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              IconButton(onPressed: () => shift(-1), icon: const Icon(Icons.chevron_left)),
                              Expanded(
                                child: Text(
                                  month.year.toString() + '-' + month.month.toString().padLeft(2, '0'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              IconButton(onPressed: () => shift(1), icon: const Icon(Icons.chevron_right)),
                            ],
                          ),
                          Row(
                            children: List.generate(7, (index) => Expanded(
                              child: Center(
                                child: Text((en
                                    ? ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                                    : ['П', 'В', 'С', 'Ч', 'П', 'С', 'В'])[index]),
                              ),
                            )),
                          ),
                          const SizedBox(height: 8),
                          ...List.generate((first - 1 + count + 6) ~/ 7, (week) => Row(
                            children: List.generate(7, (column) {
                              final day = week * 7 + column - first + 2;
                              if (day < 1 || day > count) {
                                return const Expanded(child: SizedBox(height: 42));
                              }
                              final date = DateTime(month.year, month.month, day);
                              final dayData = data[key(date)] ?? [0, 0, 0, 0, 0, 0];
                              final activity = dayData[1] + dayData[2] + dayData[3] + dayData[4];
                              final level = (activity / 3).ceil().clamp(0, 3);
                              final chosen = key(date) == key(selected);
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: InkWell(
                                    onTap: () => setState(() => selected = date),
                                    child: Container(
                                      height: 42,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: Color.lerp(cs.surfaceContainerHighest, cs.primary, level / 3),
                                        borderRadius: BorderRadius.circular(9),
                                        border: chosen ? Border.all(color: cs.primary, width: 2) : null,
                                      ),
                                      child: Text(day.toString()),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          )),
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
                          Text(key(selected), style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 10),
                          _line(Icons.task_alt, en ? 'Tasks completed' : 'Выполнено задач',
                              values[1].toString() + ' / ' + values[0].toString()),
                          _line(Icons.repeat, en ? 'Habit check-ins' : 'Привычки', values[2].toString()),
                          _line(Icons.fitness_center, en ? 'Sport records' : 'Спортивные записи', values[3].toString()),
                          _line(Icons.school, en ? 'Skill sessions' : 'Занятия навыками',
                              values[4].toString() + ' · ' + values[5].toString() + (en ? ' min' : ' мин')),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _line(IconData icon, String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 9),
        Expanded(child: Text(title)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    ),
  );
}
