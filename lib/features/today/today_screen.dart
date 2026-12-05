import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'today_provider.dart';
import 'today_repository.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  static const _categories = [
    'Школа',
    'Английский',
    'Математика',
    'Программирование',
    'Спорт',
    'Отдых',
    'Чтение',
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
    final today = ref.watch(todayProvider);

    return today.when(
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40),
              const SizedBox(height: 12),
              const Text('Не удалось загрузить задачи'),
              const SizedBox(height: 8),
              Text(
                error.toString(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () =>
                    ref.read(todayProvider.notifier).refresh(),
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      ),
      data: (data) => _buildContent(context, ref, data),
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    TodayData data,
  ) {
    final notifier = ref.read(todayProvider.notifier);

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _progressCard(data),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Мои задачи',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${data.doneCount}/${data.tasks.length}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (data.skipped)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.event_busy),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('Сегодня отмечен как день отдыха'),
                    ),
                    TextButton(
                      onPressed: () => _run(
                        context,
                        notifier.toggleSkip,
                      ),
                      child: const Text('Отменить'),
                    ),
                  ],
                ),
              ),
            ),

          if (data.tasks.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(Icons.task_alt, size: 40),
                    SizedBox(height: 12),
                    Text(
                      'Пока нет задач',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    SizedBox(height: 4),
                    Text('Добавь первую задачу на сегодня'),
                  ],
                ),
              ),
            )
          else
            ...data.orderedTasks.map(
              (task) => _taskCard(context, notifier, task),
            ),

          const SizedBox(height: 12),

          OutlinedButton.icon(
            onPressed: () => _addTask(context, notifier),
            icon: const Icon(Icons.add),
            label: const Text('Добавить задачу'),
          ),

          const SizedBox(height: 12),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.nights_stay_outlined),
                  title: const Text('Итоги дня'),
                  subtitle: const Text(
                    'Сон, настроение, энергия и заметка',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showWrapUp(context, notifier, data),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.event_available_outlined),
                  title: const Text('Пропустить день'),
                  subtitle: const Text(
                    'Отметить сегодняшний день как отдых',
                  ),
                  trailing: Switch(
                    value: data.skipped,
                    onChanged: (_) => _run(
                      context,
                      notifier.toggleSkip,
                    ),
                  ),
                  onTap: () => _run(
                    context,
                    notifier.toggleSkip,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressCard(TodayData data) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            SizedBox(
              width: 76,
              height: 76,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: data.percent / 100,
                    strokeWidth: 8,
                    backgroundColor: Colors.grey.withValues(alpha: 0.2),
                  ),
                  Center(
                    child: Text(
                      '${data.percent}%',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Прогресс за сегодня',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Выполнено: ${data.doneCount}'),
                  Text('Осталось: ${data.remainingCount}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _taskCard(
    BuildContext context,
    TodayNotifier notifier,
    TodayTask task,
  ) {
    final category = task.category >= 0 &&
            task.category < _categories.length
        ? _categories[task.category]
        : 'Другое';

    final difficulty = task.difficulty >= 0 &&
            task.difficulty < _difficulties.length
        ? _difficulties[task.difficulty]
        : 'Обычная';

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 8,
        ),
        child: Row(
          children: [
            Checkbox(
              value: task.done,
              onChanged: (_) => _run(
                context,
                () => notifier.toggleTask(task),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration: task.done
                          ? TextDecoration.lineThrough
                          : null,
                      color: task.done
                          ? Theme.of(context).disabledColor
                          : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$category · $difficulty · ${task.minutes} мин.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Изменить приоритет',
              onPressed: () => _run(
                context,
                () => notifier.togglePriority(task),
              ),
              icon: Icon(
                task.starred ? Icons.star : Icons.star_border,
                color: task.starred ? Colors.amber : null,
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'difficulty') {
                  _run(
                    context,
                    () => notifier.cycleDifficulty(task),
                  );
                } else if (value == 'delete') {
                  _confirmDelete(context, notifier, task);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'difficulty',
                  child: Text('Изменить сложность'),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text('Удалить'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addTask(
    BuildContext context,
    TodayNotifier notifier,
  ) async {
    final titleController = TextEditingController();
    final minutesController = TextEditingController(text: '30');
    final formKey = GlobalKey<FormState>();

    int category = 0;
    int difficulty = 1;

    final result = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Новая задача'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Название задачи',
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Введи название'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: category,
                    decoration: const InputDecoration(
                      labelText: 'Категория',
                    ),
                    items: List.generate(
                      _categories.length,
                      (i) => DropdownMenuItem(
                        value: i,
                        child: Text(_categories[i]),
                      ),
                    ),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => category = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: difficulty,
                    decoration: const InputDecoration(
                      labelText: 'Сложность',
                    ),
                    items: List.generate(
                      _difficulties.length,
                      (i) => DropdownMenuItem(
                        value: i,
                        child: Text(_difficulties[i]),
                      ),
                    ),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => difficulty = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: minutesController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Время в минутах',
                    ),
                    validator: (value) {
                      final minutes = int.tryParse(value ?? '');
                      if (minutes == null || minutes < 0) {
                        return 'Введи корректное число';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;

                Navigator.pop(dialogContext, {
                  'title': titleController.text.trim(),
                  'category': category,
                  'difficulty': difficulty,
                  'minutes': int.parse(minutesController.text),
                });
              },
              child: const Text('Добавить'),
            ),
          ],
        ),
      ),
    );

    titleController.dispose();
    minutesController.dispose();

    if (result == null) return;

    await _run(
      context,
      () => notifier.addTask(
        title: result['title'] as String,
        category: result['category'] as int,
        difficulty: result['difficulty'] as int,
        minutes: result['minutes'] as int,
      ),
    );
  }

  Future<void> _showWrapUp(
    BuildContext context,
    TodayNotifier notifier,
    TodayData data,
  ) async {
    final sleepController = TextEditingController(
      text: data.sleepMinutes?.toString() ?? '',
    );
    final bedtimeController = TextEditingController(
      text: data.bedtime ?? '',
    );
    final wakeController = TextEditingController(
      text: data.wakeTime ?? '',
    );
    final noteController = TextEditingController(text: data.note);

    final moodController = TextEditingController(
      text: data.mood?.toString() ?? '',
    );
    final energyController = TextEditingController(
      text: data.energy?.toString() ?? '',
    );

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Итоги дня'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _numberField(sleepController, 'Сон в минутах'),
              _numberField(moodController, 'Настроение (1–5)'),
              _numberField(energyController, 'Энергия (1–5)'),
              TextField(
                controller: bedtimeController,
                decoration: const InputDecoration(
                  labelText: 'Время отхода ко сну',
                  hintText: '22:30',
                ),
              ),
              TextField(
                controller: wakeController,
                decoration: const InputDecoration(
                  labelText: 'Время пробуждения',
                  hintText: '06:00',
                ),
              ),
              TextField(
                controller: noteController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Заметка',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );

    if (result == true) {
      final mood = int.tryParse(moodController.text);
      final energy = int.tryParse(energyController.text);

      await _run(
        context,
        () => notifier.saveWrapUp(
          sleepMinutes: int.tryParse(sleepController.text),
          bedtime: bedtimeController.text.trim().isEmpty
              ? null
              : bedtimeController.text.trim(),
          wakeTime: wakeController.text.trim().isEmpty
              ? null
              : wakeController.text.trim(),
          mood: mood != null && mood >= 1 && mood <= 5
              ? mood
              : null,
          energy: energy != null && energy >= 1 && energy <= 5
              ? energy
              : null,
          note: noteController.text,
        ),
      );
    }

    sleepController.dispose();
    bedtimeController.dispose();
    wakeController.dispose();
    moodController.dispose();
    energyController.dispose();
    noteController.dispose();
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
  ) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TodayNotifier notifier,
    TodayTask task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить задачу?'),
        content: Text('«${task.title}» будет удалена.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Удалить'),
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
          ? 'Можно выбрать не более трёх приоритетов.'
          : 'Не удалось выполнить действие: $error';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }
}
