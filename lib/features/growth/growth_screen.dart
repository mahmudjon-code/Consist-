import 'package:flutter/material.dart';

import '../../data/app_database.dart';

class GrowthScreen extends StatefulWidget {
  const GrowthScreen({super.key});

  @override
  State<GrowthScreen> createState() => _GrowthScreenState();
}

class _GrowthScreenState extends State<GrowthScreen> {
  final Map<String, _GrowthDay> _days = {};

  bool _loading = true;
  String _metric = 'tasks';

  late DateTime _selectedDate;
  late DateTime _visibleMonth;

  Color get _accent => Theme.of(context).colorScheme.primary;
  Color get _surface => Theme.of(context).colorScheme.surface;
  Color get _card => Theme.of(context).colorScheme.surfaceContainerHighest;
  Color get _border => Theme.of(context).colorScheme.outlineVariant;
  Color get _text => Theme.of(context).colorScheme.onSurface;
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _visibleMonth = DateTime(now.year, now.month);
    _load();
  }

  String _dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  _GrowthDay _day(String key) {
    return _days.putIfAbsent(key, () => _GrowthDay());
  }

  int _number(Object? value) => (value as num?)?.toInt() ?? 0;

  double _decimal(Object? value) => (value as num?)?.toDouble() ?? 0;

  Future<void> _load() async {
    setState(() => _loading = true);

    try {
      final db = await AppDatabase.instance.database;
      final next = <String, _GrowthDay>{};

      final taskRows = await db.rawQuery('''
        SELECT
          date,
          COUNT(*) AS total,
          SUM(CASE WHEN done = 1 THEN 1 ELSE 0 END) AS completed,
          SUM(focus_seconds) AS focus
        FROM day_tasks
        GROUP BY date
      ''');

      for (final row in taskRows) {
        final day = next.putIfAbsent(
          row['date'] as String,
          () => _GrowthDay(),
        );
        day.tasksTotal = _number(row['total']);
        day.tasksDone = _number(row['completed']);
        day.focusSeconds = _number(row['focus']);
      }

      final habitRows = await db.rawQuery('''
        SELECT date, COUNT(*) AS completed
        FROM habit_log
        GROUP BY date
      ''');

      for (final row in habitRows) {
        final day = next.putIfAbsent(
          row['date'] as String,
          () => _GrowthDay(),
        );
        day.habitsDone = _number(row['completed']);
      }

      final sportRows = await db.rawQuery('''
        SELECT
          e.date,
          COUNT(*) AS records,
          SUM(
            CASE WHEN x.unit = 'reps' THEN e.amount ELSE 0 END
          ) AS repetitions,
          SUM(
            CASE WHEN x.unit = 'min' THEN e.amount ELSE 0 END
          ) AS minutes
        FROM sport_entries e
        INNER JOIN sport_exercises x
          ON x.id = e.exercise_id
        GROUP BY e.date
      ''');

      for (final row in sportRows) {
        final day = next.putIfAbsent(
          row['date'] as String,
          () => _GrowthDay(),
        );
        day.sportRecords = _number(row['records']);
        day.repetitions = _decimal(row['repetitions']);
        day.sportMinutes = _decimal(row['minutes']);
      }

      final skippedRows = await db.query(
        'days',
        columns: ['date'],
        where: 'skipped = 1',
      );

      for (final row in skippedRows) {
        final key = row['date'] as String;
        next.putIfAbsent(key, () => _GrowthDay()).skipped = true;
      }

      if (!mounted) return;

      setState(() {
        _days
          ..clear()
          ..addAll(next);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка загрузки статистики: $error')),
      );
    }
  }

  _GrowthDay _statsFor(DateTime date) {
    return _days[_dateKey(date)] ?? _GrowthDay();
  }

  double _valueFor(DateTime date) {
    final day = _statsFor(date);

    switch (_metric) {
      case 'focus':
        return day.focusSeconds / 60;
      case 'sport':
        return day.sportRecords.toDouble();
      default:
        return day.tasksTotal == 0
            ? 0
            : day.tasksDone * 100 / day.tasksTotal;
    }
  }

  String _metricValue(double value) {
    switch (_metric) {
      case 'focus':
        return '${value.round()}';
      case 'sport':
        return '${value.round()}';
      default:
        return '${value.round()}%';
    }
  }

  String get _metricUnit {
    switch (_metric) {
      case 'focus':
        return 'минуты';
      case 'sport':
        return 'записи';
      default:
        return 'выполнение задач';
    }
  }

  String _monthName(int month) {
    const names = [
      'Январь',
      'Февраль',
      'Март',
      'Апрель',
      'Май',
      'Июнь',
      'Июль',
      'Август',
      'Сентябрь',
      'Октябрь',
      'Ноябрь',
      'Декабрь',
    ];
    return names[month - 1];
  }

  String _weekday(DateTime date) {
    const names = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    return names[date.weekday - 1];
  }

  String _fullDate(DateTime date) {
    return '${date.day} ${_monthName(date.month).toLowerCase()} ${date.year}';
  }

  List<DateTime> _lastSevenDays() {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 6));

    return List.generate(
      7,
      (index) => start.add(Duration(days: index)),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Рост',
          style: TextStyle(
            color: _text,
            fontSize: 29,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Твой прогресс в цифрах и днях.',
          style: TextStyle(color: _muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _summary() {
    final days = _lastSevenDays();
    var activeDays = 0;
    var completedTasks = 0;
    var focusSeconds = 0;

    for (final date in days) {
      final day = _statsFor(date);
      if (day.hasActivity) activeDays++;
      completedTasks += day.tasksDone;
      focusSeconds += day.focusSeconds;
    }

    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            Icons.calendar_month_rounded,
            'Активные дни',
            '$activeDays/7',
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _summaryCard(
            Icons.check_circle_outline_rounded,
            'Задачи',
            '$completedTasks',
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _summaryCard(
            Icons.timer_outlined,
            'Фокус',
            '${focusSeconds ~/ 60} мин',
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _accent, size: 19),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _text,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _muted, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _graph() {
    final dates = _lastSevenDays();
    final values = dates.map(_valueFor).toList();
    final maxValue = values.fold<double>(
      0,
      (max, value) => value > max ? value : max,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Последние 7 дней',
            style: TextStyle(
              color: _text,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _metricUnit,
            style: TextStyle(color: _muted, fontSize: 11),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _metricChip('tasks', 'Задачи'),
              _metricChip('focus', 'Фокус'),
              _metricChip('sport', 'Спорт'),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 145,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(7, (index) {
                final value = values[index];
                final height = maxValue == 0
                    ? 3.0
                    : (value / maxValue * 92).clamp(3.0, 92.0);

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          _metricValue(value),
                          style: TextStyle(
                            color: _muted,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: 19,
                              height: height,
                              decoration: BoxDecoration(
                                color: _accent.withOpacity(
                                  value == 0 ? 0.16 : 0.85,
                                ),
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _weekday(dates[index]),
                          style: TextStyle(
                            color: _muted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
          if (values.every((value) => value == 0)) ...[
            const SizedBox(height: 8),
            Text(
              'Пока нет данных для этого графика.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metricChip(String value, String label) {
    final selected = _metric == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _metric = value),
      labelStyle: TextStyle(
        color: selected ? _accent : _muted,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: _accent.withOpacity(0.14),
      backgroundColor: _surface,
      side: BorderSide(
        color: selected ? _accent.withOpacity(0.5) : _border,
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _calendar() {
    final firstDay = DateTime(
      _visibleMonth.year,
      _visibleMonth.month,
      1,
    );
    final daysInMonth = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    final leading = firstDay.weekday - 1;
    final totalCells = ((leading + daysInMonth + 6) ~/ 7) * 7;

    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    final canGoForward = _visibleMonth.isBefore(currentMonth);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _visibleMonth = DateTime(
                      _visibleMonth.year,
                      _visibleMonth.month - 1,
                    );
                  });
                },
                icon: const Icon(Icons.chevron_left_rounded),
                color: _text,
              ),
              Expanded(
                child: Text(
                  '${_monthName(_visibleMonth.month)} ${_visibleMonth.year}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: canGoForward
                    ? () {
                        setState(() {
                          _visibleMonth = DateTime(
                            _visibleMonth.year,
                            _visibleMonth.month + 1,
                          );
                        });
                      }
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
                color: _text,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс']
                .map(
                  (name) => Expanded(
                    child: Center(
                      child: Text(
                        name,
                        style: TextStyle(
                          color: _muted,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 9),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate:
                const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 7,
              crossAxisSpacing: 5,
              childAspectRatio: 0.9,
            ),
            itemBuilder: (context, index) {
              final dayNumber = index - leading + 1;

              if (dayNumber < 1 || dayNumber > daysInMonth) {
                return const SizedBox.shrink();
              }

              final date = DateTime(
                _visibleMonth.year,
                _visibleMonth.month,
                dayNumber,
              );
              final key = _dateKey(date);
              final stats = _statsFor(date);
              final selected = _dateKey(_selectedDate) == key;
              final isToday = _dateKey(now) == key;

              final opacity = !stats.hasActivity
                  ? 0.07
                  : stats.tasksDone + stats.habitsDone +
                              stats.sportRecords >=
                          5
                      ? 0.65
                      : 0.32;

              return InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () {
                  setState(() => _selectedDate = date);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: selected
                        ? _accent.withOpacity(0.24)
                        : _accent.withOpacity(opacity),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected || isToday
                          ? _accent
                          : Colors.transparent,
                      width: selected ? 1.6 : 1,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '$dayNumber',
                      style: TextStyle(
                        color: selected ? _accent : _text,
                        fontSize: 12,
                        fontWeight: selected || isToday
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: _accent.withOpacity(0.65),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Есть активность',
                style: TextStyle(color: _muted, fontSize: 10),
              ),
              const SizedBox(width: 15),
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  border: Border.all(color: _accent),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Сегодня',
                style: TextStyle(color: _muted, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _selectedDay() {
    final day = _statsFor(_selectedDate);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _fullDate(_selectedDate),
            style: TextStyle(
              color: _text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          _detailRow(
            Icons.task_alt_rounded,
            'Задачи',
            '${day.tasksDone} из ${day.tasksTotal}',
          ),
          _detailRow(
            Icons.repeat_rounded,
            'Привычки',
            '${day.habitsDone} выполнено',
          ),
          _detailRow(
            Icons.fitness_center_rounded,
            'Спортивные записи',
            '${day.sportRecords}',
          ),
          _detailRow(
            Icons.timer_outlined,
            'Фокусировка',
            '${day.focusSeconds ~/ 60} мин',
          ),
          if (day.skipped)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Этот день был отмечен как день отдыха.',
                style: TextStyle(color: _muted, fontSize: 11),
              ),
            ),
          if (!day.hasActivity && !day.skipped)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'За этот день пока нет сохранённой активности.',
                style: TextStyle(color: _muted, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: _accent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: _text,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: _accent),
      );
    }

    return RefreshIndicator(
      color: _accent,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          _header(),
          const SizedBox(height: 18),
          _summary(),
          const SizedBox(height: 22),
          _graph(),
          const SizedBox(height: 24),
          Text(
            'Календарь активности',
            style: TextStyle(
              color: _text,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          _calendar(),
          const SizedBox(height: 14),
          _selectedDay(),
        ],
      ),
    );
  }
}

class _GrowthDay {
  int tasksTotal = 0;
  int tasksDone = 0;
  int focusSeconds = 0;
  int habitsDone = 0;
  int sportRecords = 0;
  double repetitions = 0;
  double sportMinutes = 0;
  bool skipped = false;

  bool get hasActivity =>
      tasksTotal > 0 ||
      habitsDone > 0 ||
      sportRecords > 0 ||
      focusSeconds > 0;
}
