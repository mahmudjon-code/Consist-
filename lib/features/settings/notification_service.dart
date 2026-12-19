import 'dart:convert';
import 'dart:math';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../data/settings_repository.dart';
import 'notification_sound.dart';
import 'notification_sound_bridge.dart';

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static const int _idBase = 1000000;
  static const int _idEnd = 1040000;
  static const int _legacyDailyReminderId = 1001;
  static const int _daysAhead = 30;

  static Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    final String timezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezone));

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
    _initialized = true;
  }

  /// Returns the current Android notification permission state.
  static Future<bool> notificationsAreEnabled() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final enabled = await android?.areNotificationsEnabled();
    return enabled ?? false;
  }

  /// Never requests permission again when Android has already granted it.
  static Future<bool> requestPermission() async {
    await initialize();
    if (await notificationsAreEnabled()) return true;

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    // Read the real OS state after the permission dialog closes. Some plugin
    // or Android combinations may return null from the request method.
    return await android?.areNotificationsEnabled() ?? false;
  }

  static Future<NotificationSoundSelection> _selectedSound() async {
    final values = await SettingsRepository().all();
    final selection = NotificationSoundSelection.fromSettings(
      soundId: values['notification_sound_id'],
      customUri: values['notification_custom_sound_uri'],
    );
    if (selection.isCustom &&
        !await NotificationSoundBridge.canReadCustomAudio(selection.customUri)) {
      return const NotificationSoundSelection();
    }
    return selection;
  }

  static Future<void> _ensureNotificationChannel({
    required NotificationSoundSelection selection,
    required String category,
    required String name,
    required String description,
  }) async {
    await NotificationSoundBridge.ensureNotificationChannel(
      channelId: selection.channelId(category),
      name: name,
      description: description,
      resourceName: selection.resourceName,
      customUri: selection.customUri,
    );
  }

  static AndroidNotificationDetails _androidDetails({
    required NotificationSoundSelection selection,
    required String channelCategory,
    required String channelName,
    required String channelDescription,
    String? body,
    bool onlyAlertOnce = false,
  }) {
    final AndroidNotificationSound sound = selection.isCustom
        ? UriAndroidNotificationSound(selection.customUri)
        : RawResourceAndroidNotificationSound(selection.resourceName);
    return AndroidNotificationDetails(
      selection.channelId(channelCategory),
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.private,
      onlyAlertOnce: onlyAlertOnce,
      playSound: true,
      sound: sound,
      styleInformation: body == null ? null : BigTextStyleInformation(body),
    );
  }

  static Future<void> refreshNotificationSounds({
    required bool english,
  }) async {
    final values = await SettingsRepository().all();
    if (values['notifications_enabled'] != 'true') return;

    await scheduleSmartReminders(english: english);

    var protectionNames = <String>[];
    try {
      final decoded = jsonDecode(
        values['notification_streak_protection_names'] ?? '[]',
      );
      if (decoded is List) {
        protectionNames = decoded.whereType<String>().toList();
      }
    } catch (_) {
      protectionNames = <String>[];
    }

    await scheduleHabitStreakReminders(
      habitNames: const [],
      pendingTodayNames: const [],
      protectionEndingNames: protectionNames,
      english: english,
    );
  }

  static Future<bool> showTestNotification({required bool english}) async {
    await initialize();
    if (!await notificationsAreEnabled()) return false;
    final selection = await _selectedSound();
    await _ensureNotificationChannel(
      selection: selection,
      category: 'reminders',
      name: 'Consist reminders',
      description: 'Personal reminders from Consist',
    );
    final body = english
        ? 'Consist notifications are working correctly.'
        : 'Уведомления Consist работают корректно.';
    await _plugin.show(
      2099999,
      english ? 'Consist notification test' : 'Проверка уведомлений Consist',
      body,
      NotificationDetails(
        android: _androidDetails(
          selection: selection,
          channelCategory: 'reminders',
          channelName: 'Consist reminders',
          channelDescription: 'Personal reminders from Consist',
          body: body,
        ),
      ),
    );
    return true;
  }

  /// Schedules three daily reminders and an optional fourth one.
  /// Times and wording are varied deterministically for each calendar day,
  /// so reopening the app does not keep moving already scheduled reminders.
  static Future<void> scheduleSmartReminders({
    required bool english,
  }) async {
    await initialize();
    if (!await notificationsAreEnabled()) return;
    final selection = await _selectedSound();
    await _ensureNotificationChannel(
      selection: selection,
      category: 'reminders',
      name: 'Consist reminders',
      description: 'Personal reminders from Consist',
    );

    final pending = await _plugin.pendingNotificationRequests();
    for (final item in pending) {
      if (item.id == _legacyDailyReminderId ||
          (item.id >= _idBase && item.id < _idEnd)) {
        await _plugin.cancel(item.id);
      }
    }

    final now = tz.TZDateTime.now(tz.local);
    for (var offset = 0; offset < _daysAhead; offset++) {
      final date = DateTime(now.year, now.month, now.day)
          .add(Duration(days: offset));
      final seed = date.year * 10000 + date.month * 100 + date.day;
      final random = Random(seed);
      final dayIndex = date.millisecondsSinceEpoch ~/ 86400000;

      // Two reminders are guaranteed every day. On most days a third
      // afternoon check-in is added; no fourth reminder is scheduled.
      final windows = <(int, int, int)>[
        (8, 30, 120),   // morning: 08:30–10:29
        (12, 30, 150),  // afternoon: 12:30–14:59
        (17, 30, 180),  // evening: 17:30–20:29
      ];
      if (random.nextInt(100) >= 65) {
        windows.removeAt(1);
      }

      for (var slot = 0; slot < windows.length; slot++) {
        final (startHour, startMinute, spanMinutes) = windows[slot];
        final minuteOfDay = startHour * 60 +
            startMinute +
            random.nextInt(spanMinutes);
        final hour = minuteOfDay ~/ 60;
        final minute = minuteOfDay % 60;
        final scheduled = tz.TZDateTime(
          tz.local,
          date.year,
          date.month,
          date.day,
          hour,
          minute,
        );

        if (!scheduled.isAfter(now)) continue;

        final message = _message(english, slot, dayIndex);
        final details = NotificationDetails(
          android: _androidDetails(
            selection: selection,
            channelCategory: 'reminders',
            channelName: 'Consist reminders',
            channelDescription: 'Personal reminders from Consist',
            body: message.$2,
            onlyAlertOnce: true,
          ),
        );

        final id = _idBase + ((dayIndex % 10000) * 4) + slot;

        await _plugin.zonedSchedule(
          id,
          message.$1,
          message.$2,
          scheduled,
          details,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }

  static (String, String) _message(
    bool english,
    int slot,
    int dayIndex,
  ) {
    const morningRu = [
      ('Новый день — новый шаг', 'Выбери одну важную задачу и начни с небольшого действия.'),
      ('Начни спокойно', 'Проверь свой план и двигайся в удобном темпе.'),
      ('Время задать направление', 'Какой один результат сегодня будет для тебя важнее всего?'),
      ('Небольшой старт', 'Даже короткая сосредоточенная работа помогает продвинуться.'),
    ];
    const afternoonRu = [
      ('Короткая проверка', 'Посмотри, что уже получилось сделать, и выбери следующий шаг.'),
      ('Пауза и перезапуск', 'Немного отвлекись, затем вернись к одной приоритетной задаче.'),
      ('Продолжай свой план', 'Не обязательно сделать всё сразу. Важна последовательность.'),
      ('Как идёт день?', 'Отметь выполненное и спокойно скорректируй оставшиеся планы.'),
    ];
    const eveningRu = [
      ('Подведи итоги', 'Запиши небольшой результат дня и подготовь план на завтра.'),
      ('Время завершать дела', 'Сохрани прогресс и оставь себе достаточно времени для отдыха.'),
      ('Один вывод за сегодня', 'Что сегодня получилось лучше, чем вчера? Зафиксируй это.'),
      ('Подготовь лёгкий старт', 'Выбери первую задачу на завтра, чтобы утром было проще начать.'),
    ];
    const extraRu = [
      ('Не забудь о балансе', 'Проверь, осталось ли время на отдых и восстановление.'),
      ('Маленький шаг тоже важен', 'Если есть силы, удели несколько минут важному делу.'),
      ('Проверь свой прогресс', 'Посмотри на выполненное сегодня — и наметь следующий шаг.'),
    ];

    const morningEn = [
      ('A fresh start', 'Choose one important task and begin with a small step.'),
      ('Start calmly', 'Review your plan and move at a comfortable pace.'),
      ('Set your direction', 'What is the one result that matters most today?'),
      ('Make a small start', 'A short, focused session can move you forward.'),
    ];
    const afternoonEn = [
      ('Quick check-in', 'Notice what you have done and choose your next step.'),
      ('Pause and reset', 'Take a short break, then return to one priority.'),
      ('Keep your plan moving', 'You do not have to do everything at once. Consistency matters.'),
      ('How is your day going?', 'Mark what is done and calmly adjust the rest of your plan.'),
    ];
    const eveningEn = [
      ('Review your day', 'Record one small win and prepare a simple plan for tomorrow.'),
      ('Time to wind down', 'Save your progress and leave enough time to rest.'),
      ('One thing you learned', 'What went better today than yesterday? Make a note of it.'),
      ('Make tomorrow easier', 'Choose your first task for tomorrow before you finish today.'),
    ];
    const extraEn = [
      ('Remember your balance', 'Check that you have left time for rest and recovery.'),
      ('Small steps count', 'If you have the energy, spend a few minutes on something important.'),
      ('Check your progress', 'Notice what you completed today and choose your next step.'),
    ];

    final pool = english
        ? (slot == 0
            ? morningEn
            : slot == 1
                ? afternoonEn
                : slot == 2
                    ? eveningEn
                    : extraEn)
        : (slot == 0
            ? morningRu
            : slot == 1
                ? afternoonRu
                : slot == 2
                    ? eveningRu
                    : extraRu);
    return pool[(dayIndex + slot * 2) % pool.length];
  }

  static const int _streakReminderIdBase = 2000000;

  /// Sends targeted alerts only when a habit streak is using its two-day grace.
  /// The next-morning alert is refreshed/cancelled when the user checks in.
  static Future<void> scheduleHabitStreakReminders({
    required List<String> habitNames,
    required List<String> pendingTodayNames,
    required List<String> protectionEndingNames,
    required bool english,
  }) async {
    await initialize();
    if (!await notificationsAreEnabled()) return;
    await _plugin.cancel(_streakReminderIdBase);
    await _plugin.cancel(_streakReminderIdBase + 1);
    await SettingsRepository().set(
      'notification_streak_protection_names',
      jsonEncode(protectionEndingNames),
    );
    if (protectionEndingNames.isEmpty) return;
    final selection = await _selectedSound();
    await _ensureNotificationChannel(
      selection: selection,
      category: 'streaks',
      name: 'Habit streak reminders',
      description: 'Reminders when habit streak protection is expiring',
    );

    final now = tz.TZDateTime.now(tz.local);
    final names = protectionEndingNames.take(2).join(', ');
    final extra = protectionEndingNames.length > 2
        ? (english ? ' and ${protectionEndingNames.length - 2} more' : ' и ещё ${protectionEndingNames.length - 2}')
        : '';
    final alerts = [
      (
        tz.TZDateTime(tz.local, now.year, now.month, now.day, 19, 30),
        english ? 'Last day to protect your streak' : 'Последний день защиты серии',
        english
            ? 'Complete these habits today to keep your streak: $names$extra.'
            : 'Отметь сегодня эти привычки, чтобы сохранить серию: $names$extra.',
      ),
      (
        tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, 8, 30),
        english ? 'Your streak protection has ended' : 'Защита серии закончилась',
        english
            ? 'Check your habits and start building your streak again today.'
            : 'Проверь привычки и начни восстанавливать серию сегодня.',
      ),
    ];

    for (var i = 0; i < alerts.length; i++) {
      final (date, title, body) = alerts[i];
      if (!date.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        _streakReminderIdBase + i,
        title,
        body,
        date,
        NotificationDetails(
          android: _androidDetails(
            selection: selection,
            channelCategory: 'streaks',
            channelName: 'Habit streak reminders',
            channelDescription: 'Reminders when habit streak protection is expiring',
            body: body,
          ),
        ),
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static Future<void> cancelDailyReminder() async {
    await initialize();
    await _plugin.cancel(_streakReminderIdBase);
    await _plugin.cancel(_streakReminderIdBase + 1);
    final pending = await _plugin.pendingNotificationRequests();
    for (final item in pending) {
      if (item.id == _legacyDailyReminderId ||
          (item.id >= _idBase && item.id < _idEnd)) {
        await _plugin.cancel(item.id);
      }
    }
  }
}
