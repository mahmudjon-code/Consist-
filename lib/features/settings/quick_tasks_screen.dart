
import 'package:flutter/material.dart';
import '../../core/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'quick_tasks_provider.dart';
import 'quick_tasks_repository.dart';

class QuickTasksScreen extends ConsumerWidget {
  const QuickTasksScreen({super.key});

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
    final tasks = ref.watch(quickTasksProvider);
    final notifier = ref.read(quickTasksProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'Быстрые задачи', 'Quick tasks')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _editTask(context, ref),
        child: const Icon(Icons.add),
      ),
      body: tasks.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tr(context, 'Не удалось загрузить задачи', 'Could not load tasks')),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: notifier.refresh,
                child: Text(tr(context, 'Повторить', 'Retry')),
              ),
            ],
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Text(
                tr(context, 'Список пуст.\nДобавь первую быструю задачу.', 'The list is empty.\nAdd your first quick task.'),
                textAlign: TextAlign.center,
              ),
            );
          }

          return ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            itemCount: items.length,
            onReorder: (oldIndex, newIndex) {
              final reordered = [...items];

              if (newIndex > oldIndex) {
                newIndex--;
              }

              final item = reordered.removeAt(oldIndex);
              reordered.insert(newIndex, item);

              notifier.reorder(reordered);
            },
            itemBuilder: (context, index) {
              final task = items[index];

              final category = task.category >= 0 &&
                      task.category < _categories.length
                  ? categoryLabel(context, task.category)
                  : categoryLabel(context, 0);

              final difficulty = task.difficulty >= 0 &&
                      task.difficulty < _difficulties.length
                  ? difficultyLabel(context, task.difficulty)
                  : difficultyLabel(context, 1);

              return Card(
                key: ValueKey(task.id),
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                    Icons.drag_indicator,
                    color: scheme.onSurfaceVariant,
                  ),
                  title: Text(task.title),
                  subtitle: Text(
                    '$category · $difficulty · '
                    tr(context, '${task.minutes} мин', '${task.minutes} min'),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') {
                        _editTask(context, ref, task: task);
                      } else if (value == 'delete') {
                        _deleteTask(context, ref, task);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(tr(context, 'Изменить', 'Edit')),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(tr(context, 'Удалить', 'Delete')),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _editTask(
    BuildContext context,
    WidgetRef ref, {
    QuickTask? task,
  }) async {
    final controller = TextEditingController(
      text: task?.title ?? '',
    );

    final minutesController = TextEditingController(
      text: (task?.minutes ?? 30).toString(),
    );

    final formKey = GlobalKey<FormState>();

    int category = task?.category ?? 0;
    int difficulty = task?.difficulty ?? 1;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                task == null
                    ? tr(context, 'Новая задача', 'New task')
                    : tr(context, 'Редактировать задачу', 'Edit task'),
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: controller,
                        autofocus: true,
                        decoration: InputDecoration(
                          labelText: tr(context, 'Название', 'Name'),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return tr(context, 'Введи название', 'Enter a name');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<int>(
                        value: category,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: tr(context, 'Категория', 'Category'),
                        ),
                        items: List.generate(
                          _categories.length,
                          (index) => DropdownMenuItem(
                            value: index,
                            child: Text(categoryLabel(context, index)),
                          ),
                        ),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() {
                              category = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<int>(
                        value: difficulty,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: tr(context, 'Сложность', 'Difficulty'),
                        ),
                        items: List.generate(
                          _difficulties.length,
                          (index) => DropdownMenuItem(
                            value: index,
                            child: Text(difficultyLabel(context, index)),
                          ),
                        ),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() {
                              difficulty = value;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: minutesController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: tr(context, 'Время в минутах', 'Time in minutes'),
                        ),
                        validator: (value) {
                          final minutes = int.tryParse(
                            value?.trim() ?? '',
                          );

                          if (minutes == null ||
                              minutes < 0 ||
                              minutes > 1440) {
                            return tr(context, 'Укажи число от 0 до 1440', 'Enter a number from 0 to 1440');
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
                  onPressed: () =>
                      Navigator.pop(dialogContext),
                  child: Text(tr(context, 'Отмена', 'Cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) {
                      return;
                    }

                    final minutes = int.parse(
                      minutesController.text.trim(),
                    );

                    try {
                      if (task == null) {
                        await ref
                            .read(quickTasksProvider.notifier)
                            .add(
                              title: controller.text,
                              category: category,
                              difficulty: difficulty,
                              minutes: minutes,
                            );
                      } else {
                        await ref
                            .read(quickTasksProvider.notifier)
                            .updateTask(
                              id: task.id,
                              title: controller.text,
                              category: category,
                              difficulty: difficulty,
                              minutes: minutes,
                            );
                      }

                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                    } catch (error) {
                      if (dialogContext.mounted) {
                        ScaffoldMessenger.of(dialogContext)
                            .showSnackBar(
                          SnackBar(
                            content: Text(
                              tr(context, 'Не удалось сохранить: $error', 'Could not save: $error'),
                            ),
                          ),
                        );
                      }
                    }
                  },
                  child: Text(tr(context, 'Сохранить', 'Save')),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    minutesController.dispose();
  }

  Future<void> _deleteTask(
    BuildContext context,
    WidgetRef ref,
    QuickTask task,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Удалить задачу?', 'Delete task?')),
        content: Text(tr(context, '«${task.title}» будет удалена из списка.', '“${task.title}” will be removed from the list.')),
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
      await ref
          .read(quickTasksProvider.notifier)
          .delete(task.id);
    }
  }
}
