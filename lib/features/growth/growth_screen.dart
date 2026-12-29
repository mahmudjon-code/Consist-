import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/data_refresh.dart';
import '../../core/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import 'growth_extra_sections.dart';
import '../analytics/smart_analytics_screen.dart';
import '../achievements/achievement_system_screen.dart';

class GrowthScreen extends ConsumerStatefulWidget {
  const GrowthScreen({super.key});

  @override
  ConsumerState<GrowthScreen> createState() => _GrowthScreenState();
}

class _GrowthScreenState extends ConsumerState<GrowthScreen> {
  bool _english = false;
  String _t(String ru, String en) => _english ? en : ru;
  final Map<String, _GrowthDay> _days = {};
  final List<_CategoryDay> _categoryRows = [];
  final Map<String, List<_SportCalendarEntry>> _sportEntriesByDate = {};

  bool _loading = true;
  String _metric = 'tasks';
  int _periodDays = 7;

  late DateTime _selectedDate;
  late DateTime _visibleMonth;
  late DateTime _selectedSportDate;
  late DateTime _sportVisibleMonth;

  static const int _categoryCount = 6;

  String _categoryName(int index) {
    const ru = ['Без категории', 'Учёба', 'Спорт', 'Работа', 'Здоровье', 'Другое'];
    const en = ['Uncategorized', 'Study', 'Sport', 'Work', 'Health', 'Other'];
    return (_english ? en : ru)[index.clamp(0, _categoryCount - 1).toInt()];
  }

  Color get _accent => Theme.of(context).colorScheme.primary;
  Color get _surface => Theme.of(context).colorScheme.surface;
  Color get _card =>
      Theme.of(context).colorScheme.surfaceContainerHighest;
  Color get _border => Theme.of(context).colorScheme.outlineVariant;
  Color get _text => Theme.of(context).colorScheme.onSurface;
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;

  @override
  void initState() {
    super.initState();
    appDataRevision.addListener(_onAppDataChanged);

    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _visibleMonth = DateTime(now.year, now.month);
    _selectedSportDate = DateTime(now.year, now.month, now.day);
    _sportVisibleMonth = DateTime(now.year, now.month);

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
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');

    return '$y-$m-$d';
  }

  DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _periodStart(int days) {
    return _today().subtract(Duration(days: days - 1));
  }

  _GrowthDay _statsFor(DateTime date) {
    return _days[_dateKey(date)] ?? _GrowthDay();
  }

  int _number(Object? value) {
    return (value as num?)?.toInt() ?? 0;
  }

  double _decimal(Object? value) {
    return (value as num?)?.toDouble() ?? 0;
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() => _loading = true);
    }

    try {
      final db = await AppDatabase.instance.database;

      final nextDays = <String, _GrowthDay>{};
      final nextCategories = <_CategoryDay>[];

      // ---------------------------------------------------------
      // TASKS AND FOCUS
      // ---------------------------------------------------------

      final taskRows = await db.rawQuery('''
        SELECT
          date,
          COUNT(*) AS total,
          SUM(
            CASE WHEN done = 1 THEN 1 ELSE 0 END
          ) AS completed,
          SUM(focus_seconds) AS focus
        FROM day_tasks
        GROUP BY date
      ''');

      for (final row in taskRows) {
        final key = row['date'] as String;

        final day = nextDays.putIfAbsent(
          key,
          () => _GrowthDay(),
        );

        day.tasksTotal = _number(row['total']);
        day.tasksDone = _number(row['completed']);
        day.focusSeconds = _number(row['focus']);
      }

      // ---------------------------------------------------------
      // CATEGORY ANALYTICS
      // ---------------------------------------------------------

      final categoryRows = await db.rawQuery('''
        SELECT
          date,
          category,
          COUNT(*) AS total,
          SUM(
            CASE WHEN done = 1 THEN 1 ELSE 0 END
          ) AS completed,
          SUM(
            CASE WHEN done = 1 THEN minutes ELSE 0 END
          ) AS completed_minutes
        FROM day_tasks
        GROUP BY date, category
      ''');

      for (final row in categoryRows) {
        nextCategories.add(
          _CategoryDay(
            date: row['date'] as String,
            category: _number(row['category']),
            total: _number(row['total']),
            completed: _number(row['completed']),
            completedMinutes: _number(row['completed_minutes']),
          ),
        );
      }

      // ---------------------------------------------------------
      // HABITS
      // ---------------------------------------------------------

      final habitRows = await db.rawQuery('''
        SELECT
          date,
          COUNT(*) AS completed
        FROM habit_log
        GROUP BY date
      ''');

      for (final row in habitRows) {
        final key = row['date'] as String;

        final day = nextDays.putIfAbsent(
          key,
          () => _GrowthDay(),
        );

        day.habitsDone = _number(row['completed']);
      }

      // ---------------------------------------------------------
      // SPORT
      // ---------------------------------------------------------

      final sportRows = await db.rawQuery('''
        WITH sport_activity AS (
          SELECT date, exercise_id, amount
          FROM sport_entries
          UNION ALL
          SELECT date, exercise_id, CAST(repetitions AS REAL) AS amount
          FROM sport_timed_records
        )
        SELECT
          a.date,
          COUNT(*) AS records,
          SUM(
            CASE
              WHEN x.unit = 'reps' THEN a.amount
              ELSE 0
            END
          ) AS repetitions,
          SUM(
            CASE
              WHEN x.unit = 'min' THEN a.amount
              ELSE 0
            END
          ) AS minutes
        FROM sport_activity a
        INNER JOIN sport_exercises x
          ON x.id = a.exercise_id
        GROUP BY a.date
      ''');

      for (final row in sportRows) {
        final key = row['date'] as String;

        final day = nextDays.putIfAbsent(
          key,
          () => _GrowthDay(),
        );

        day.sportRecords = _number(row['records']);
        day.repetitions = _decimal(row['repetitions']);
        day.sportMinutes = _decimal(row['minutes']);
      }

      // Detailed sport history for the dedicated sport calendar.
      final sportDetailRows = await db.rawQuery('''
        SELECT
          e.date AS date,
          x.name AS exercise_name,
          x.unit AS unit,
          e.amount AS amount,
          NULL AS duration_seconds,
          0 AS timed_test,
          e.created_at AS created_at
        FROM sport_entries e
        INNER JOIN sport_exercises x ON x.id = e.exercise_id
        UNION ALL
        SELECT
          t.date AS date,
          x.name AS exercise_name,
          'reps' AS unit,
          t.repetitions AS amount,
          t.duration_seconds AS duration_seconds,
          1 AS timed_test,
          t.created_at AS created_at
        FROM sport_timed_records t
        INNER JOIN sport_exercises x ON x.id = t.exercise_id
        ORDER BY date DESC, created_at DESC
      ''');

      final nextSportEntries = <String, List<_SportCalendarEntry>>{};
      for (final row in sportDetailRows) {
        final key = row['date'] as String;
        nextSportEntries.putIfAbsent(key, () => []).add(
          _SportCalendarEntry(
            exerciseName: row['exercise_name']?.toString() ?? '',
            unit: row['unit']?.toString() ?? 'reps',
            amount: _decimal(row['amount']),
            durationSeconds: (row['duration_seconds'] as num?)?.toInt(),
            isTimedTest: _number(row['timed_test']) == 1,
          ),
        );
      }

      // ---------------------------------------------------------
      // SLEEP DATA
      // ---------------------------------------------------------

      final sleepRows = await db.query(
        'days',
        columns: ['date', 'sleep_minutes'],
      );

      for (final row in sleepRows) {
        final key = row['date'] as String;

        final day = nextDays.putIfAbsent(
          key,
          () => _GrowthDay(),
        );

        day.sleepMinutes = row['sleep_minutes'] == null
            ? null
            : _number(row['sleep_minutes']);
      }

      // ---------------------------------------------------------
      // SKIPPED DAYS
      // ---------------------------------------------------------

      final skippedRows = await db.query(
        'days',
        columns: ['date'],
        where: 'skipped = 1',
      );

      for (final row in skippedRows) {
        final key = row['date'] as String;

        nextDays
            .putIfAbsent(key, () => _GrowthDay())
            .skipped = true;
      }

      if (!mounted) return;

      setState(() {
        _days
          ..clear()
          ..addAll(nextDays);

        _categoryRows
          ..clear()
          ..addAll(nextCategories);

        _sportEntriesByDate
          ..clear()
          ..addAll(nextSportEntries);

        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() => _loading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _t('Ошибка загрузки статистики: $error', 'Could not load statistics: $error'),
          ),
        ),
      );
    }
  }

  // =============================================================
  // PERIOD STATISTICS
  // =============================================================

  _PeriodStats _calculatePeriod(
    DateTime start,
    DateTime end,
  ) {
    var totalTasks = 0;
    var completedTasks = 0;
    var activeDays = 0;

    var sleepTotal = 0;
    var sleepCount = 0;

    DateTime? bestDate;
    DateTime? worstDate;

    var bestPercent = -1.0;
    var worstPercent = 101.0;

    var cursor = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);

    while (!cursor.isAfter(last)) {
      final day = _statsFor(cursor);

      totalTasks += day.tasksTotal;
      completedTasks += day.tasksDone;

      if (day.hasActivity) {
        activeDays++;
      }

      final sleep = day.sleepMinutes;

      if (sleep != null && sleep > 0) {
        sleepTotal += sleep;
        sleepCount++;
      }

      if (day.tasksTotal > 0) {
        final percent =
            day.tasksDone * 100 / day.tasksTotal;

        if (percent > bestPercent) {
          bestPercent = percent;
          bestDate = cursor;
        }

        if (percent < worstPercent) {
          worstPercent = percent;
          worstDate = cursor;
        }
      }

      cursor = cursor.add(const Duration(days: 1));
    }

    return _PeriodStats(
      totalTasks: totalTasks,
      completedTasks: completedTasks,
      activeDays: activeDays,
      sleepTotal: sleepTotal,
      sleepCount: sleepCount,
      bestDate: bestDate,
      bestPercent: bestPercent < 0 ? 0 : bestPercent,
      worstDate: worstDate,
      worstPercent: worstPercent > 100 ? 0 : worstPercent,
    );
  }

  _PeriodStats get _currentPeriod {
    return _calculatePeriod(
      _periodStart(_periodDays),
      _today(),
    );
  }

  _PeriodStats get _previousPeriod {
    final end = _periodStart(_periodDays)
        .subtract(const Duration(days: 1));

    final start = end.subtract(
      Duration(days: _periodDays - 1),
    );

    return _calculatePeriod(start, end);
  }

  double _productivity(_PeriodStats stats) {
    if (stats.totalTasks == 0) return 0;

    return stats.completedTasks * 100 / stats.totalTasks;
  }

  double get _averageSleep {
    final stats = _currentPeriod;

    if (stats.sleepCount == 0) return 0;

    return stats.sleepTotal / stats.sleepCount;
  }

  double get _productivityChange {
    return _productivity(_currentPeriod) -
        _productivity(_previousPeriod);
  }

  // =============================================================
  // CATEGORY STATISTICS
  // =============================================================

  List<_CategoryStats> get _categoryStats {
    final start = _dateKey(_periodStart(_periodDays));
    final end = _dateKey(_today());

    final result = List.generate(
      _categoryCount,
      (index) => _CategoryStats(category: index),
    );

    for (final row in _categoryRows) {
      if (row.date.compareTo(start) < 0 ||
          row.date.compareTo(end) > 0) {
        continue;
      }

      if (row.category < 0 ||
          row.category >= result.length) {
        continue;
      }

      final stats = result[row.category];

      stats.total += row.total;
      stats.completed += row.completed;
      stats.completedMinutes += row.completedMinutes;
    }

    return result;
  }

  int get _categoryCompletedTotal {
    return _categoryStats.fold(
      0,
      (sum, item) => sum + item.completed,
    );
  }

  // =============================================================
  // DATE HELPERS
  // =============================================================

  String _monthName(int month) {
    final names = [
      _t('Январь', 'January'),
      _t('Февраль', 'February'),
      _t('Март', 'March'),
      _t('Апрель', 'April'),
      _t('Май', 'May'),
      _t('Июнь', 'June'),
      _t('Июль', 'July'),
      _t('Август', 'August'),
      _t('Сентябрь', 'September'),
      _t('Октябрь', 'October'),
      _t('Ноябрь', 'November'),
      _t('Декабрь', 'December'),
    ];

    return names[month - 1];
  }

  String _weekday(DateTime date) {
    final names = [
      _t('Пн', 'Mon'),
      _t('Вт', 'Tue'),
      _t('Ср', 'Wed'),
      _t('Чт', 'Thu'),
      _t('Пт', 'Fri'),
      _t('Сб', 'Sat'),
      _t('Вс', 'Sun'),
    ];

    return names[date.weekday - 1];
  }

  String _fullDate(DateTime date) {
    return '${date.day} '
        '${_monthName(date.month).toLowerCase()} '
        '${date.year}';
  }

  String _shortDate(DateTime? date) {
    if (date == null) return '—';

    return '${date.day} ${_monthName(date.month).toLowerCase()}';
  }

  // =============================================================
  // HEADER
  // =============================================================

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _t('Рост', 'Growth'),
          style: TextStyle(
            color: _text,
            fontSize: 29,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _t('Твой прогресс в цифрах и днях.', 'Your progress in numbers and days.'),
          style: TextStyle(
            color: _muted,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  // =============================================================
  // PERIOD SELECTOR
  // =============================================================

  Widget _periodSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          _periodButton(7, _t('7 дней', '7 days')),
          _periodButton(30, _t('30 дней', '30 days')),
          _periodButton(90, _t('90 дней', '90 days')),
        ],
      ),
    );
  }

  Widget _periodButton(int days, String label) {
    final selected = _periodDays == days;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _periodDays = days);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? _accent.withOpacity(0.17)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? _accent.withOpacity(0.45)
                  : Colors.transparent,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? _accent : _muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =============================================================
  // SUMMARY CARDS
  // =============================================================

  Widget _dualProgress() {
    final stats = _currentPeriod;
    var sportDays = 0;
    var sportRecords = 0;
    var cursor = _periodStart(_periodDays);
    final end = _today();

    while (!cursor.isAfter(end)) {
      final day = _statsFor(cursor);
      if (day.sportRecords > 0) sportDays++;
      sportRecords += day.sportRecords;
      cursor = cursor.add(const Duration(days: 1));
    }

    final taskProgress = stats.totalTasks == 0
        ? 0.0
        : stats.completedTasks / stats.totalTasks;
    final sportProgress = sportDays / _periodDays;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _t('Два направления прогресса', 'Two areas of progress'),
          style: TextStyle(
            color: _text,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _independentProgressCard(
                icon: Icons.task_alt_rounded,
                title: _t('Задачи', 'Tasks'),
                value: '${stats.completedTasks}/${stats.totalTasks}',
                subtitle: _t('Выполнено за $_periodDays дней', 'Completed in $_periodDays days'),
                progress: taskProgress,
                color: _accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _independentProgressCard(
                icon: Icons.fitness_center_rounded,
                title: _t('Спорт', 'Sport'),
                value: '$sportDays/$_periodDays',
                subtitle: _t('$sportRecords записей', '$sportRecords records'),
                progress: sportProgress,
                color: const Color(0xFF20B7C9),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _independentProgressCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required double progress,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _text,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 2,
            style: TextStyle(color: _muted, fontSize: 10),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0).toDouble(),
              minHeight: 7,
              color: color,
              backgroundColor: _border,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${(progress * 100).round()}%',
            style: TextStyle(
              color: _muted,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary() {
    final stats = _currentPeriod;
    final productivity = _productivity(stats);

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.75,
      children: [
        _summaryCard(
          Icons.trending_up_rounded,
          _t('Продуктивность', 'Productivity'),
          '${productivity.round()}%',
          _t('${stats.completedTasks} из ${stats.totalTasks} задач', '${stats.completedTasks} of ${stats.totalTasks} tasks'),
        ),
        _summaryCard(
          Icons.calendar_month_rounded,
          _t('Активные дни', 'Active days'),
          '${stats.activeDays}/${_periodDays}',
          _t('Дней с активностью', 'Days with activity'),
        ),
        _summaryCard(
          Icons.check_circle_outline_rounded,
          _t('Выполнено задач', 'Completed tasks'),
          '${stats.completedTasks}',
          _t('За выбранный период', 'For the selected period'),
        ),
        _summaryCard(
          Icons.bedtime_outlined,
          _t('Средний сон', 'Average sleep'),
          _averageSleep == 0
              ? '—'
              : _t('${(_averageSleep / 60).toStringAsFixed(1)} ч', '${(_averageSleep / 60).toStringAsFixed(1)} h'),
          stats.sleepCount == 0
              ? _t('Нет записей о сне', 'No sleep records')
              : _t('${stats.sleepCount} дней · цель 7–8 ч', '${stats.sleepCount} days · goal 7–8 h'),
        ),
      ],
    );
  }

  Widget _summaryCard(
    IconData icon,
    String label,
    String value,
    String subtitle,
  ) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: _accent, size: 17),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _text,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _muted,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  // =============================================================
  // PERIOD COMPARISON
  // =============================================================

  Widget _comparison() {
    final current = _currentPeriod;
    final previous = _previousPeriod;

    final currentPercent = _productivity(current);
    final previousPercent = _productivity(previous);
    final change = _productivityChange;

    final hasPrevious = previous.totalTasks > 0;

    final changeText = !hasPrevious
        ? _t('Недостаточно данных за прошлый период', 'Not enough data for the previous period')
        : change > 0
            ? _t('+${change.toStringAsFixed(1)} п.п.', '+${change.toStringAsFixed(1)} pp')
            : change < 0
                ? _t('${change.toStringAsFixed(1)} п.п.', '${change.toStringAsFixed(1)} pp')
                : _t('Без изменений', 'No change');

    final changeColor = !hasPrevious
        ? _muted
        : change > 0
            ? const Color(0xFF34D399)
            : change < 0
                ? const Color(0xFFF87171)
                : _muted;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('Сравнение периодов', 'Period comparison'),
            style: TextStyle(
              color: _text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: _comparisonValue(
                  _t('Текущий период', 'Current period'),
                  '${currentPercent.round()}%',
                ),
              ),
              Expanded(
                child: _comparisonValue(
                  _t('Предыдущий период', 'Previous period'),
                  hasPrevious
                      ? '${previousPercent.round()}%'
                      : '—',
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF8B7CFF),
                      Color(0xFF4657D8),
                      Color(0xFF263A91),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: const Color(0xFFB8B0FF).withOpacity(0.75),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4657D8).withOpacity(0.34),
                      blurRadius: 11,
                      offset: const Offset(0, 5),
                    ),
                    const BoxShadow(
                      color: Color(0x668B7CFF),
                      blurRadius: 2,
                      offset: Offset(-1, -2),
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(
                    change > 0
                        ? Icons.arrow_upward_rounded
                        : change < 0
                            ? Icons.arrow_downward_rounded
                            : Icons.remove_rounded,
                    color: Colors.white,
                    size: 21,
                    shadows: const [
                      Shadow(
                        color: Color(0xAA10184F),
                        blurRadius: 4,
                        offset: Offset(1, 2),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  changeText,
                  style: TextStyle(
                    color: changeColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _comparisonValue(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: _muted,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: _text,
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // =============================================================
  // BEST AND WEAKEST DAYS
  // =============================================================

  Widget _bestWorstDays() {
    final stats = _currentPeriod;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('Результаты дней', 'Daily results'),
            style: TextStyle(
              color: _text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          _dayResultRow(
            Icons.emoji_events_outlined,
            _t('Лучший день', 'Best day'),
            _shortDate(stats.bestDate),
            stats.bestDate == null
                ? _t('Нет данных', 'No data')
                : _t('${stats.bestPercent.round()}% задач', '${stats.bestPercent.round()}% of tasks'),
            const Color(0xFF34D399),
          ),
          const SizedBox(height: 12),
          _dayResultRow(
            Icons.trending_down_rounded,
            _t('Слабейший день', 'Lowest day'),
            _shortDate(stats.worstDate),
            stats.worstDate == null
                ? _t('Нет данных', 'No data')
                : _t('${stats.worstPercent.round()}% задач', '${stats.worstPercent.round()}% of tasks'),
            const Color(0xFFF59E0B),
          ),
        ],
      ),
    );
  }

  Widget _dayResultRow(
    IconData icon,
    String label,
    String date,
    String value,
    Color color,
  ) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: _text,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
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
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // =============================================================
  // GRAPH
  // =============================================================

  List<DateTime> _graphDates() {
    final start = _periodStart(_periodDays);

    return List.generate(
      _periodDays,
      (index) => start.add(Duration(days: index)),
    );
  }

  double _valueFor(DateTime date) {
    final day = _statsFor(date);

    switch (_metric) {
      case 'focus':
        return day.focusSeconds / 60;
      case 'sport':
        return day.sportRecords.toDouble();
      case 'sleep':
        return (day.sleepMinutes ?? 0) / 60;
      default:
        return day.tasksDone.toDouble();
    }
  }

  String get _metricUnit {
    switch (_metric) {
      case 'focus':
        return _t('Минуты фокусировки', 'Focus minutes');
      case 'sport':
        return _t('Спортивные записи', 'Workout records');
      case 'sleep':
        return _t('Часы сна', 'Hours of sleep');
      default:
        return _t('Количество выполненных задач за день', 'Number of completed tasks per day');
    }
  }

  Widget _graph() {
    final dates = _graphDates();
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
            _t('Динамика активности', 'Activity trend'),
            style: TextStyle(
              color: _text,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _metricUnit,
            style: TextStyle(color: _muted, fontSize: 12),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _metricChip('tasks', _t('Задачи', 'Tasks')),
              _metricChip('focus', _t('Фокус', 'Focus')),
              _metricChip('sport', _t('Спорт', 'Sport')),
              _metricChip('sleep', _t('Сон', 'Sleep')),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 205,
            child: Column(
              children: [
                SizedBox(
                  height: 19,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: List.generate(values.length, (index) {
                      final showLabel = _periodDays == 7 ||
                          index % (_periodDays == 30 ? 5 : 15) == 0 ||
                          index == values.length - 1;
                      return Expanded(
                        child: Center(
                          child: Text(
                            showLabel ? _metricValue(values[index]) : '',
                            style: TextStyle(
                              color: _muted,
                              fontSize: _periodDays == 7 ? 10 : 8,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                Expanded(
                  child: CustomPaint(
                    painter: _Activity3DChartPainter(
                      values: values,
                      maxValue: maxValue,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
                SizedBox(
                  height: 20,
                  child: Row(
                    children: List.generate(dates.length, (index) {
                      final showLabel = _periodDays == 7 ||
                          index % (_periodDays == 30 ? 5 : 15) == 0 ||
                          index == dates.length - 1;
                      return Expanded(
                        child: Center(
                          child: Text(
                            showLabel
                                ? _periodDays == 7
                                    ? _weekday(dates[index])
                                    : '${dates[index].day}'
                                : '',
                            style: TextStyle(
                              color: _muted,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
          if (values.every((value) => value == 0)) ...[
            const SizedBox(height: 8),
            Text(
              _t('Пока нет данных для этого графика.', 'No data for this chart yet.'),
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  String _metricValue(double value) {
    switch (_metric) {
      case 'focus':
        return '${value.round()}';
      case 'sport':
        return '${value.round()}';
      default:
        return '${value.round()}';
    }
  }

  Widget _metricChip(String value, String label) {
    final selected = _metric == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        setState(() => _metric = value);
      },
      labelStyle: TextStyle(
        color: selected ? _accent : _muted,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
      selectedColor: _accent.withOpacity(0.14),
      backgroundColor: _surface,
      side: BorderSide(
        color: selected
            ? _accent.withOpacity(0.5)
            : _border,
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  // =============================================================
  // CATEGORY ANALYTICS
  // =============================================================

  Widget _categoryAnalytics() {
    final categories = _categoryStats;
    final totalCompleted = _categoryCompletedTotal;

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
            _t('Активность по категориям', 'Activity by category'),
            style: TextStyle(
              color: _text,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _t('Результаты за последние $_periodDays дней', 'Results for the last $_periodDays days'),
            style: TextStyle(
              color: _muted,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 16),
          if (totalCompleted == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  _t('Пока нет выполненных задач за этот период.', 'No completed tasks in this period yet.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            ...categories.map(_categoryItem),
          if (totalCompleted > 0) ...[
            const SizedBox(height: 13),
            Divider(color: _border, height: 1),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _t('Всего выполнено', 'Total completed'),
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                  ),
                ),
                Text(
                  _t('$totalCompleted задач', '$totalCompleted tasks'),
                  style: TextStyle(
                    color: _accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _categoryItem(_CategoryStats stats) {
    final name = _categoryName(stats.category);

    final share = _categoryCompletedTotal == 0
        ? 0.0
        : stats.completed / _categoryCompletedTotal;

    final completion = stats.total == 0
        ? 0.0
        : stats.completed / stats.total;

    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    color: _text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${stats.completed}/${stats.total}',
                style: TextStyle(
                  color: _text,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: share.clamp(0.0, 1.0).toDouble(),
              minHeight: 7,
              backgroundColor: _surface,
              color: _accent,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  _t('${(completion * 100).round()}% выполнено', '${(completion * 100).round()}% completed'),
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10,
                  ),
                ),
              ),
              Text(
                _t('${stats.completedMinutes} мин запланировано', '${stats.completedMinutes} min planned'),
                style: TextStyle(
                  color: _muted,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =============================================================
  // CALENDAR
  // =============================================================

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

    final now = _today();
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
                  '${_monthName(_visibleMonth.month)} '
                  '${_visibleMonth.year}',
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
            children: [_t('Пн', 'Mon'), _t('Вт', 'Tue'), _t('Ср', 'Wed'), _t('Чт', 'Thu'), _t('Пт', 'Fri'), _t('Сб', 'Sat'), _t('Вс', 'Sun')]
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
                  : stats.tasksDone +
                              stats.habitsDone +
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
                _t('Есть активность', 'Activity recorded'),
                style: TextStyle(
                  color: _muted,
                  fontSize: 10,
                ),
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
                _t('Сегодня', 'Today'),
                style: TextStyle(
                  color: _muted,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =============================================================
  // SPORT ACTIVITY CALENDAR
  // =============================================================

  Widget _sportCalendar() {
    final firstDay = DateTime(
      _sportVisibleMonth.year,
      _sportVisibleMonth.month,
      1,
    );
    final daysInMonth = DateTime(
      _sportVisibleMonth.year,
      _sportVisibleMonth.month + 1,
      0,
    ).day;
    final leading = firstDay.weekday - 1;
    final totalCells = ((leading + daysInMonth + 6) ~/ 7) * 7;
    final today = _today();
    final currentMonth = DateTime(today.year, today.month);
    final canGoForward = _sportVisibleMonth.isBefore(currentMonth);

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
                onPressed: () => setState(() {
                  _sportVisibleMonth = DateTime(
                    _sportVisibleMonth.year,
                    _sportVisibleMonth.month - 1,
                  );
                }),
                icon: const Icon(Icons.chevron_left_rounded),
                color: _text,
              ),
              Expanded(
                child: Text(
                  '${_monthName(_sportVisibleMonth.month)} ${_sportVisibleMonth.year}',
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
                    ? () => setState(() {
                          _sportVisibleMonth = DateTime(
                            _sportVisibleMonth.year,
                            _sportVisibleMonth.month + 1,
                          );
                        })
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
                color: _text,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              _t('Пн', 'Mon'), _t('Вт', 'Tue'), _t('Ср', 'Wed'),
              _t('Чт', 'Thu'), _t('Пт', 'Fri'), _t('Сб', 'Sat'), _t('Вс', 'Sun'),
            ].map((name) => Expanded(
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
            )).toList(),
          ),
          const SizedBox(height: 9),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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
                _sportVisibleMonth.year,
                _sportVisibleMonth.month,
                dayNumber,
              );
              final key = _dateKey(date);
              final entries = _sportEntriesByDate[key] ?? const [];
              final hasSport = entries.isNotEmpty;
              final selected = _dateKey(_selectedSportDate) == key;
              final isToday = _dateKey(today) == key;

              return InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () => setState(() => _selectedSportDate = date),
                child: Container(
                  decoration: BoxDecoration(
                    color: selected
                        ? _accent.withOpacity(0.24)
                        : _accent.withOpacity(hasSport ? 0.28 : 0.045),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected || isToday
                          ? _accent
                          : Colors.transparent,
                      width: selected ? 1.6 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNumber',
                        style: TextStyle(
                          color: selected ? _accent : _text,
                          fontSize: 12,
                          fontWeight: selected || isToday || hasSport
                              ? FontWeight.w800
                              : FontWeight.w500,
                        ),
                      ),
                      if (hasSport) ...[
                        const SizedBox(height: 3),
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: _accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                _t('День с тренировкой', 'Workout day'),
                style: TextStyle(color: _muted, fontSize: 10),
              ),
              const SizedBox(width: 16),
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
                _t('Сегодня', 'Today'),
                style: TextStyle(color: _muted, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _selectedSportDay() {
    final key = _dateKey(_selectedSportDate);
    final entries = _sportEntriesByDate[key] ?? const <_SportCalendarEntry>[];
    final totalReps = entries
        .where((entry) => entry.unit == 'reps')
        .fold<double>(0, (sum, entry) => sum + entry.amount);
    final totalMinutes = entries
        .where((entry) => entry.unit == 'min')
        .fold<double>(0, (sum, entry) => sum + entry.amount);

    String amountLabel(_SportCalendarEntry entry) {
      final amount = entry.amount == entry.amount.roundToDouble()
          ? entry.amount.toInt().toString()
          : entry.amount.toStringAsFixed(1);
      if (entry.isTimedTest && entry.durationSeconds != null) {
        final seconds = entry.durationSeconds!;
        final duration = seconds < 60
            ? '${seconds} ${_t('сек', 'sec')}'
            : '${seconds ~/ 60} ${_t('мин', 'min')}';
        return '$duration · $amount ${_t('повт.', 'reps')}';
      }
      return entry.unit == 'min'
          ? '$amount ${_t('мин', 'min')}'
          : '$amount ${_t('повторений', 'reps')}';
    }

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
            _dateLabelForSport(_selectedSportDate),
            style: TextStyle(
              color: _text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _t(
              '${entries.length} записей · ${totalReps.toStringAsFixed(0)} повторений · ${totalMinutes.toStringAsFixed(0)} мин',
              '${entries.length} records · ${totalReps.toStringAsFixed(0)} reps · ${totalMinutes.toStringAsFixed(0)} min',
            ),
            style: TextStyle(color: _muted, fontSize: 11),
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            Text(
              _t('В этот день спортивных записей нет.', 'No workout records on this day.'),
              style: TextStyle(color: _muted, fontSize: 12),
            )
          else
            for (final entry in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        entry.unit == 'min'
                            ? Icons.timer_outlined
                            : Icons.fitness_center_rounded,
                        color: _accent,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        entry.exerciseName,
                        style: TextStyle(
                          color: _text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      amountLabel(entry),
                      style: TextStyle(
                        color: _accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  String _dateLabelForSport(DateTime date) => _fullDate(date);

  // =============================================================
  // SELECTED DAY
  // =============================================================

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
            _t('Задачи', 'Tasks'),
            _t('${day.tasksDone} из ${day.tasksTotal}', '${day.tasksDone} of ${day.tasksTotal}'),
          ),
          _detailRow(
            Icons.repeat_rounded,
            _t('Привычки', 'Habits'),
            _t('${day.habitsDone} выполнено', '${day.habitsDone} completed'),
          ),
          _detailRow(
            Icons.fitness_center_rounded,
            _t('Спортивные записи', 'Workout records'),
            '${day.sportRecords}',
          ),
          _detailRow(
            Icons.timer_outlined,
            _t('Фокусировка', 'Focus'),
            _t('${day.focusSeconds ~/ 60} мин', '${day.focusSeconds ~/ 60} min'),
          ),
          if (day.skipped)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _t('Этот день был отмечен как день отдыха.', 'This day was marked as a rest day.'),
                style: TextStyle(
                  color: _muted,
                  fontSize: 11,
                ),
              ),
            ),
          if (!day.hasActivity && !day.skipped)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _t('За этот день пока нет сохранённой активности.', 'No activity has been recorded for this day yet.'),
                style: TextStyle(
                  color: _muted,
                  fontSize: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _detailRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: _accent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: _muted,
                fontSize: 12,
              ),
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

  // =============================================================
  // MAIN BUILD
  // =============================================================

  Widget _featureLaunchers(BuildContext context) {
    final items = [
      (Icons.insights_rounded, _t('Умная аналитика', 'Smart Analytics'), const SmartAnalyticsScreen()),
      (Icons.workspace_premium_rounded, _t('Система достижений', 'Achievement System'), const AchievementSystemScreen()),
    ];
    return Column(children: items.map((item) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: Icon(item.$1, color: _accent),
          title: Text(item.$2, style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => item.$3)),
        ),
      ),
    )).toList());
  }

  @override
  Widget build(BuildContext context) {
    _english = !ref.watch(stringsProvider).ru;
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
          const SizedBox(height: 14),
          _featureLaunchers(context),
          const SizedBox(height: 18),

          _periodSelector(),
          const SizedBox(height: 14),

          _dualProgress(),
          const SizedBox(height: 14),

          _summary(),
          const SizedBox(height: 14),

          _comparison(),
          const SizedBox(height: 14),

          _bestWorstDays(),
          const SizedBox(height: 22),

          _graph(),
          const SizedBox(height: 22),

          _categoryAnalytics(),
          const SizedBox(height: 22),
          GrowthExtraSections(
            selectedDate: _selectedDate,
          ),
          const SizedBox(height: 24),

          Text(
            _t('Календарь активности', 'Activity calendar'),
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
          const SizedBox(height: 24),

          Text(
            _t('Календарь спортивной активности', 'Sport activity calendar'),
            style: TextStyle(
              color: _text,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          _sportCalendar(),
          const SizedBox(height: 14),
          _selectedSportDay(),
        ],
      ),
    );
  }
}


class _Activity3DChartPainter extends CustomPainter {
  const _Activity3DChartPainter({
    required this.values,
    required this.maxValue,
  });

  final List<double> values;
  final double maxValue;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;

    const baselineGap = 7.0;
    final baseline = size.height - baselineGap;
    final topPadding = 13.0;
    final chartHeight = baseline - topPadding;
    final slot = size.width / values.length;
    final barWidth = (slot * (values.length <= 7 ? 0.58 : 0.62))
        .clamp(3.0, 22.0)
        .toDouble();
    final depth = (barWidth * 0.24).clamp(2.0, 6.0).toDouble();

    final baselinePaint = Paint()
      ..color = const Color(0xFF78909C).withOpacity(0.24)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, baseline),
      Offset(size.width, baseline),
      baselinePaint,
    );

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      final normalized = (maxValue <= 0 ? 0.025 : (value / maxValue).clamp(0.025, 1.0)).toDouble();
      final barHeight = chartHeight * normalized;
      final centerX = slot * (i + 0.5);
      final left = centerX - barWidth / 2;
      final top = baseline - barHeight;

      final front = Rect.fromLTWH(left, top, barWidth, barHeight);
      final frontPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF56D8F2),
            Color(0xFF168FD0),
            Color(0xFF07539B),
          ],
          stops: [0, 0.52, 1],
        ).createShader(front);
      final side = Path()
        ..moveTo(front.right, top)
        ..lineTo(front.right + depth, top - depth * 0.72)
        ..lineTo(front.right + depth, baseline - depth * 0.72)
        ..lineTo(front.right, baseline)
        ..close();
      final sidePaint = Paint()..color = const Color(0xFF063D78);
      final topFace = Path()
        ..moveTo(left, top)
        ..lineTo(left + depth, top - depth * 0.72)
        ..lineTo(front.right + depth, top - depth * 0.72)
        ..lineTo(front.right, top)
        ..close();
      final topPaint = Paint()..color = const Color(0xFF8CEBFA);

      canvas.drawRRect(
        RRect.fromRectAndRadius(front, const Radius.circular(2.5)),
        frontPaint,
      );
      canvas.drawPath(side, sidePaint);
      canvas.drawPath(topFace, topPaint);

      final highlight = Paint()
        ..color = Colors.white.withOpacity(value <= 0 ? 0.04 : 0.22)
        ..strokeWidth = 1.2;
      canvas.drawLine(
        Offset(left + 2, top + 3),
        Offset(left + 2, baseline - 2),
        highlight,
      );

      points.add(Offset(centerX, top - depth * 0.72 - 5));
    }

    if (points.length >= 2) {
      // A gently smoothed trend line follows the tops of the 3D columns.
      final trendPath = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        final previous = points[i - 1];
        final current = points[i];
        final mid = Offset(
          (previous.dx + current.dx) / 2,
          (previous.dy + current.dy) / 2,
        );
        trendPath.quadraticBezierTo(
          previous.dx,
          previous.dy,
          mid.dx,
          mid.dy,
        );
        if (i == points.length - 1) {
          trendPath.quadraticBezierTo(
            current.dx,
            current.dy,
            current.dx,
            current.dy,
          );
        }
      }

      // Soft halo keeps the white line readable over the blue bars.
      final glowPaint = Paint()
        ..color = Colors.white.withOpacity(0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      canvas.drawPath(trendPath, glowPaint);

      final linePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(trendPath, linePaint);

      final last = points.last;
      final before = points[points.length - 2];
      final direction = last - before;
      final angle = direction.direction;
      const arrowLength = 12.0;
      const arrowWidth = 6.5;
      final tip = last + Offset(math.cos(angle), math.sin(angle)) * 7;
      final base = tip - Offset(math.cos(angle), math.sin(angle)) * arrowLength;
      final normal = Offset(-math.sin(angle), math.cos(angle)) * arrowWidth;
      final arrow = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(base.dx + normal.dx, base.dy + normal.dy)
        ..lineTo(base.dx - normal.dx, base.dy - normal.dy)
        ..close();
      canvas.drawPath(
        arrow,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Activity3DChartPainter oldDelegate) {
    if (oldDelegate.maxValue != maxValue ||
        oldDelegate.values.length != values.length) {
      return true;
    }
    for (var i = 0; i < values.length; i++) {
      if (oldDelegate.values[i] != values[i]) return true;
    }
    return false;
  }
}

// ===============================================================
// DATA MODELS
// ===============================================================

class _SportCalendarEntry {
  const _SportCalendarEntry({
    required this.exerciseName,
    required this.unit,
    required this.amount,
    required this.durationSeconds,
    required this.isTimedTest,
  });

  final String exerciseName;
  final String unit;
  final double amount;
  final int? durationSeconds;
  final bool isTimedTest;
}

class _GrowthDay {
  int tasksTotal = 0;
  int tasksDone = 0;
  int focusSeconds = 0;

  int habitsDone = 0;
  int sportRecords = 0;

  double repetitions = 0;
  double sportMinutes = 0;

  int? sleepMinutes;
  bool skipped = false;

  bool get hasActivity =>
      tasksTotal > 0 ||
      habitsDone > 0 ||
      sportRecords > 0 ||
      focusSeconds > 0;
}

class _PeriodStats {
  const _PeriodStats({
    required this.totalTasks,
    required this.completedTasks,
    required this.activeDays,
    required this.sleepTotal,
    required this.sleepCount,
    required this.bestDate,
    required this.bestPercent,
    required this.worstDate,
    required this.worstPercent,
  });

  final int totalTasks;
  final int completedTasks;
  final int activeDays;

  final int sleepTotal;
  final int sleepCount;

  final DateTime? bestDate;
  final double bestPercent;

  final DateTime? worstDate;
  final double worstPercent;
}

class _CategoryDay {
  const _CategoryDay({
    required this.date,
    required this.category,
    required this.total,
    required this.completed,
    required this.completedMinutes,
  });

  final String date;
  final int category;
  final int total;
  final int completed;
  final int completedMinutes;
}

class _CategoryStats {
  _CategoryStats({
    required this.category,
  });

  final int category;

  int total = 0;
  int completed = 0;
  int completedMinutes = 0;
}
