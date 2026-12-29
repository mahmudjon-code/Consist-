import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../../core/data_refresh.dart';
import '../../data/app_database.dart';
import 'sport_provider.dart';
import 'sport_repository.dart';

const _weekdaysRu = ['Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'];
const _weekdaysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class WeeklyWorkoutItem {
  const WeeklyWorkoutItem({required this.id, required this.weekday, required this.exerciseId, required this.sets, required this.reps, required this.position, this.durationSeconds});
  final String id;
  final int weekday;
  final String exerciseId;
  final int sets;
  final int reps;
  final int? durationSeconds;
  final int position;

  factory WeeklyWorkoutItem.fromMap(Map<String, Object?> row) => WeeklyWorkoutItem(
    id: row['id'] as String,
    weekday: row['weekday'] as int,
    exerciseId: row['exercise_id'] as String,
    sets: row['sets_count'] as int,
    reps: row['reps_count'] as int,
    durationSeconds: row['duration_seconds'] as int?,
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

  Future<void> saveDay(int weekday, List<({String exerciseId, int sets, int reps, int? durationSeconds})> items) async {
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
          'duration_seconds': item.durationSeconds,
          'position': i,
        });
      }
    });
  }

  Future<void> setCheck({required String date, required String itemId, required int setNumber, required bool completed}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      if (completed) {
        final links = await txn.query(
          'sport_weekly_plan_check_entries',
          columns: ['entry_id'],
          where: 'date = ? AND item_id = ? AND set_number = ?',
          whereArgs: [date, itemId, setNumber],
          limit: 1,
        );

        // Idempotency: a repeated tap or retry must never double-count a set.
        if (links.isEmpty) {
          final planRows = await txn.query(
            'sport_weekly_plan_items',
            where: 'id = ?',
            whereArgs: [itemId],
            limit: 1,
          );
          if (planRows.isEmpty) {
            throw StateError('sport_weekly_plan_item_not_found');
          }

          final plan = planRows.first;
          final exerciseRows = await txn.query(
            'sport_exercises',
            columns: ['unit'],
            where: 'id = ?',
            whereArgs: [plan['exercise_id']],
            limit: 1,
          );
          if (exerciseRows.isEmpty) {
            throw StateError('sport_exercise_not_found');
          }

          final unit = exerciseRows.first['unit'] as String;
          final amount = unit == 'min'
              ? ((plan['duration_seconds'] as num?)?.toDouble() ??
                  ((plan['reps_count'] as num).toDouble() * 60)) / 60
              : (plan['reps_count'] as num).toDouble();

          final entryId = await txn.insert('sport_entries', {
            'date': date,
            'exercise_id': plan['exercise_id'],
            'amount': amount,
            'created_at': DateTime.now().toIso8601String(),
          });

          await txn.insert('sport_weekly_plan_check_entries', {
            'date': date,
            'item_id': itemId,
            'set_number': setNumber,
            'entry_id': entryId,
          });
        }
      } else {
        final links = await txn.query(
          'sport_weekly_plan_check_entries',
          columns: ['entry_id'],
          where: 'date = ? AND item_id = ? AND set_number = ?',
          whereArgs: [date, itemId, setNumber],
          limit: 1,
        );
        if (links.isNotEmpty) {
          final entryId = links.first['entry_id'] as int;
          await txn.delete(
            'sport_entries',
            where: 'id = ?',
            whereArgs: [entryId],
          );
          await txn.delete(
            'sport_weekly_plan_check_entries',
            where: 'date = ? AND item_id = ? AND set_number = ?',
            whereArgs: [date, itemId, setNumber],
          );
        }
      }

      await txn.insert('sport_weekly_plan_checks', {
        'date': date,
        'item_id': itemId,
        'set_number': setNumber,
        'completed': completed ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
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
  final List<SportExercise> _availableExercises = [];
  late DateTime _today;
  late Future<List<WeeklyWorkoutItem>> _itemsFuture;
  late Future<List<String>> _weekSummaryFuture;
  Map<String, bool> _checks = {};
  bool _loadingChecks = true;
  bool _dayConfigured = false;
  bool _isRestDay = false;
  Timer? _planTimer;
  String? _activeTimerItemId;
  int? _activeTimerSet;
  int _remainingSeconds = 0;
  bool _timerRunning = false;

  String get _dateKey => '${_today.year.toString().padLeft(4, '0')}-${_today.month.toString().padLeft(2, '0')}-${_today.day.toString().padLeft(2, '0')}';
  String _dayName(int day) => (widget.isRussian ? _weekdaysRu : _weekdaysEn)[day - 1];
  // Stable IDs let built-in and bundled plan exercises follow the app language
  // without changing the names stored in the user's database or backup.
  static const Map<String, (String ru, String en)> _exerciseTranslations = {
    'pushups': ('Отжимания', 'Push-ups'),
    'squats': ('Приседания', 'Squats'),
    'halfpush': ('Неполные отжимания', 'Half push-ups'),
    'dumbbell': ('Подъёмы гантелей', 'Dumbbell lifts'),
    'handstand': ('Стойка на руках', 'Handstand'),
    'plank': ('Планка', 'Plank'),
    'custom_1797165227668425': ('Отжимания с опорой на возвышенность', 'Incline push-ups'),
    'custom_1797272584632288': ('Подготовка к планшу', 'Planche preparation'),
    'custom_1797786307180416': ('Скручивания', 'Crunches'),
    'custom_1797786778999149': ('Удержание положения «лодочка»', 'Superman hold'),
    'custom_1797787163479683': ('Растяжка задней поверхности ног', 'Hamstring stretch'),
    'custom_1797787182982147': ('Растяжка рук', 'Arm stretch'),
    'custom_1797787824945747': ('Отжимания с акцентом на плечи', 'Shoulder-focused push-ups'),
    'custom_1797855358044634': ('Удержание положения «лягушка»', 'Frog stand'),
    'custom_1798045714703312': ('Подъём гантели одной рукой', 'Single-arm dumbbell raise'),
    'custom_1798046326666960': ('V-образные отжимания', 'Pike push-ups'),
    'custom_1798302989264743': ('Отжимания — уровень 2', 'Push-ups — Level 2'),
    'custom_1798303584481511': ('Отжимания с разведёнными локтями — уровень 3', 'Wide-elbow push-ups — Level 3'),
    'custom_1798303740188982': ('Отжимания лучника', 'Archer push-ups'),
    'custom_1798307651228971': ('Широкие отжимания с опорой на возвышенность', 'Wide-grip incline push-ups'),
    'plan_band_rows': ('Тяга эспандера к корпусу', 'Resistance-band rows'),
    'plan_one_arm_raise': ('Подъём гантели одной рукой', 'One-arm dumbbell raise'),
    'plan_glute_bridge': ('Ягодичный мостик', 'Glute bridge'),
    'plan_calf_raises': ('Подъёмы на носки', 'Calf raises'),
    'plan_dumbbell_curls': ('Сгибания рук с гантелями', 'Dumbbell curls'),
    'plan_dead_bug': ('Упражнение «мёртвый жук» (на каждую сторону)', 'Dead bug (per side)'),
    'plan_plank_seconds': ('Планка (секунды)', 'Plank hold (seconds)'),
    'fb_wall_handstand': ('Стойка на руках у стены (секунды)', 'Wall handstand hold (seconds)'),
    'fb_body_line': ('Удержание прямой линии тела (секунды)', 'Body-line hold (seconds)'),
    'fb_pike_hold': ('Удержание положения «уголок» (секунды)', 'Pike hold (seconds)'),
    'fb_pike_pushups': ('Отжимания «уголком»', 'Pike push-ups'),
    'fb_wrist_warmup': ('Разминка запястий (минуты)', 'Wrist warm-up (minutes)'),
    'fb_planche_lean': ('Наклон в положении планша (секунды)', 'Planche lean (seconds)'),
    'fb_straight_arm_support': ('Упор на прямых руках (секунды)', 'Straight-arm support (seconds)'),
    'fb_backpack_squats': ('Приседания с лёгким рюкзаком', 'Light-backpack squats'),
    'fb_band_flyes': ('Разведение рук с эспандером', 'Resistance-band flyes'),
    'fb_bird_dog': ('Упражнение «птица-собака» (на каждую сторону)', 'Bird dog (per side)'),
    'fb_weight_shift_pushups': ('Перенос веса в упоре с высокой опорой (на каждую сторону)', 'High-support weight-shift push-ups (per side)'),
    'fb_incline_pushups': ('Отжимания с высокой опорой', 'Incline push-ups'),
    'fb_high_support_pushups': ('Отжимания от стены или высокой опоры', 'Wall/high-support push-ups'),
    'fb_plank_seconds': ('Планка (секунды)', 'Plank hold (seconds)'),
    'plan_reverse_lunges': ('Обратные выпады', 'Reverse lunges'),
    'fb_low_impact_cardio_min': ('Кардио с низкой ударной нагрузкой (минуты)', 'Low-impact cardio (minutes)'),
    'fb_full_body_mobility_min': ('Мобильность всего тела и лёгкая растяжка (минуты)', 'Full-body mobility and gentle stretching (minutes)'),
    'fb_hip_hinge_reps': ('Наклон с лёгким рюкзаком (повторения)', 'Hip hinge with light backpack (reps)'),
  };

  String _localizedExerciseName(SportExercise exercise) {
    final translation = _exerciseTranslations[exercise.id];
    if (translation != null) {
      return widget.isRussian ? translation.$1 : translation.$2;
    }
    // Custom exercises created by the user keep their original name.
    return exercise.name;
  }

  String _exerciseName(String id) {
    for (final exercise in _availableExercises) {
      if (exercise.id == id) return _localizedExerciseName(exercise);
    }
    return id;
  }
  String _tr(String ru, String en) => widget.isRussian ? ru : en;

  bool _isTimedExercise(String exerciseId) {
    for (final exercise in _availableExercises) {
      if (exercise.id == exerciseId) return exercise.usesMinutes;
    }
    return false;
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    if (minutes == 0) return '${seconds} ${_tr('сек', 'sec')}';
    if (remainder == 0) return '${minutes} ${_tr('мин', 'min')}';
    return '${minutes} ${_tr('мин', 'min')} ${remainder} ${_tr('сек', 'sec')}';
  }

  String _formatCountdown(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  void _startPlanTimer(WeeklyWorkoutItem item, int setNumber) {
    if (_activeTimerItemId != item.id || _activeTimerSet != setNumber) {
      _planTimer?.cancel();
      _activeTimerItemId = item.id;
      _activeTimerSet = setNumber;
      _remainingSeconds = item.durationSeconds ?? (item.reps * 60);
    }
    if (_remainingSeconds <= 0) {
      _remainingSeconds = item.durationSeconds ?? (item.reps * 60);
    }
    _planTimer?.cancel();
    setState(() => _timerRunning = true);
    _planTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _activeTimerItemId = null;
          _activeTimerSet = null;
          _timerRunning = false;
          _planTimer = null;
        });
        _toggle(item, setNumber, true);
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _pausePlanTimer() {
    _planTimer?.cancel();
    _planTimer = null;
    if (mounted) setState(() => _timerRunning = false);
  }

  @override
  void dispose() {
    appDataRevision.removeListener(_onAppDataChanged);
    _planTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    appDataRevision.addListener(_onAppDataChanged);
    _availableExercises.addAll(widget.exercises);
    _today = DateTime.now();
    _reload();
  }

  void _onAppDataChanged() {
    final date = _dateKey;
    _repository.loadChecks(date).then((value) {
      if (!mounted || date != _dateKey) return;
      setState(() {
        _checks = value;
        _weekSummaryFuture = _repository.loadWeekSummary(_today);
      });
    });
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
      // Refresh the canonical sport totals and notify Growth/analytics screens.
      await ref.read(sportProvider.notifier).refresh();
      if (mounted) {
        setState(() {
          _weekSummaryFuture = _repository.loadWeekSummary(_today);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _checks[key] = !value);
    }
  }

  Future<SportExercise?> _createExerciseFromPlan() async {
    final nameController = TextEditingController();
    var unit = 'reps';
    var showNameError = false;

    final result = await showDialog<({String name, String unit})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(_tr('Новое упражнение', 'New exercise')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                maxLength: 40,
                decoration: InputDecoration(
                  labelText: _tr('Название упражнения', 'Exercise name'),
                  errorText: showNameError
                      ? _tr('Введи название.', 'Enter a name.')
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: unit,
                decoration: InputDecoration(labelText: _tr('Тип измерения', 'Measurement')),
                items: [
                  DropdownMenuItem(value: 'reps', child: Text(_tr('Повторения', 'Repetitions'))),
                  DropdownMenuItem(value: 'min', child: Text(_tr('Время', 'Time'))),
                ],
                onChanged: (value) {
                  if (value != null) setDialogState(() => unit = value);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_tr('Отмена', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty) {
                  setDialogState(() => showNameError = true);
                  return;
                }
                Navigator.pop(dialogContext, (
                  name: nameController.text.trim(),
                  unit: unit,
                ));
              },
              child: Text(_tr('Создать', 'Create')),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    if (result == null) return null;

    try {
      final sportRepository = SportRepository();
      await sportRepository.addExercise(name: result.name, unit: result.unit);
      final refreshed = await sportRepository.loadSport();
      if (!mounted) return null;
      setState(() {
        _availableExercises
          ..clear()
          ..addAll(refreshed.exercises);
      });
      return refreshed.exercises.firstWhere(
        (exercise) => exercise.isCustom && exercise.name == result.name,
      );
    } catch (error) {
      if (mounted) {
        final duplicate = error.toString().contains('sport_exercise_already_exists');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(duplicate
                ? _tr('Такое упражнение уже существует.', 'This exercise already exists.')
                : _tr('Не удалось создать упражнение.', 'Could not create the exercise.')),
          ),
        );
      }
      return null;
    }
  }

  Future<void> _editDay(int weekday) async {
    final existing = await _repository.loadDay(weekday);
    if (!mounted) return;
    final draft = existing.map((e) => (exerciseId: e.exerciseId, sets: e.sets, reps: e.reps, durationSeconds: e.durationSeconds)).toList();
    String? selectedId = _availableExercises.isEmpty ? null : _availableExercises.first.id;
    String? editorError;
    final setsController = TextEditingController(text: '3');
    final repsController = TextEditingController(text: '10');
    final durationController = TextEditingController(text: '60');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final available = _availableExercises;
          final selectedExercise = available.isEmpty
              ? null
              : available.firstWhere((e) => e.id == selectedId, orElse: () => available.first);
          return Padding(
            padding: EdgeInsets.fromLTRB(18, 8, 18, MediaQuery.of(context).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${_tr('План на', 'Plan for')} ${_dayName(weekday)}', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      final created = await _createExerciseFromPlan();
                      if (created != null) {
                        setSheetState(() {
                          selectedId = created.id;
                          editorError = null;
                        });
                      }
                    },
                    icon: const Icon(Icons.add_rounded),
                    label: Text(_tr('Создать упражнение', 'Create exercise')),
                  ),
                ),
                if (available.isEmpty)
                  Text(_tr('Сначала добавь упражнение в раздел «Спорт».', 'Add an exercise in the Sport section first.'))
                else ...[
                  DropdownButtonFormField<String>(
                    value: selectedExercise?.id,
                    decoration: InputDecoration(labelText: _tr('Упражнение', 'Exercise')),
                    items: available.map((e) => DropdownMenuItem(value: e.id, child: Text(_localizedExerciseName(e)))).toList(),
                    onChanged: (value) => setSheetState(() => selectedId = value),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: TextField(controller: setsController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: _tr('Подходы', 'Sets')))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: selectedExercise?.usesMinutes == true ? durationController : repsController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: selectedExercise?.usesMinutes == true
                              ? _tr('Длительность (сек)', 'Duration (sec)')
                              : _tr('Повторы', 'Reps'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(onPressed: () {
                      final sets = int.tryParse(setsController.text) ?? 0;
                      final timed = selectedExercise?.usesMinutes == true;
                      final reps = int.tryParse(repsController.text) ?? 0;
                      final duration = int.tryParse(durationController.text) ?? 0;
                      if (selectedId == null || sets < 1 || sets > 10) {
                        setSheetState(() => editorError = _tr('Укажи от 1 до 10 подходов.', 'Enter 1 to 10 sets.'));
                        return;
                      }
                      if (timed ? (duration < 5 || duration > 3600) : (reps < 1 || reps > 100)) {
                        setSheetState(() => editorError = timed
                            ? _tr('Длительность должна быть от 5 до 3600 секунд.', 'Duration must be between 5 and 3,600 seconds.')
                            : _tr('Количество повторений должно быть от 1 до 100.', 'Repetitions must be between 1 and 100.'));
                        return;
                      }
                      setSheetState(() {
                        editorError = null;
                        draft.add((
                        exerciseId: selectedId!,
                        sets: sets,
                        reps: timed ? 1 : reps,
                        durationSeconds: timed ? duration : null,
                      ));
                      });
                    }, icon: const Icon(Icons.add)),
                  ]),
                  if (selectedExercise?.usesMinutes == true) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _tr('Быстрый выбор длительности', 'Quick duration'),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [30, 45, 60, 90, 120, 180].map((seconds) {
                        return ChoiceChip(
                          label: Text('${seconds} ${_tr('сек', 'sec')}'),
                          selected: durationController.text == seconds.toString(),
                          onSelected: (_) => setSheetState(
                            () => durationController.text = seconds.toString(),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
                if (editorError != null) ...[
                  const SizedBox(height: 8),
                  Text(editorError!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
                ],
                const SizedBox(height: 10),
                if (draft.isEmpty)
                  Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_tr('Нет упражнений — это день отдыха.', 'No exercises — this is a rest day.')))
                else
                  Flexible(child: ListView.builder(shrinkWrap: true, itemCount: draft.length, itemBuilder: (_, index) {
                    final item = draft[index];
                    final name = _exerciseName(item.exerciseId);
                    final timed = _isTimedExercise(item.exerciseId);
                    final target = timed
                        ? _formatDuration(item.durationSeconds ?? (item.reps * 60))
                        : '${item.reps} ${_tr('повт.', 'reps')}';
                    return ListTile(
                      dense: true,
                      title: Text(name),
                      subtitle: Text('${item.sets} × $target'),
                      trailing: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setSheetState(() => draft.removeAt(index)),
                      ),
                    );
                  })),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () async {
                    try {
                      await _repository.saveDay(weekday, draft);
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                      if (mounted) setState(_reload);
                    } catch (_) {
                      setSheetState(() => editorError = _tr('Не удалось сохранить план. Проверь данные и попробуй ещё раз.', 'Could not save the plan. Check the entries and try again.'));
                    }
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
    durationController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = colors.primary;

    return FutureBuilder<List<WeeklyWorkoutItem>>(
      future: _itemsFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <WeeklyWorkoutItem>[];
        final totalSets = items.fold<int>(0, (sum, item) => sum + item.sets);
        final doneSets = items.fold<int>(
          0,
          (sum, item) => sum +
              List.generate(
                item.sets,
                (i) => _checks['${item.id}:${i + 1}'] == true ? 1 : 0,
              ).fold<int>(0, (a, b) => a + b),
        );
        final progress = totalSets == 0 ? 0.0 : doneSets / totalSets;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Weekly overview
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.65)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.calendar_month_rounded, color: accent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _tr('План тренировок', 'Workout plan'),
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _tr('Твоя неделя в одном месте', 'Your week at a glance'),
                              style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _tr('Настроить неделю', 'Edit week'),
                        onPressed: _showWeekEditor,
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FutureBuilder<List<String>>(
                    future: _weekSummaryFuture,
                    builder: (context, weekSnapshot) {
                      final states = weekSnapshot.data ?? List<String>.filled(7, 'empty');
                      final completedDays = states.where((state) => state == 'done').length;
                      final plannedDays = states.where((state) => state != 'empty' && state != 'rest').length;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _tr('НЕДЕЛЯ', 'THIS WEEK'),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ),
                              Text(
                                '$completedDays/$plannedDays',
                                style: theme.textTheme.labelMedium?.copyWith(color: accent, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _tr('завершено', 'completed'),
                                style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              for (var i = 0; i < 7; i++) ...[
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => _editDay(i + 1),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      child: Column(
                                        children: [
                                          Container(
                                            width: 34,
                                            height: 34,
                                            decoration: BoxDecoration(
                                              color: i + 1 == _today.weekday
                                                  ? accent
                                                  : states[i] == 'done'
                                                      ? accent.withValues(alpha: 0.18)
                                                      : colors.surface,
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(
                                                color: i + 1 == _today.weekday ? accent : colors.outlineVariant,
                                              ),
                                            ),
                                            child: Icon(
                                              states[i] == 'done'
                                                  ? Icons.check_rounded
                                                  : states[i] == 'rest'
                                                      ? Icons.self_improvement_rounded
                                                      : states[i] == 'progress'
                                                          ? Icons.more_horiz_rounded
                                                          : states[i] == 'planned'
                                                              ? Icons.circle_outlined
                                                              : Icons.add_rounded,
                                              size: 17,
                                              color: i + 1 == _today.weekday
                                                  ? colors.onPrimary
                                                  : states[i] == 'done'
                                                      ? accent
                                                      : colors.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            (widget.isRussian ? _weekdaysRu : _weekdaysEn)[i].substring(0, 2),
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: i + 1 == _today.weekday ? accent : colors.onSurfaceVariant,
                                              fontWeight: i + 1 == _today.weekday ? FontWeight.w800 : FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Today's session
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tr('СЕГОДНЯ', 'TODAY'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _dayName(_today.weekday),
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _editDay(_today.weekday),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: Text(_tr('Изменить', 'Edit')),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (snapshot.connectionState == ConnectionState.waiting || _loadingChecks)
              const Center(child: Padding(
                padding: EdgeInsets.all(28),
                child: CircularProgressIndicator(),
              ))
            else if (items.isEmpty && _dayConfigured && _isRestDay)
              _buildPlanNotice(
                context,
                icon: Icons.self_improvement_rounded,
                title: _tr('День восстановления', 'Recovery day'),
                message: _tr(
                  'Сегодня в расписании отдых. Восстановление — часть тренировочного плана.',
                  'Rest is scheduled for today. Recovery is part of the training plan.',
                ),
              )
            else if (items.isEmpty)
              _buildPlanNotice(
                context,
                icon: Icons.event_note_rounded,
                title: _tr('План ещё не настроен', 'No plan yet'),
                message: _tr(
                  'Добавь упражнения на сегодня или отметь этот день как день отдыха.',
                  'Add today’s exercises or mark this as a recovery day.',
                ),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.75)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _tr('Прогресс тренировки', 'Workout progress'),
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          '$doneSets/$totalSets',
                          style: theme.textTheme.titleSmall?.copyWith(color: accent, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: colors.surfaceContainerHighest,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _tr('подходов выполнено', 'sets completed'),
                      style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (var index = 0; index < items.length; index++) ...[
                _buildExerciseTile(context, items[index], index),
                if (index != items.length - 1) const SizedBox(height: 9),
              ],
              if (doneSets == totalSets)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_rounded, color: accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _tr('Тренировка выполнена. Отличная работа!', 'Workout completed. Well done!'),
                          style: TextStyle(color: accent, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildPlanNotice(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary, size: 25),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text(message, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseTile(BuildContext context, WeeklyWorkoutItem item, int index) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = colors.primary;
    final completed = List.generate(
      item.sets,
      (i) => _checks['${item.id}:${i + 1}'] == true ? 1 : 0,
    ).fold<int>(0, (a, b) => a + b);
    final isDone = completed == item.sets;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDone ? accent.withValues(alpha: 0.45) : colors.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDone ? accent.withValues(alpha: 0.14) : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: isDone
                    ? Icon(Icons.check_rounded, size: 17, color: accent)
                    : Text(
                        '${index + 1}',
                        style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    _exerciseName(item.exerciseId),
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _isTimedExercise(item.exerciseId)
                      ? '${item.sets} × ${_formatDuration(item.durationSeconds ?? (item.reps * 60))}'
                      : '${item.sets} × ${item.reps}',
                  style: theme.textTheme.labelMedium?.copyWith(color: accent, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                _tr('ПОДХОДЫ', 'SETS'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Text(
                '$completed/${item.sets}',
                style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var setNumber = 1; setNumber <= item.sets; setNumber++)
                if (_isTimedExercise(item.exerciseId))
                  _buildTimedSetControl(item, setNumber, accent)
                else
                  FilterChip(
                    label: Text('${_tr('Подход', 'Set')} $setNumber'),
                    selected: _checks['${item.id}:$setNumber'] == true,
                    showCheckmark: true,
                    onSelected: _loadingChecks
                        ? null
                        : (value) => _toggle(item, setNumber, value),
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTimedSetControl(WeeklyWorkoutItem item, int setNumber, Color accent) {
    final key = '${item.id}:$setNumber';
    final done = _checks[key] == true;
    final active = _activeTimerItemId == item.id && _activeTimerSet == setNumber;

    if (done) {
      return FilterChip(
        label: Text('${_tr('Подход', 'Set')} $setNumber · ✓'),
        selected: true,
        onSelected: _loadingChecks ? null : (value) => _toggle(item, setNumber, value),
      );
    }

    if (active && _timerRunning) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(
            _formatCountdown(_remainingSeconds),
            style: TextStyle(color: accent, fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            tooltip: _tr('Пауза', 'Pause'),
            onPressed: _pausePlanTimer,
            icon: const Icon(Icons.pause_rounded, size: 17),
          ),
        ]),
      );
    }

    final targetSeconds = item.durationSeconds ?? (item.reps * 60);
    final label = active
        ? _formatCountdown(_remainingSeconds)
        : _formatDuration(targetSeconds);
    return OutlinedButton.icon(
      onPressed: _loadingChecks ? null : () => _startPlanTimer(item, setNumber),
      icon: Icon(active ? Icons.play_arrow_rounded : Icons.timer_outlined, size: 17),
      label: Text('${_tr('Подход', 'Set')} $setNumber · $label'),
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
