import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/settings_repository.dart';

class SettingsState {
  const SettingsState({required this.accent, required this.theme, required this.lang});
  final String accent;
  final String theme; // dark | light | auto
  final String lang; // ru | en

  SettingsState copyWith({String? accent, String? theme, String? lang}) => SettingsState(
        accent: accent ?? this.accent,
        theme: theme ?? this.theme,
        lang: lang ?? this.lang,
      );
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
    );
  }

  Future<void> _save(String key, String value, SettingsState Function(SettingsState) change) async {
    await _repo.set(key, value);
    final cur = state.valueOrNull;
    if (cur != null) state = AsyncData(change(cur));
  }

  Future<void> setAccent(String v) => _save('accent', v, (s) => s.copyWith(accent: v));
  Future<void> setTheme(String v) => _save('theme', v, (s) => s.copyWith(theme: v));
  Future<void> setLang(String v) => _save('lang', v, (s) => s.copyWith(lang: v));
}

final settingsProvider =
    AsyncNotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);
