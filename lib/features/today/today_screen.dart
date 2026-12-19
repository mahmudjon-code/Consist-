import 'package:flutter/material.dart';
import '../../core/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/quick_tasks_provider.dart';
import '../settings/settings_provider.dart';
import 'today_provider.dart';
import 'today_repository.dart';
import 'focus_timer_sheet.dart';
import 'tomorrow_plan_screen.dart';

const _green = Color(0xFF34D399);

Color _card(BuildContext context) =>
    Theme.of(context).colorScheme.surfaceContainerHighest;

Color _border(BuildContext context) =>
    Theme.of(context).colorScheme.outlineVariant;

Color _mainText(BuildContext context) =>
    Theme.of(context).colorScheme.onSurface;

Color _muted(BuildContext context) =>
    Theme.of(context).colorScheme.onSurfaceVariant;

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  static const _categories = [
    'Без категории',
    'Учёба',
    'Спорт',
    'Работа',
    'Здоровье',
    'Другое',
  ];

  static const _difficulties = [
    'Лёгкая',
    'Обычная',
    'Сложная',
    'Очень сложная',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(stringsProvider);
    final today = ref.watch(todayProvider);
    final accent = Theme.of(context).colorScheme.primary;

    return today.when(
      loading: () => Center(
        child: CircularProgressIndicator(color: accent),
      ),
      error: (error, stack) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr(context, 'Не удалось загрузить данные', 'Could not load data'),
              style: TextStyle(color: _mainText(context)),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () =>
                  ref.read(todayProvider.notifier).refresh(),
              child: Text(tr(context, 'Повторить', 'Retry')),
            ),
          ],
        ),
      ),
      data: (data) => _content(context, ref, data),
    );
  }

  Widget _todayHero(BuildContext context, TodayData data, DateTime now) {
    final accent = Theme.of(context).colorScheme.primary;
    final progress = (data.percent / 100).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withOpacity(0.24),
            _card(context),
            _card(context),
          ],
        ),
        border: Border.all(color: accent.withOpacity(0.28)),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.07),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(context, 'ТВОЙ ДЕНЬ', 'YOUR DAY'),
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _greeting(context, now),
                      style: TextStyle(
                        color: _mainText(context),
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _dateText(context, now),
                      style: TextStyle(color: _muted(context), fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.bolt_rounded, color: accent, size: 30),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${data.percent}%',
                style: TextStyle(
                  color: _mainText(context),
                  fontSize: 48,
                  height: 0.95,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -2,
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  tr(context, 'дня выполнено', 'of the day complete'),
                  style: TextStyle(color: _muted(context), fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: Theme.of(context).colorScheme.surface.withOpacity(0.75),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Icon(Icons.check_circle_outline_rounded, color: accent, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  tr(context, '${data.doneCount} выполнено · осталось ${data.remainingCount}', '${data.doneCount} completed · ${data.remainingCount} remaining'),
                  style: TextStyle(color: _muted(context), fontSize: 12),
                ),
              ),
              Icon(Icons.local_fire_department_rounded, color: accent, size: 16),
              const SizedBox(width: 4),
              Text(
                '${data.streak}',
                style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _greeting(BuildContext context, DateTime now) {
    if (now.hour < 12) return tr(context, 'Доброе утро', 'Good morning');
    if (now.hour < 18) return tr(context, 'Добрый день', 'Good afternoon');
    return tr(context, 'Добрый вечер', 'Good evening');
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    TodayData data,
  ) {
    final notifier = ref.read(todayProvider.notifier);
    final now = DateTime.now();
    final accent = Theme.of(context).colorScheme.primary;

    return Stack(
      children: [
        RefreshIndicator(
          color: accent,
          backgroundColor: _card(context),
          onRefresh: notifier.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            children: [
              _todayHero(context, data, now),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TomorrowPlanScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.event_available_outlined),
                  label: Text(tr(context, 'План на завтра', 'Plan for tomorrow')),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Календарь с реальными результатами дней.
              _weekStrip(context, now, data),

              const SizedBox(height: 36),
              Text(
                tr(context, 'Задачи', 'Tasks'),
                style: TextStyle(
                  color: _mainText(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr(context, 'Свайп влево удаляет, вправо переносит на завтра.', 'Swipe left to delete, right to move to tomorrow.'),
                style: TextStyle(
                  color: _muted(context),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 14),
              if (data.tasks.isEmpty)
                _emptyTasks(context)
              else
                _taskList(context, ref, notifier, data),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _manageDailyTasks(context, notifier),
                  icon: const Icon(Icons.repeat_rounded, size: 18),
                  label: Text(tr(context, 'Ежедневные задачи', 'Daily tasks')),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                tr(context, 'Сон', 'Sleep'),
                style: TextStyle(
                  color: _mainText(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              _sleepCard(context, notifier, data),
              const SizedBox(height: 28),
              Text(
                tr(context, 'Итоги дня', 'Day summary'),
                style: TextStyle(
                  color: _mainText(context),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              _wrapUpCard(context, notifier, data),
              const SizedBox(height: 16),
              _skipButton(context, notifier, data),
            ],
          ),
        ),
        Positioned(
          right: 4,
          bottom: 18,
          child: Material(
            color: accent,
            elevation: 8,
            shadowColor: accent.withOpacity(0.4),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _addTask(context, ref, notifier),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  Icons.add,
                  color: Theme.of(context).colorScheme.onPrimary,
                  size: 30,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _dateText(BuildContext context, DateTime date) {
    return '${localizedWeekday(context, date.weekday)}, ${date.day} ${localizedMonth(context, date.month)}';
  }

  // Правильное склонение слова «день».
  String _streakWord(BuildContext context, int count) {
    final isRu = tr(context, 'ru', 'en') == 'ru';
    if (!isRu) return count == 1 ? 'day' : 'days';
    final lastTwo = count % 100;
    final last = count % 10;

    if (lastTwo >= 11 && lastTwo <= 14) return 'дней';
    if (last == 1) return 'день';
    if (last >= 2 && last <= 4) return 'дня';
    return 'дней';
  }

  // Формат даты должен совпадать с форматом даты в базе данных.
  String _dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Widget _weekStrip(
    BuildContext context,
    DateTime now,
    TodayData data,
  ) {
    final letters = List.generate(7, (index) => localizedWeekday(context, index + 1, short: true));
    final accent = Theme.of(context).colorScheme.primary;

    final monday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));

    return Row(
      children: List.generate(7, (index) {
        final day = monday.add(Duration(days: index));
        final key = _dateKey(day);

        final selected = key == _dateKey(now);
        final completed = data.completedDates.contains(key);
        final skipped = data.skippedDates.contains(key);

        final circleColor = completed
            ? _green.withOpacity(0.22)
            : skipped
                ? accent.withOpacity(0.22)
                : selected
                    ? accent
                    : _card(context);

        final textColor = completed
            ? _green
            : skipped || selected
                ? accent
                : _muted(context);

        return Expanded(
          child: Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                  border: selected
                      ? Border.all(color: accent, width: 2)
                      : completed
                          ? Border.all(
                              color: _green.withOpacity(0.65),
                              width: 1,
                            )
                          : skipped
                              ? Border.all(
                                  color: accent.withOpacity(0.65),
                                  width: 1,
                                )
                              : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${day.day}',
                  style: TextStyle(
                    color: completed
                        ? _green
                        : selected
                            ? Theme.of(context).colorScheme.onPrimary
                            : textColor,
                    fontSize: 13,
                    fontWeight: selected || completed
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                letters[index],
                style: TextStyle(
                  color: textColor,
                  fontSize: 12,
                  fontWeight: completed || skipped
                      ? FontWeight.w600
                      : FontWeight.w400,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _taskList(
    BuildContext context,
    WidgetRef ref,
    TodayNotifier notifier,
    TodayData data,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: _card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < data.orderedTasks.length; i++) ...[
            _taskRow(
              context,
              ref,
              notifier,
              data.orderedTasks[i],
            ),
            if (i != data.orderedTasks.length - 1)
              Divider(
                height: 1,
                color: _border(context),
                indent: 14,
                endIndent: 14,
              ),
          ],
        ],
      ),
    );
  }

  Widget _taskRow(
    BuildContext context,
    WidgetRef ref,
    TodayNotifier notifier,
    TodayTask task,
  ) {
    final accent = Theme.of(context).colorScheme.primary;

    final category = task.category >= 0 &&
            task.category < _categories.length
        ? categoryLabel(context, task.category)
        : 'Другое';

    final difficulty = task.difficulty >= 0 &&
            task.difficulty < _difficulties.length
        ? difficultyLabel(context, task.difficulty)
        : 'Обычная';

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.horizontal,
      background: Container(
        color: _green.withOpacity(0.18),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 18),
        child: Row(
          children: [
            Icon(Icons.event, color: _green),
            SizedBox(width: 8),
            Text(
              tr(context, 'На завтра', 'Tomorrow'),
              style: TextStyle(color: _green),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        color: Colors.red.withOpacity(0.18),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              tr(context, 'Удалить', 'Delete'),
              style: TextStyle(color: Colors.red),
            ),
            SizedBox(width: 8),
            Icon(Icons.delete_outline, color: Colors.red),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          if (task.done) {
            _message(
              context,
              tr(context, 'Выполненную задачу переносить не нужно.', 'This task is already completed and does not need to be moved.'),
            );
            return false;
          }

          try {
            await notifier.moveTaskToTomorrow(task.id);

            if (context.mounted) {
              _message(context, tr(context, 'Задача перенесена на завтра.', 'Task moved to tomorrow.'));
            }

            return true;
          } catch (error) {
            if (context.mounted) {
              _message(context, tr(context, 'Не удалось перенести задачу: $error', 'Could not move task: $error'));
            }
            return false;
          }
        }

        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: _card(context),
            title: Text(
              tr(context, 'Удалить задачу?', 'Delete task?'),
              style: TextStyle(color: _mainText(context)),
            ),
            content: Text(
              tr(context, '«${task.title}» будет удалена.', '“${task.title}” will be deleted.'),
              style: TextStyle(color: _muted(context)),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, false),
                child: Text(tr(context, 'Отмена', 'Cancel')),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, true),
                child: Text(tr(context, 'Удалить', 'Delete')),
              ),
            ],
          ),
        );

        if (confirmed == true) {
          await _run(
            context,
            () => notifier.deleteTask(task.id),
          );
          return true;
        }

        return false;
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => _run(
                context,
                () => notifier.toggleTask(task),
              ),
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: task.done ? _green : Colors.transparent,
                  border: Border.all(
                    color: task.done ? _green : _muted(context),
                    width: 1.7,
                  ),
                ),
                child: task.done
                    ? Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 17,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: TextStyle(
                      color: task.done ? _muted(context) : _mainText(context),
                      fontSize: 15,
                      height: 1.3,
                      decoration: task.done
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 9,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(color: _border(context)),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          difficulty,
                          style: TextStyle(
                            color: _muted(context),
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Text(
                        category,
                        style: TextStyle(
                          color: _muted(context),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              constraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              padding: EdgeInsets.zero,
              onPressed: task.done
                  ? null
                  : () => _openFocusTimer(context, ref, notifier, task),
              icon: Icon(
                Icons.play_arrow_outlined,
                color: _muted(context),
                size: 20,
              ),
            ),
            IconButton(
              constraints: const BoxConstraints(
                minWidth: 32,
                minHeight: 32,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => _run(
                context,
                () => notifier.togglePriority(task),
              ),
              icon: Icon(
                task.starred ? Icons.star : Icons.star_border,
                color: task.starred ? accent : _muted(context),
                size: 20,
              ),
            ),
            IconButton(
              constraints: const BoxConstraints(
                minWidth: 30,
                minHeight: 32,
              ),
              padding: EdgeInsets.zero,
              onPressed: () => _confirmDelete(context, notifier, task),
              icon: Icon(
                Icons.close,
                color: _muted(context),
                size: 19,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFocusTimer(
    BuildContext context,
    WidgetRef ref,
    TodayNotifier notifier,
    TodayTask task,
  ) async {
    final settings = ref.read(settingsProvider).valueOrNull;

    final workMinutes = settings?.focusWorkMinutes ?? 25;
    final breakMinutes = settings?.focusBreakMinutes ?? 5;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return FocusTimerSheet(
          taskTitle: task.title,
          initialWorkMinutes: workMinutes,
          initialBreakMinutes: breakMinutes,
          initialFocusSound: settings?.focusSound ?? 'alarm',
          initialCustomSoundUri: settings?.focusCustomSoundUri ?? '',
          english: settings?.lang == 'en',
          onSave: (seconds) =>
              notifier.addFocusSeconds(task.id, seconds),
        );
      },
    );
  }

  Widget _emptyTasks(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border(context)),
      ),
      child: Text(
        tr(context, 'Задач пока нет. Нажми +, чтобы добавить первую.', 'No tasks yet. Tap + to add your first task.'),
        textAlign: TextAlign.center,
        style: TextStyle(color: _muted(context), fontSize: 14),
      ),
    );
  }

  Widget _sleepCard(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) {
    final sleepText = data.sleepMinutes == null
        ? tr(context, 'Ожидает записи подъёма', 'Waiting for wake-up time')
        : tr(context, '${data.sleepMinutes! ~/ 60} ч ${data.sleepMinutes! % 60} мин', '${data.sleepMinutes! ~/ 60} h ${data.sleepMinutes! % 60} min');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _smallValue(context, tr(context, 'Отбой прошлой ночью', 'Bedtime last night'), data.bedtime ?? '—'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _smallValue(context, tr(context, 'Подъём сегодня', 'Wake-up today'), data.wakeTime ?? '—'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            tr(context, 'Продолжительность: $sleepText', 'Duration: $sleepText'),
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (data.nextBedtime != null) ...[
            const SizedBox(height: 6),
            Text(
              tr(context, 'На следующую ночь записано: ${data.nextBedtime}', 'Bedtime saved for tonight: ${data.nextBedtime}'),
              style: TextStyle(color: _muted(context), fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _recordBedtime(context, notifier),
                  icon: const Icon(Icons.nightlight_outlined),
                  label: Text(tr(context, 'Отбой', 'Bedtime')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _recordWakeTime(context, notifier),
                  icon: const Icon(Icons.wb_sunny_outlined),
                  label: Text(tr(context, 'Подъём', 'Wake-up')),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            tr(context, 'Вечером запиши примерное время сна. Утром — время пробуждения.', 'In the evening, record your approximate bedtime. In the morning, record when you woke up.'),
            style: TextStyle(color: _muted(context), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Future<void> _recordBedtime(
    BuildContext context,
    TodayNotifier notifier,
  ) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      helpText: tr(context, 'Во сколько примерно ложишься спать?', 'About what time do you go to bed?'),
    );
    if (selected == null || !context.mounted) return;

    final value = _formatTime(selected);
    await _run(context, () => notifier.saveBedtimeForTomorrow(value));
    if (context.mounted) _message(context, tr(context, 'Время отбоя сохранено: $value', 'Bedtime saved: $value'));
  }

  Future<void> _recordWakeTime(
    BuildContext context,
    TodayNotifier notifier,
  ) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      helpText: tr(context, 'Во сколько ты проснулся?', 'What time did you wake up?'),
    );
    if (selected == null || !context.mounted) return;

    final value = _formatTime(selected);
    await _run(context, () => notifier.saveWakeTime(value));
    if (context.mounted) _message(context, tr(context, 'Время пробуждения сохранено: $value', 'Wake-up time saved: $value'));
  }

  Widget _wrapUpCard(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _card(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _smallValue(context, tr(context, 'Настроение', 'Mood'), data.mood?.toString() ?? '—')),
              const SizedBox(width: 10),
              Expanded(child: _smallValue(context, tr(context, 'Энергия', 'Energy'), data.energy?.toString() ?? '—')),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            data.note.isEmpty ? tr(context, 'Как прошёл день?', 'How was your day?') : data.note,
            style: TextStyle(color: _muted(context), fontSize: 14),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => _showWrapUp(context, notifier, data),
              child: Text(tr(context, 'Изменить итоги дня', 'Edit daily reflection')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallValue(BuildContext context, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: _muted(context),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 11,
          ),
          decoration: BoxDecoration(
            color: _card(context),
            border: Border.all(color: _border(context)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _mainText(context),
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _skipButton(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) {
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: () => _run(context, notifier.toggleSkip),
        style: TextButton.styleFrom(
          backgroundColor: _card(context),
          foregroundColor: _mainText(context),
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: _border(context)),
          ),
        ),
        child: Text(
          data.skipped
              ? tr(context, 'День пропущен. Отменить', 'Day skipped. Undo')
              : tr(context, 'Пропустить сегодня (серия сохранится)', 'Skip today (streak is preserved)'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _addTask(
    BuildContext context,
    WidgetRef ref,
    TodayNotifier notifier,
  ) async {
    final titleController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    int category = 0;
    int difficulty = 1;
    bool repeatDaily = false;

    List<dynamic> quickTasks;

    try {
      quickTasks = await ref.read(quickTasksProvider.future);
    } catch (error) {
      if (context.mounted) {
        _message(context, tr(context, 'Не удалось загрузить быстрые задачи.', 'Could not load quick tasks.'));
      }
      titleController.dispose();
      return;
    }

    if (!context.mounted) {
      titleController.dispose();
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      barrierColor: Colors.black.withOpacity(0.72),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(26),
        ),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final accent =
                Theme.of(sheetContext).colorScheme.primary;
            final bottomInset =
                MediaQuery.of(sheetContext).viewInsets.bottom;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                18,
                18,
                bottomInset + 18,
              ),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              tr(context, 'Новая задача', 'New task'),
                              style: TextStyle(
                                color: _mainText(context),
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                Navigator.pop(sheetContext),
                            icon: Icon(
                              Icons.close,
                              color: _muted(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        tr(context, 'Быстро добавить', 'Quick add'),
                        style: TextStyle(
                          color: _muted(context),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (quickTasks.isEmpty)
                        Text(
                          tr(context, 'Список быстрых задач пуст.', 'The quick task list is empty.'),
                          style: TextStyle(
                            color: _muted(context),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final quickTask in quickTasks)
                              ActionChip(
                                label: Text(
                                  '+ ${quickTask.title}',
                                  style: TextStyle(
                                    color: _mainText(context),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                backgroundColor: _card(context),
                                side: BorderSide(
                                  color: _border(context),
                                ),
                                shape: const StadiumBorder(),
                                onPressed: () async {
                                  await _run(
                                    context,
                                    () => notifier.addTask(
                                      title: quickTask.title,
                                      category: quickTask.category,
                                      difficulty: quickTask.difficulty,
                                      minutes: quickTask.minutes,
                                    ),
                                  );

                                  if (sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                  }
                                },
                              ),
                          ],
                        ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: titleController,
                        autofocus: true,
                        style: TextStyle(
                          color: _mainText(context),
                          fontSize: 17,
                        ),
                        decoration: InputDecoration(
                          hintText: tr(context, 'Название задачи', 'Task name'),
                          hintStyle: TextStyle(
                            color: _muted(context),
                          ),
                          filled: true,
                          fillColor: _card(context),
                          contentPadding:
                              const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide:
                                BorderSide(color: _border(context)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(
                              color: accent,
                              width: 2,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return tr(context, 'Введи название задачи', 'Enter a task name');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: category,
                              isExpanded: true,
                              dropdownColor: _card(context),
                              style: TextStyle(
                                color: _mainText(context),
                                fontSize: 14,
                              ),
                              decoration:
                                  _dropdownDecoration(sheetContext, accent),
                              items: List.generate(
                                _categories.length,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text(
                                    categoryLabel(context, i),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              onChanged: (value) {
                                if (value != null) {
                                  setSheetState(() {
                                    category = value;
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: difficulty,
                              isExpanded: true,
                              dropdownColor: _card(context),
                              style: TextStyle(
                                color: _mainText(context),
                                fontSize: 14,
                              ),
                              decoration:
                                  _dropdownDecoration(sheetContext, accent),
                              items: List.generate(
                                _difficulties.length,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text(
                                    difficultyLabel(context, i),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              onChanged: (value) {
                                if (value != null) {
                                  setSheetState(() {
                                    difficulty = value;
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: repeatDaily,
                        onChanged: (value) {
                          setSheetState(() => repeatDaily = value);
                        },
                        secondary: Icon(Icons.repeat_rounded, color: accent),
                        title: Text(tr(context, 'Повторять каждый день', 'Repeat every day')),
                        subtitle: Text(tr(context, 'Создавать новую копию в начале каждого дня', 'Create a fresh copy at the start of each day')),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Theme.of(sheetContext)
                                .colorScheme.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          onPressed: () {
                            if (!formKey.currentState!.validate()) {
                              return;
                            }

                            Navigator.pop(sheetContext);
                            _run(
                              context,
                              () => notifier.addTask(
                                title: titleController.text.trim(),
                                category: category,
                                difficulty: difficulty,
                                minutes: 30,
                                repeatDaily: repeatDaily,
                              ),
                            );
                          },
                          child: Text(
                            tr(context, 'Добавить задачу', 'Add task'),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
  }

  Future<void> _manageDailyTasks(
    BuildContext context,
    TodayNotifier notifier,
  ) async {
    var templates = await notifier.loadDailyTemplates();
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final active = templates.where((item) => item['enabled'] == 1).length;
          return AlertDialog(
            title: Text(tr(context, 'Ежедневные задачи', 'Daily tasks')),
            content: SizedBox(
              width: double.maxFinite,
              child: templates.isEmpty
                  ? Text(tr(context, 'Пока нет повторяющихся задач. Создай задачу и включи повторение.', 'No recurring tasks yet. Create a task and enable daily repetition.'))
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(tr(context, 'Активно: $active', 'Active: $active')),
                        ),
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 320),
                          child: ListView(
                            shrinkWrap: true,
                            children: [
                              for (final item in templates)
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(item['title'] as String),
                                  subtitle: Text(
                                    item['enabled'] == 1
                                        ? tr(context, 'Повторяется ежедневно', 'Repeats daily')
                                        : tr(context, 'Приостановлена', 'Paused'),
                                  ),
                                  value: item['enabled'] == 1,
                                  onChanged: (enabled) async {
                                    await notifier.setDailyTemplateEnabled(
                                      item['id'] as String,
                                      enabled,
                                    );
                                    final updated = await notifier.loadDailyTemplates();
                                    if (!dialogContext.mounted) return;
                                    setDialogState(() => templates = updated);
                                  },
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(tr(context, 'Готово', 'Done')),
              ),
            ],
          );
        },
      ),
    );
  }

  InputDecoration _dropdownDecoration(BuildContext context, Color accent) {
    return InputDecoration(
      filled: true,
      fillColor: _card(context),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 14,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _border(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: accent),
      ),
    );
  }

  Future<void> _showWrapUp(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) async {
    int? mood = data.mood;
    int? energy = data.energy;
    final note = TextEditingController(text: data.note);

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final accent = Theme.of(dialogContext).colorScheme.primary;
          return AlertDialog(
            backgroundColor: _card(context),
            title: Text(tr(context, 'Итоги дня', 'Day summary'), style: TextStyle(color: _mainText(context))),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ratingSelector(
                    context: dialogContext,
                    title: tr(context, 'Настроение', 'Mood'),
                    value: mood,
                    onChanged: (value) => setDialogState(() => mood = value),
                    accent: accent,
                  ),
                  const SizedBox(height: 16),
                  _ratingSelector(
                    context: dialogContext,
                    title: tr(context, 'Энергия', 'Energy'),
                    value: energy,
                    onChanged: (value) => setDialogState(() => energy = value),
                    accent: accent,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: note,
                    maxLines: 3,
                    style: TextStyle(color: _mainText(context)),
                    decoration: InputDecoration(
                      labelText: tr(context, 'Как прошёл день?', 'How was your day?'),
                      hintText: tr(context, 'Краткие заметки о дне...', 'Brief notes about the day...'),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(tr(context, 'Отмена', 'Cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(tr(context, 'Сохранить', 'Save')),
              ),
            ],
          );
        },
      ),
    );

    if (result == true && context.mounted) {
      await _run(
        context,
        () => notifier.saveWrapUp(
          mood: mood,
          energy: energy,
          note: note.text.trim(),
        ),
      );
    }
    note.dispose();
  }

  Widget _ratingSelector({
    required BuildContext context,
    required String title,
    required int? value,
    required ValueChanged<int?> onChanged,
    required Color accent,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: _mainText(context),
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 9),
        Row(
          children: List.generate(5, (index) {
            final number = index + 1;
            final selected = value == number;

            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onChanged(
                    selected ? null : number,
                  ),
                  child: Container(
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? accent.withOpacity(0.22)
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected ? accent : _border(context),
                      ),
                    ),
                    child: Text(
                      '$number',
                      style: TextStyle(
                        color: selected ? accent : _muted(context),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TodayNotifier notifier,
    TodayTask task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card(context),
        title: Text(
          tr(context, 'Удалить задачу?', 'Delete task?'),
          style: TextStyle(color: _mainText(context)),
        ),
        content: Text(
          tr(context, '«${task.title}» будет удалена.', '“${task.title}” will be deleted.'),
          style: TextStyle(color: _muted(context)),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: Text(tr(context, 'Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: Text(tr(context, 'Удалить', 'Delete')),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _run(
        context,
        () => notifier.deleteTask(task.id),
      );
    }
  }

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error) {
      if (!context.mounted) return;

      final message = error.toString().contains('priority_limit')
          ? tr(context, 'Можно выбрать не более трёх приоритетов.', 'You can select up to three priorities.')
          : tr(context, 'Ошибка: $error', 'Error: $error');

      _message(context, message);
    }
  }

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _card(context),
      ),
    );
  }
}
