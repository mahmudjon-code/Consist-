import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../../data/app_database.dart';
import 'sport_repository.dart';

const _weekdaysRu = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
const _weekdaysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class WeeklyWorkoutItem {
  const WeeklyWorkoutItem({required this.id, required this.weekday, required this.exerciseId, required this.sets, required this.reps, required this.position});
  final String id;
  final int weekday;
  final String exerciseId;
  final int sets;
  final int reps;
  final int position;

  factory WeeklyWorkoutItem.fromMap(Map<String, Object?> row) => WeeklyWorkoutItem(
    id: row['id'] as String,
    weekday: row['weekday'] as int,
    exerciseId: row['exercise_id'] as String,
    sets: row['sets_count'] as int,
    reps: row['reps_count'] as int,
    position: row['position'] as int,
  );
}

class WeeklyWorkoutRepository {
  Future<List<WeeklyWorkoutItem>> loadDay(int weekday) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('sport_weekly_plan_items', where: 'weekday = ?', whereArgs: [weekday], orderBy: 'position ASC');
    return rows.map(WeeklyWorkoutItem.fromMap).toList();
  }

  Future<Map<String, bool>> loadDayStatus(int weekday) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('sport_weekly_plan_days', where: 'weekday = ?', whereArgs: [weekday], limit: 1);
    if (rows.isEmpty) return {'configured': false, 'isRest': false};
    return {'configured': (rows.first['configured'] as int) == 1, 'isRest': (rows.first['is_rest'] as int) == 1};
  }

  Future<List<String>> loadWeekSummary(DateTime referenceDate) async {
    final db = await AppDatabase.instance.database;
    final monday = DateTime(referenceDate.year, referenceDate.month, referenceDate.day)
        .subtract(Duration(days: referenceDate.weekday - 1));
    final days = await db.query('sport_weekly_plan_days');
    final items = await db.query('sport_weekly_plan_items', orderBy: 'position ASC');
    final checks = await db.query('sport_weekly_plan_checks');
    String key(DateTime date) =>
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final result = <String>[];
    for (var weekday = 1; weekday <= 7; weekday++) {
      Map<String, Object?>? day;
      for (final row in days) {
        if (row['weekday'] == weekday) { day = row; break; }
      }
      if (day == null || (day['configured'] as int) != 1) {
        result.add('empty');
        continue;
      }
      if ((day['is_rest'] as int) == 1) {
        result.add('rest');
        continue;
      }
      final dateKey = key(monday.add(Duration(days: weekday - 1)));
      final dayItems = items.where((row) => row['weekday'] == weekday).toList();
      if (dayItems.isEmpty) {
        result.add('rest');
        continue;
      }
      var total = 0;
      var completed = 0;
      for (final item in dayItems) {
        final sets = item['sets_count'] as int;
        total += sets;
        for (var setNumber = 1; setNumber <= sets; setNumber++) {
          if (checks.any((row) =>
              row['date'] == dateKey &&
              row['item_id'] == item['id'] &&
              row['set_number'] == setNumber &&
              row['completed'] == 1)) {
            completed++;
          }
        }
      }
      result.add(completed == 0 ? 'planned' : completed == total ? 'done' : 'progress');
    }
    return result;
  }

  Future<Map<String, bool>> loadChecks(String date) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('sport_weekly_plan_checks', where: 'date = ?', whereArgs: [date]);
    return {for (final row in rows) '${row['item_id']}:${row['set_number']}': (row['completed'] as int) == 1};
  }

  Future<void> saveDay(int weekday, List<({String exerciseId, int sets, int reps})> items) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await txn.delete('sport_weekly_plan_items', where: 'weekday = ?', whereArgs: [weekday]);
      await txn.insert('sport_weekly_plan_days', {'weekday': weekday, 'configured': 1, 'is_rest': items.isEmpty ? 1 : 0}, conflictAlgorithm: ConflictAlgorithm.replace);
      for (var i = 0; i < items.length; i++) {
        final item = items[i];
        await txn.insert('sport_weekly_plan_items', {
          'id': 'plan_${weekday}_${DateTime.now().microsecondsSinceEpoch}_$i',
          'weekday': weekday,
          'exercise_id': item.exerciseId,
          'sets_count': item.sets,
          'reps_count': item.reps,
          'position': i,
        });
      }
    });
  }

  Future<void> setCheck({required String date, required String itemId, required int setNumber, required bool completed}) async {
    final db = await AppDatabase.instance.database;
    await db.insert('sport_weekly_plan_checks', {
      'date': date,
      'item_id': itemId,
      'set_number': setNumber,
      'completed': completed ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

class WeeklyWorkoutPlanCard extends ConsumerStatefulWidget {
  const WeeklyWorkoutPlanCard({super.key, required this.exercises, required this.isRussian});
  final List<SportExercise> exercises;
  final bool isRussian;

  @override
  ConsumerState<WeeklyWorkoutPlanCard> createState() => _WeeklyWorkoutPlanCardState();
}

class _WeeklyWorkoutPlanCardState extends ConsumerState<WeeklyWorkoutPlanCard> {
  final _repository = WeeklyWorkoutRepository();
  late DateTime _today;
  late Future<List<WeeklyWorkoutItem>> _itemsFuture;
  late Future<List<String>> _weekSummaryFuture;
  Map<String, bool> _checks = {};
  bool _loadingChecks = true;
  bool _dayConfigured = false;
  bool _isRestDay = false;

  String get _dateKey => '${_today.year.toString().padLeft(4, '0')}-${_today.month.toString().padLeft(2, '0')}-${_today.day.toString().padLeft(2, '0')}';
  String _dayName(int day) => (widget.isRussian ? _weekdaysRu : _weekdaysEn)[day - 1];
  String _exerciseName(String id) {
    for (final exercise in widget.exercises) {
      if (exercise.id == id) return exercise.name;
    }
    return id;
  }
  String _tr(String ru, String en) => widget.isRussian ? ru : en;

  @override
  void initState() {
    super.initState();
    _today = DateTime.now();
    _reload();
  }

  void _reload() {
    _itemsFuture = _repository.loadDay(_today.weekday);
    _weekSummaryFuture = _repository.loadWeekSummary(_today);
    _loadingChecks = true;
    _repository.loadDayStatus(_today.weekday).then((status) {
      if (mounted) setState(() { _dayConfigured = status['configured'] ?? false; _isRestDay = status['isRest'] ?? false; });
    });
    _repository.loadChecks(_dateKey).then((value) {
      if (mounted) setState(() { _checks = value; _loadingChecks = false; });
    });
  }

  Future<void> _toggle(WeeklyWorkoutItem item, int setNumber, bool value) async {
    final key = '${item.id}:$setNumber';
    setState(() => _checks[key] = value);
    try {
      await _repository.setCheck(date: _dateKey, itemId: item.id, setNumber: setNumber, completed: value);
      if (mounted) {
        setState(() {
          _weekSummaryFuture = _repository.loadWeekSummary(_today);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _checks[key] = !value);
    }
  }

  Future<void> _editDay(int weekday) async {
    final existing = await _repository.loadDay(weekday);
    if (!mounted) return;
    final draft = existing.map((e) => (exerciseId: e.exerciseId, sets: e.sets, reps: e.reps)).toList();
    String? selectedId = widget.exercises.isEmpty ? null : widget.exercises.first.id;
    final setsController = TextEditingController(text: '3');
    final repsController = TextEditingController(text: '10');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final available = widget.exercises.where((e) => e.usesReps).toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(18, 8, 18, MediaQuery.of(context).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${_tr('План на', 'Plan for')} ${_dayName(weekday)}', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                if (available.isEmpty)
                  Text(_tr('Сначала добавь упражнение с повторениями.', 'Add a repetition-based exercise first.'))
                else ...[
                  DropdownButtonFormField<String>(
                    value: available.any((e) => e.id == selectedId) ? selectedId : available.first.id,
                    decoration: InputDecoration(labelText: _tr('Упражнение', 'Exercise')),
                    items: available.map((e) => DropdownMenuItem(value: e.id, child: Text(e.name))).toList(),
                    onChanged: (value) => setSheetState(() => selectedId = value),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: TextField(controller: setsController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: _tr('Подходы', 'Sets')))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: repsController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: _tr('Повторы', 'Reps')))),
                    const SizedBox(width: 8),
                    IconButton.filled(onPressed: () {
                      final sets = int.tryParse(setsController.text) ?? 0;
                      final reps = int.tryParse(repsController.text) ?? 0;
                      if (selectedId == null || sets < 1 || sets > 10 || reps < 1 || reps > 100) return;
                      setSheetState(() => draft.add((exerciseId: selectedId!, sets: sets, reps: reps)));
                    }, icon: const Icon(Icons.add)),
                  ]),
                ],
                const SizedBox(height: 10),
                if (draft.isEmpty)
                  Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_tr('Нет упражнений — это день отдыха.', 'No exercises — this is a rest day.')))
                else
                  Flexible(child: ListView.builder(shrinkWrap: true, itemCount: draft.length, itemBuilder: (_, index) {
                    final item = draft[index];
                    final name = _exerciseName(item.exerciseId);
                    return ListTile(dense: true, title: Text(name), subtitle: Text('${item.sets} × ${item.reps}'), trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setSheetState(() => draft.removeAt(index))));
                  })),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () async {
                    await _repository.saveDay(weekday, draft);
                    if (sheetContext.mounted) Navigator.pop(sheetContext);
                    if (mounted) setState(_reload);
                  },
                  child: Text(_tr('Сохранить расписание', 'Save schedule')),
                ),
              ],
            ),
          );
        },
      ),
    );
    setsController.dispose();
    repsController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    return FutureBuilder<List<WeeklyWorkoutItem>>(
      future: _itemsFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <WeeklyWorkoutItem>[];
        final totalSets = items.fold<int>(0, (sum, item) => sum + item.sets);
        final doneSets = items.fold<int>(0, (sum, item) => sum + List.generate(item.sets, (i) => _checks['${item.id}:${i + 1}'] == true ? 1 : 0).fold<int>(0, (a, b) => a + b));
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18), border: Border.all(color: theme.colorScheme.outlineVariant)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.calendar_view_week_rounded, color: accent),
              const SizedBox(width: 8),
              Expanded(child: Text(_tr('Недельный план', 'Weekly plan'), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
              TextButton(onPressed: () => _showWeekEditor(), child: Text(_tr('Настроить', 'Edit'))),
            ]),
            Text('${_dayName(_today.weekday)} · ${_dateKey}', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            FutureBuilder<List<String>>(
              future: _weekSummaryFuture,
              builder: (context, weekSnapshot) {
                final states = weekSnapshot.data ?? List<String>.filled(7, 'empty');
                final completedDays = states.where((state) => state == 'done').length;
                final plannedDays = states.where((state) => state != 'empty' && state != 'rest').length;
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(_tr('Эта неделя', 'This week'), style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700))),
                    Text(_tr('$completedDays из $plannedDays тренировок', '$completedDays of $plannedDays workouts'), style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    for (var i = 0; i < 7; i++) ...[
                      Expanded(child: Column(children: [
                        Container(
                          width: 30, height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: switch (states[i]) {
                              'done' => accent,
                              'progress' => accent.withValues(alpha: 0.48),
                              'planned' => theme.colorScheme.surface,
                              'rest' => theme.colorScheme.surfaceContainerHighest,
                              _ => theme.colorScheme.surface,
                            },
                            border: Border.all(color: states[i] == 'done' ? accent : theme.colorScheme.outlineVariant),
                          ),
                          child: Icon(
                            switch (states[i]) {
                              'done' => Icons.check_rounded,
                              'progress' => Icons.more_horiz_rounded,
                              'rest' => Icons.self_improvement_rounded,
                              'planned' => Icons.circle_outlined,
                              _ => Icons.remove_rounded,
                            },
                            size: 16,
                            color: states[i] == 'done' ? theme.colorScheme.onPrimary : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text((widget.isRussian ? _weekdaysRu : _weekdaysEn)[i].substring(0, 2), style: theme.textTheme.labelSmall),
                      ])),
                    ],
                  ]),
                ]);
              },
            ),
            const SizedBox(height: 10),
            if (snapshot.connectionState == ConnectionState.waiting || _loadingChecks)
              const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
            else if (items.isEmpty && _dayConfigured && _isRestDay)
              Row(children: [
                Icon(Icons.self_improvement_rounded, color: accent),
                const SizedBox(width: 9),
                Expanded(child: Text(_tr('Сегодня запланирован день восстановления. Отдыхай и дай организму восстановиться.', 'Today is a scheduled recovery day. Rest and allow your body to recover.'))),
              ])
            else if (items.isEmpty)
              Row(children: [
                Icon(Icons.edit_calendar_rounded, color: accent),
                const SizedBox(width: 9),
                Expanded(child: Text(_tr('План на сегодня ещё не настроен. Выбери упражнения или отметь день как восстановительный.', 'Today has not been configured yet. Add exercises or set it as a recovery day.'))),
              ])
            else ...[
              Row(children: [
                Expanded(child: Text(_tr('Выполнено подходов', 'Sets completed'), style: theme.textTheme.bodySmall)),
                Text('$doneSets/$totalSets', style: TextStyle(color: accent, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: totalSets == 0 ? 0 : doneSets / totalSets, minHeight: 6),
              const SizedBox(height: 8),
              for (final item in items) ...[
                Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: Text(
                  '${_exerciseName(item.exerciseId)} · ${item.sets} × ${item.reps}',
                  style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                )),
                Wrap(spacing: 6, children: [
                  for (var i = 1; i <= item.sets; i++)
                    FilterChip(
                      label: Text('${_tr('Подход', 'Set')} $i'),
                      selected: _checks['${item.id}:$i'] == true,
                      onSelected: _loadingChecks ? null : (value) => _toggle(item, i, value),
                    ),
                ]),
              ],
              if (doneSets == totalSets)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(_tr('Тренировка завершена! Хорошая работа.', 'Workout completed! Well done.'), style: TextStyle(color: accent, fontWeight: FontWeight.w700))),
            ],
            const Divider(height: 22),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var day = 1; day <= 7; day++)
                ActionChip(label: Text((widget.isRussian ? _weekdaysRu : _weekdaysEn)[day - 1].substring(0, 2)), onPressed: () => _editDay(day)),
            ]),
          ]),
        );
      },
    );
  }

  Future<void> _showWeekEditor() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_tr('Расписание на неделю', 'Weekly schedule'), style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (var day = 1; day <= 7; day++)
            FutureBuilder<List<WeeklyWorkoutItem>>(
              future: _repository.loadDay(day),
              builder: (context, snapshot) => ListTile(
                dense: true,
                title: Text(_dayName(day)),
                subtitle: Text(snapshot.data?.isNotEmpty == true ? _tr('${snapshot.data!.length} упражнений', '${snapshot.data!.length} exercises') : _tr('Открыть настройки дня', 'Configure this day')),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () { Navigator.pop(context); _editDay(day); },
              ),
            ),
        ]),
      )),
    );
  }
}


class WeeklyWorkoutPlanScreen extends StatelessWidget {
  const WeeklyWorkoutPlanScreen({
    super.key,
    required this.exercises,
    required this.isRussian,
  });

  final List<SportExercise> exercises;
  final bool isRussian;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isRussian ? 'План тренировок' : 'Workout plan'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          WeeklyWorkoutPlanCard(
            exercises: exercises,
            isRussian: isRussian,
          ),
        ],
      ),
    );
  }
}
