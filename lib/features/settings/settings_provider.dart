import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_repository.dart';

class SettingsState {
  const SettingsState({
    required this.accent,
    required this.theme,
    required this.lang,
    required this.focusWorkMinutes,
    required this.focusBreakMinutes,
    required this.autoCarryTasks,
  });

  final String accent;
  final String theme;
  final String lang;

  final int focusWorkMinutes;
  final int focusBreakMinutes;
  final bool autoCarryTasks;

  SettingsState copyWith({
    String? accent,
    String? theme,
    String? lang,
    int? focusWorkMinutes,
    int? focusBreakMinutes,
    bool? autoCarryTasks,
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

  Future<void> setLang(String value) {
    return _save(
      'lang',
      value,
      (s) => s.copyWith(lang: value),
    );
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
}

final settingsProvider =
    AsyncNotifierProvider<SettingsNotifier, SettingsState>(
  SettingsNotifier.new,
);
