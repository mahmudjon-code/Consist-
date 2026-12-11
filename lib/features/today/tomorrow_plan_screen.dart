import 'package:flutter/material.dart';
import '../../core/strings.dart';

import '../settings/quick_tasks_repository.dart';
import 'today_repository.dart';
import 'tomorrow_plan_repository.dart';

class TomorrowPlanScreen extends StatefulWidget {
  const TomorrowPlanScreen({super.key});

  @override
  State<TomorrowPlanScreen> createState() =>
      _TomorrowPlanScreenState();
}

class _TomorrowPlanScreenState extends State<TomorrowPlanScreen> {
  final _repository = TomorrowPlanRepository();
  final _quickTasksRepository = QuickTasksRepository();

  List<TodayTask> _tasks = [];
  bool _loading = true;

  static const _categories = [
    'Без категории',
    'Учёба',
    tr(context, 'Спорт', 'Sport'),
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

  String get _date => _repository.tomorrowKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final tasks = await _repository.loadTasks(_date);

      if (!mounted) return;

      setState(() {
        _tasks = tasks;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() => _loading = false);
      _message(tr(context, 'Не удалось загрузить задачи: $error', 'Could not load tasks: $error'));
    }
  }

  String _dateLabel() {
    final date = DateTime.now().add(const Duration(days: 1));

    const months = [
      'января', 'февраля', 'марта', 'апреля',
      'мая', 'июня', 'июля', 'августа',
      'сентября', 'октября', 'ноября', 'декабря',
    ];

    return '${date.day} ${months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text(tr(context, tr(context, 'План на завтра', 'Plan for tomorrow'), 'Plan for tomorrow')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editTask(),
        backgroundColor: accent,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    _dateLabel(),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr(context, '${_tasks.length} задач запланировано', '${_tasks.length} tasks planned'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _addQuickTask,
                    icon: const Icon(Icons.flash_on_outlined),
                    label: const Text(tr(context, tr(context, 'Добавить быструю задачу', 'Add a quick task'), 'Add a quick task')),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_tasks.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.event_note_outlined,
                            size: 42,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            tr(context, tr(context, 'План пока пуст', 'The plan is empty'), 'The plan is empty'),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tr(context, tr(context, 'Добавь задачи, которые хочешь выполнить завтра.', 'Add tasks you want to complete tomorrow.'), 'Add tasks you want to complete tomorrow.'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ..._tasks.map(_taskCard),
                  const SizedBox(height: 90),
                ],
              ),
            ),
    );
  }

  Widget _taskCard(TodayTask task) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 6,
        ),
        title: Text(
          task.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '${_categories[task.category.clamp(0, 5).toInt()]} · '
            '${_difficulties[task.difficulty.clamp(0, 3).toInt()]} · '
            tr(context, '${task.minutes} мин', '${task.minutes} min'),
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              _editTask(task: task);
            } else if (value == 'delete') {
              _deleteTask(task);
            }
          },
          itemBuilder: (context) => const [
            PopupMenuItem(
              value: 'edit',
              child: Text(tr(context, tr(context, 'Редактировать', 'Edit'), 'Edit')),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text(tr(context, tr(context, 'Удалить', 'Delete'), 'Delete')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addQuickTask() async {
    try {
      final quickTasks = await _quickTasksRepository.loadAll();

      if (!mounted) return;

      if (quickTasks.isEmpty) {
        _message(tr(context, tr(context, 'Список быстрых задач пуст.', 'The quick task list is empty.'), 'The quick task list is empty.'));
        return;
      }

      final selected = await showModalBottomSheet<QuickTask>(
        context: context,
        builder: (context) {
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: [
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    tr(context, tr(context, 'Выбери быструю задачу', 'Choose a quick task'), 'Choose a quick task'),
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ...quickTasks.map(
                  (task) => ListTile(
                    leading: const Icon(Icons.flash_on_outlined),
                    title: Text(task.title),
                    subtitle: Text(tr(context, '${task.minutes} минут', '${task.minutes} minutes')),
                    onTap: () => Navigator.pop(context, task),
                  ),
                ),
              ],
            ),
          );
        },
      );

      if (selected == null || !mounted) return;

      await _repository.addTask(
        date: _date,
        title: selected.title,
        category: selected.category,
        difficulty: selected.difficulty,
        minutes: selected.minutes,
      );

      await _load();

      if (mounted) {
        _message(tr(context, tr(context, 'Задача добавлена в план на завтра.', 'Task added to tomorrow\'s plan.'), 'Task added to tomorrow\'s plan.'));
      }
    } catch (error) {
      _message(tr(context, tr(context, 'Не удалось добавить задачу: $error', 'Could not add task: $error'), 'Could not add task: $error'));
    }
  }

  Future<void> _editTask({TodayTask? task}) async {
    final title = TextEditingController(text: task?.title ?? '');

    int category = task?.category ?? 0;
    int difficulty = task?.difficulty ?? 1;
    int minutes = task?.minutes ?? 30;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final theme = Theme.of(context);

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task == null ? tr(context, tr(context, 'Новая задача', 'New task'), 'New task') : tr(context, tr(context, 'Редактировать задачу', 'Edit task'), 'Edit task'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: title,
                      autofocus: true,
                      maxLength: 100,
                      decoration: const InputDecoration(
                        labelText: tr(context, tr(context, 'Название задачи', 'Task name'), 'Task name'),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      value: category,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: tr(context, tr(context, 'Категория', 'Category'), 'Category'),
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(
                        _categories.length,
                        (index) => DropdownMenuItem(
                          value: index,
                          child: Text(_categories[index]),
                        ),
                      ),
                      onChanged: (value) {
                        if (value != null) {
                          setSheetState(() => category = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      value: difficulty,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: tr(context, tr(context, 'Сложность', 'Difficulty'), 'Difficulty'),
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(
                        _difficulties.length,
                        (index) => DropdownMenuItem(
                          value: index,
                          child: Text(_difficulties[index]),
                        ),
                      ),
                      onChanged: (value) {
                        if (value != null) {
                          setSheetState(() => difficulty = value);
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    Text(tr(context, tr(context, 'Продолжительность: $minutes минут', 'Duration: $minutes minutes'), 'Duration: $minutes minutes')),
                    Slider(
                      value: minutes.toDouble(),
                      min: 5,
                      max: 240,
                      divisions: 47,
                      label: '$minutes мин',
                      onChanged: (value) {
                        setSheetState(() {
                          minutes = value.round();
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          if (title.text.trim().isEmpty) return;
                          Navigator.pop(sheetContext, true);
                        },
                        child: const Text(tr(context, tr(context, 'Сохранить задачу', 'Save task'), 'Save task')),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (result == true) {
      try {
        if (task == null) {
          await _repository.addTask(
            date: _date,
            title: title.text,
            category: category,
            difficulty: difficulty,
            minutes: minutes,
          );
        } else {
          await _repository.updateTask(
            date: _date,
            id: task.id,
            title: title.text,
            category: category,
            difficulty: difficulty,
            minutes: minutes,
          );
        }

        await _load();
      } catch (error) {
        _message(tr(context, tr(context, 'Ошибка сохранения: $error', 'Save error: $error'), 'Save error: $error'));
      }
    }

    title.dispose();
  }

  Future<void> _deleteTask(TodayTask task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(tr(context, tr(context, 'Удалить задачу?', 'Delete task?'), 'Delete task?')),
        content: Text(tr(context, tr(context, '«${task.title}» будет удалена из плана.', '“${task.title}” will be removed from the plan.'), '“${task.title}” will be removed from the plan.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(tr(context, tr(context, 'Отмена', 'Cancel'), 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(tr(context, tr(context, 'Удалить', 'Delete'), 'Delete')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _repository.deleteTask(
      date: _date,
      id: task.id,
    );

    await _load();
  }

  void _message(String value) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }
}
