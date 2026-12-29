
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_repository.dart';
import 'notification_service.dart';
import 'notification_sound.dart';

class SettingsState {
  const SettingsState({
    required this.accent,
    required this.theme,
    required this.lang,
    required this.focusWorkMinutes,
    required this.focusBreakMinutes,
    required this.autoCarryTasks,
    required this.notificationsEnabled,
    required this.notificationHour,
    required this.notificationMinute,
    required this.focusSound,
    required this.focusCustomSoundUri,
    required this.notificationSoundId,
    required this.notificationCustomSoundUri,
  });

  final String accent;
  final String theme;
  final String lang;

  final int focusWorkMinutes;
  final int focusBreakMinutes;
  final bool autoCarryTasks;

  final bool notificationsEnabled;
  final int notificationHour;
  final int notificationMinute;
  final String focusSound;
  final String focusCustomSoundUri;
  final String notificationSoundId;
  final String notificationCustomSoundUri;

  SettingsState copyWith({
    String? accent,
    String? theme,
    String? lang,
    int? focusWorkMinutes,
    int? focusBreakMinutes,
    bool? autoCarryTasks,
    bool? notificationsEnabled,
    int? notificationHour,
    int? notificationMinute,
    String? focusSound,
    String? focusCustomSoundUri,
    String? notificationSoundId,
    String? notificationCustomSoundUri,
  }) {
    return SettingsState(
      accent: accent ?? this.accent,
      theme: theme ?? this.theme,
      lang: lang ?? this.lang,
      focusWorkMinutes:
          focusWorkMinutes ?? this.focusWorkMinutes,
      focusBreakMinutes:
          focusBreakMinutes ?? this.focusBreakMinutes,
      autoCarryTasks: autoCarryTasks ?? this.autoCarryTasks,
      notificationsEnabled:
          notificationsEnabled ?? this.notificationsEnabled,
      notificationHour:
          notificationHour ?? this.notificationHour,
      notificationMinute:
          notificationMinute ?? this.notificationMinute,
      focusSound: focusSound ?? this.focusSound,
      focusCustomSoundUri: focusCustomSoundUri ?? this.focusCustomSoundUri,
      notificationSoundId: notificationSoundId ?? this.notificationSoundId,
      notificationCustomSoundUri:
          notificationCustomSoundUri ?? this.notificationCustomSoundUri,
    );
  }
}

class SettingsNotifier extends AsyncNotifier<SettingsState> {
  final _repo = SettingsRepository();

  @override
  Future<SettingsState> build() async {
    final m = await _repo.all();

    return SettingsState(
      accent: m['accent'] ?? 'violet',
      theme: m['theme'] ?? 'dark',
      lang: m['lang'] ?? 'ru',
      focusWorkMinutes:
          _readInt(m['focus_work_minutes'], 25, 1, 180),
      focusBreakMinutes:
          _readInt(m['focus_break_minutes'], 5, 1, 60),
      autoCarryTasks: m['auto_carry_tasks'] == 'true',
      notificationsEnabled:
          m['notifications_enabled'] == 'true',
      notificationHour:
          _readInt(m['notification_hour'], 8, 0, 23),
      notificationMinute:
          _readInt(m['notification_minute'], 0, 0, 59),
      focusSound: m['focus_sound'] ?? 'alarm',
      focusCustomSoundUri: m['focus_custom_sound_uri'] ?? '',
      notificationSoundId: m['notification_sound_id'] ?? 'calm',
      notificationCustomSoundUri: m['notification_custom_sound_uri'] ?? '',
    );
  }

  int _readInt(
    String? value,
    int fallback,
    int min,
    int max,
  ) {
    final parsed = int.tryParse(value ?? '');

    if (parsed == null) return fallback;
    return parsed.clamp(min, max);
  }

  Future<void> _save(
    String key,
    String value,
    SettingsState Function(SettingsState) change,
  ) async {
    await _repo.set(key, value);

    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(change(current));
    }
  }

  Future<void> setAccent(String value) {
    return _save(
      'accent',
      value,
      (s) => s.copyWith(accent: value),
    );
  }

  Future<void> setTheme(String value) {
    return _save(
      'theme',
      value,
      (s) => s.copyWith(theme: value),
    );
  }

  Future<void> setLang(String value) async {
    if (value != 'ru' && value != 'en') {
      throw ArgumentError.value(value, 'value', 'Unsupported language.');
    }

    final previous = state.valueOrNull ?? await future;

    // Update the UI immediately; persist the preference independently from
    // notification refresh so an audio scheduling issue cannot block locale
    // changes across the app.
    state = AsyncData(previous.copyWith(lang: value));
    try {
      await _repo.set('lang', value);
    } catch (_) {
      state = AsyncData(previous);
      rethrow;
    }

    if (previous.notificationsEnabled) {
      try {
        await NotificationService.refreshNotificationSounds(
          english: value == 'en',
        );
      } catch (_) {
        // Language selection must remain successful even if notification
        // channels cannot be refreshed on this device.
      }
    }
  }

  Future<void> setFocusSound(String sound) {
    return _save(
      'focus_sound',
      sound,
      (s) => s.copyWith(focusSound: sound),
    );
  }

  Future<void> setFocusCustomSoundUri(String uri) {
    return _save(
      'focus_custom_sound_uri',
      uri,
      (s) => s.copyWith(focusCustomSoundUri: uri),
    );
  }

  Future<void> setNotificationSoundSelection({
    required String soundId,
    required String customUri,
  }) async {
    final current = state.valueOrNull ?? await future;
    final selection = NotificationSoundSelection.fromSettings(
      soundId: soundId,
      customUri: customUri,
    );
    await _repo.set('notification_sound_id', selection.soundId);
    await _repo.set(
      'notification_custom_sound_uri',
      selection.isCustom ? selection.customUri : '',
    );
    state = AsyncData(
      current.copyWith(
        notificationSoundId: selection.soundId,
        notificationCustomSoundUri: selection.isCustom ? selection.customUri : '',
      ),
    );
    if (current.notificationsEnabled) {
      await NotificationService.refreshNotificationSounds(
        english: current.lang == 'en',
      );
    }
  }

  Future<void> setFocusWorkMinutes(int minutes) {
    final value = minutes.clamp(1, 180);

    return _save(
      'focus_work_minutes',
      value.toString(),
      (s) => s.copyWith(focusWorkMinutes: value),
    );
  }

  Future<void> setFocusBreakMinutes(int minutes) {
    final value = minutes.clamp(1, 60);

    return _save(
      'focus_break_minutes',
      value.toString(),
      (s) => s.copyWith(focusBreakMinutes: value),
    );
  }

  Future<void> setAutoCarryTasks(bool enabled) {
    return _save(
      'auto_carry_tasks',
      enabled.toString(),
      (s) => s.copyWith(autoCarryTasks: enabled),
    );
  }

  Future<bool> setNotificationsEnabled(bool enabled) async {
    if (enabled) {
      // The first consent dialog can run before this AsyncNotifier has
      // finished loading preferences. Await its initial value instead of
      // silently failing and permanently consuming the one-time prompt.
      final current = state.valueOrNull ?? await future;

      final permissionGranted =
          await NotificationService.requestPermission();
      if (!permissionGranted) return false;

      await _save(
        'notifications_enabled',
        'true',
        (s) => s.copyWith(notificationsEnabled: true),
      );
      await NotificationService.refreshNotificationSounds(
        english: current.lang == 'en',
      );

      return true;
    }

    await NotificationService.cancelDailyReminder();

    await _save(
      'notifications_enabled',
      'false',
      (s) => s.copyWith(notificationsEnabled: false),
    );

    return true;
  }

  Future<bool> setNotificationTime({
    required int hour,
    required int minute,
  }) async {
    final safeHour = hour.clamp(0, 23);
    final safeMinute = minute.clamp(0, 59);

    await _repo.set('notification_hour', safeHour.toString());
    await _repo.set('notification_minute', safeMinute.toString());

    final current = state.valueOrNull;

    if (current != null) {
      state = AsyncData(
        current.copyWith(
          notificationHour: safeHour,
          notificationMinute: safeMinute,
        ),
      );

      if (current.notificationsEnabled) {
        await NotificationService.scheduleSmartReminders(
          english: current.lang == 'en',
        );

      }
    }

    return true;
  }
}

final settingsProvider =
    AsyncNotifierProvider<SettingsNotifier, SettingsState>(
  SettingsNotifier.new,
);
