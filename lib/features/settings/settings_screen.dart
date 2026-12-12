import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../data/app_database.dart';
import '../today/today_provider.dart';
import '../sport/sport_provider.dart';
import '../../core/data_refresh.dart';
import 'accent_settings_screen.dart';
import 'backup_service.dart';
import 'quick_tasks_provider.dart';
import 'quick_tasks_screen.dart';
import 'settings_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(stringsProvider);
    final settings = ref.watch(settingsProvider).valueOrNull;
    final notifier = ref.read(settingsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    if (settings == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: accentById(settings.accent).color,
                shape: BoxShape.circle,
              ),
            ),
            title: Text(s.accent),
            subtitle: Text({
              'violet': tr(context, 'Фиолетовый', 'Violet'),
              'blue': tr(context, 'Синий', 'Blue'),
              'teal': tr(context, 'Бирюзовый', 'Turquoise'),
              'mint': tr(context, 'Мятный', 'Mint'),
              'lime': tr(context, 'Лаймовый', 'Lime'),
              'cyan': tr(context, 'Голубой', 'Light blue'),
              'gold': tr(context, 'Золотой', 'Gold'),
              'orange': tr(context, 'Оранжевый', 'Orange'),
              'rose': tr(context, 'Розовый', 'Pink'),
              'coral': tr(context, 'Коралловый', 'Coral'),
              'malachite': tr(context, 'Малахитовый', 'Malachite'),
              'carmine': tr(context, 'Карминовый', 'Carmine'),
              'periwinkle': tr(context, 'Барвинок', 'Periwinkle'),
              'emerald': tr(context, 'Изумрудный', 'Emerald'),
              'indigo': tr(context, 'Индиго', 'Indigo'),
              'saffron': tr(context, 'Шафрановый', 'Saffron'),
              'magenta': tr(context, 'Маджента', 'Magenta'),
              'terracotta': tr(context, 'Терракотовый', 'Terracotta'),
              'burgundy': tr(context, 'Бордовый', 'Burgundy'),
              'slate': tr(context, 'Сланцевый', 'Slate'),
            }[settings.accent] ?? tr(context, 'Фиолетовый', 'Violet')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AccentSettingsScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 28),
          Text(
            s.theme,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'dark',
                label: Text(s.themeDark),
              ),
              ButtonSegment(
                value: 'light',
                label: Text(s.themeLight),
              ),
              ButtonSegment(
                value: 'auto',
                label: Text(s.themeAuto),
              ),
            ],
            selected: {settings.theme},
            onSelectionChanged: (v) {
              notifier.setTheme(v.first);
            },
          ),

          const SizedBox(height: 28),
          Text(
            s.language,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: 'ru',
                label: Text(tr(context, 'Русский', 'Russian')),
              ),
              ButtonSegment(
                value: 'en',
                label: Text(tr(context, 'Английский', 'English')),
              ),
            ],
            selected: {settings.lang},
            onSelectionChanged: (v) {
              notifier.setLang(v.first);
            },
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, 'Быстрые задачи', 'Quick tasks')),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bolt_outlined),
            title: Text(tr(context, 'Управление быстрыми задачами', 'Manage quick tasks')),
            subtitle: Text(
              tr(context, 'Добавление, редактирование и сортировка', 'Add, edit and reorder tasks'),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const QuickTasksScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 24),
          _sectionTitle(context, tr(context, 'Фокусировка', 'Focus')),
          const SizedBox(height: 8),
          _durationTile(
            context: context,
            title: tr(context, 'Рабочий интервал', 'Work interval'),
            subtitle: tr(context, 'Продолжительность одной сессии', 'Duration of one session'),
            value: settings.focusWorkMinutes,
            options: const [15, 20, 25, 30, 45, 50, 60, 90],
            onChanged: notifier.setFocusWorkMinutes,
          ),
          const Divider(height: 1),
          _durationTile(
            context: context,
            title: tr(context, 'Перерыв', 'Break'),
            subtitle: tr(context, 'Продолжительность отдыха', 'Break duration'),
            value: settings.focusBreakMinutes,
            options: const [5, 10, 15, 20, 25, 30],
            onChanged: notifier.setFocusBreakMinutes,
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, 'Планирование', 'Planning')),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr(context, 'Автоматический перенос задач', 'Automatically carry over tasks')),
            subtitle: Text(
              tr(context, 'Переносить незавершённые задачи на следующий день', 'Move unfinished tasks to the next day'),
            ),
            value: settings.autoCarryTasks,
            onChanged: notifier.setAutoCarryTasks,
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, 'Уведомления', 'Notifications')),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr(context, 'Ежедневное напоминание', 'Daily reminder')),
            subtitle: Text(
              tr(context, 'Напоминать проверить планы и задачи', 'Remind me to review plans and tasks'),
            ),
            value: settings.notificationsEnabled,
            onChanged: (enabled) async {
              final success =
                  await notifier.setNotificationsEnabled(enabled);

              if (!context.mounted || success) return;

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    tr(context, 'Разреши уведомления для Consist в настройках Android.', 'Allow notifications for Consist in Android settings.'),
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.access_time),
            title: Text(tr(context, 'Время напоминания', 'Reminder time')),
            subtitle: Text(
              TimeOfDay(
                hour: settings.notificationHour,
                minute: settings.notificationMinute,
              ).format(context),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: settings.notificationHour,
                  minute: settings.notificationMinute,
                ),
              );

              if (picked == null || !context.mounted) return;

              final success = await notifier.setNotificationTime(
                hour: picked.hour,
                minute: picked.minute,
              );

              if (!context.mounted || success) return;

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    tr(context, 'Не удалось включить напоминание. Проверь разрешения Android.', 'Could not enable reminders. Check Android permissions.'),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 32),
          _sectionTitle(context, tr(context, 'Данные', 'Data')),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.backup_outlined),
            title: Text(tr(context, 'Создать резервную копию', 'Create backup')),
            subtitle: Text(tr(context, 'Сохранить все данные Consist в JSON-файл', 'Save all Consist data to a JSON file')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _createBackup(context, ref),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restore_outlined),
            title: Text(tr(context, 'Восстановить данные', 'Restore data')),
            subtitle: Text(tr(context, 'Загрузить данные из резервной копии', 'Load data from a backup')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _restoreBackup(context, ref),
          ),

          const SizedBox(height: 32),
          Text(
            s.dbReady(AppDatabase.schemaVersion),
            style: TextStyle(
              color: scheme.onSurface.withOpacity(0.55),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createBackup(BuildContext context, WidgetRef ref) async {
    try {
      final path = await BackupService.createBackup(english: !ref.read(settingsProvider).valueOrNull!.lang.startsWith('ru'));

      if (!context.mounted || path == null) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Резервная копия успешно сохранена.', 'Backup saved successfully.')),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Ошибка создания копии: $error', 'Backup creation error: $error')),
        ),
      );
    }
  }

  Future<void> _restoreBackup(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Восстановить данные?', 'Restore data?')),
        content: Text(
          tr(
            context,
            'Текущие данные приложения будут заменены данными из выбранной резервной копии. Перед продолжением убедись, что у тебя есть актуальная резервная копия.',
            'Current app data will be replaced with data from the selected backup. Before continuing, make sure you have a recent backup.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr(context, 'Отмена', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr(context, 'Продолжить', 'Continue')),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      final restored = await BackupService.restoreBackup(english: !ref.read(settingsProvider).valueOrNull!.lang.startsWith('ru'));

      if (!context.mounted || !restored) return;

      ref.invalidate(settingsProvider);
      ref.invalidate(todayProvider);
      ref.invalidate(quickTasksProvider);
      ref.invalidate(sportProvider);
      notifyAppDataChanged();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(context, 'Данные восстановлены. Все разделы обновлены.', 'Data restored. All sections have been refreshed.'),
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr(context, 'Ошибка восстановления: $error', 'Restore error: $error')),
        ),
      );
    }
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }

  Widget _durationTile({
    required BuildContext context,
    required String title,
    required String subtitle,
    required int value,
    required List<int> options,
    required ValueChanged<int> onChanged,
  }) {
    final selectedValue = options.contains(value)
        ? value
        : options.first;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: DropdownButton<int>(
        value: selectedValue,
        underline: const SizedBox.shrink(),
        items: [
          for (final minutes in options)
            DropdownMenuItem(
              value: minutes,
              child: Text(tr(context, '$minutes мин', '$minutes min')),
            ),
        ],
        onChanged: (minutes) {
          if (minutes != null) onChanged(minutes);
        },
      ),
    );
  }
}
