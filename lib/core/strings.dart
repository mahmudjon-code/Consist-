import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/settings/settings_provider.dart';

/// Minimal Russian/English strings. Extended phase by phase.
class Str {
  const Str(this.ru);
  final bool ru;

  String get today => ru ? 'Сегодня' : 'Today';
  String get habits => ru ? 'Привычки' : 'Habits';
  String get sport => ru ? 'Спорт' : 'Sport';
  String get growth => ru ? 'Рост' : 'Growth';
  String get profile => ru ? 'Профиль' : 'Profile';
  String get settings => ru ? 'Настройки' : 'Settings';
  String get accent => ru ? 'Цвет акцента' : 'Accent color';
  String get theme => ru ? 'Тема' : 'Theme';
  String get themeDark => ru ? 'Тёмная' : 'Dark';
  String get themeLight => ru ? 'Светлая' : 'Light';
  String get themeAuto => ru ? 'Авто' : 'Auto';
  String get language => ru ? 'Язык' : 'Language';
  String get comingSoon => ru
      ? 'Этот раздел появится в одной из следующих фаз.'
      : 'This section arrives in a later phase.';
  String dbReady(int version) =>
      ru ? 'База данных готова (версия схемы $version)' : 'Database ready (schema version $version)';
}

final stringsProvider = Provider<Str>((ref) {
  final lang = ref.watch(settingsProvider).valueOrNull?.lang ?? 'ru';
  return Str(lang != 'en');
});

/// Returns the localized UI string for the currently selected app language.
String tr(BuildContext context, String russian, String english) {
  final container = ProviderScope.containerOf(context, listen: false);
  return container.read(stringsProvider).ru ? russian : english;
}

String categoryLabel(BuildContext context, int index) {
  const ru = ['Без категории', 'Учёба', 'Спорт', 'Работа', 'Здоровье', 'Другое'];
  const en = ['Uncategorized', 'Study', 'Sport', 'Work', 'Health', 'Other'];
  final list = ProviderScope.containerOf(context, listen: false).read(stringsProvider).ru ? ru : en;
  return list[index.clamp(0, list.length - 1)];
}

String difficultyLabel(BuildContext context, int index) {
  const ru = ['Лёгкая', 'Обычная', 'Сложная', 'Очень сложная'];
  const en = ['Easy', 'Normal', 'Hard', 'Very hard'];
  final list = ProviderScope.containerOf(context, listen: false).read(stringsProvider).ru ? ru : en;
  return list[index.clamp(0, list.length - 1)];
}
