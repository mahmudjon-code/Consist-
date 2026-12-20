
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data_refresh.dart';
import 'today_repository.dart';

final todayRepositoryProvider =
    Provider<TodayRepository>((ref) => TodayRepository());

final todayProvider =
    AsyncNotifierProvider<TodayNotifier, TodayData>(
  TodayNotifier.new,
);

class TodayNotifier extends AsyncNotifier<TodayData> {
  TodayRepository get _repository =>
      ref.read(todayRepositoryProvider);

  @override
  Future<TodayData> build() {
    return _repository.loadToday();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.loadToday);
    notifyAppDataChanged();
  }

  Future<void> addTask({
    required String title,
    required int difficulty,
    required int category,
    required int minutes,
    bool repeatDaily = false,
  }) async {
    await _repository.addTask(
      title: title,
      difficulty: difficulty,
      category: category,
      minutes: minutes,
      repeatDaily: repeatDaily,
    );

    await refresh();
  }

  Future<List<Map<String, Object?>>> loadDailyTemplates() {
    return _repository.loadDailyTemplates();
  }

  Future<void> setDailyTemplateEnabled(String id, bool enabled) async {
    await _repository.setDailyTemplateEnabled(id, enabled);
    await refresh();
  }

  Future<void> moveTaskToTomorrow(String id) async {
    await _repository.moveTaskToTomorrow(id);
    await refresh();
  }

  Future<void> addFocusSeconds(
    String taskId,
    int seconds,
  ) async {
    await _repository.addFocusSeconds(taskId, seconds);
    await refresh();
  }

  Future<void> toggleTask(TodayTask task) async {
    await _repository.toggleTask(task);
    await refresh();
  }

  Future<void> completeTask(String taskId) async {
    await _repository.completeTask(taskId);
    await refresh();
  }

  Future<void> deleteTask(String id) async {
    await _repository.deleteTask(id);
    await refresh();
  }

  Future<void> cycleDifficulty(TodayTask task) async {
    await _repository.cycleDifficulty(task);
    await refresh();
  }

  Future<void> togglePriority(TodayTask task) async {
    await _repository.togglePriority(task);
    await refresh();
  }

  Future<void> saveBedtimeForTomorrow(String bedtime) async {
    await _repository.saveBedtimeForTomorrow(bedtime);
    await refresh();
  }

  Future<void> saveWakeTime(String wakeTime) async {
    await _repository.saveWakeTime(wakeTime);
    await refresh();
  }

  Future<void> saveWrapUp({
    required int? mood,
    required int? energy,
    required String note,
  }) async {
    await _repository.saveWrapUp(
      mood: mood,
      energy: energy,
      note: note,
    );

    await refresh();
  }

  Future<void> toggleSkip() async {
    await _repository.toggleSkip();
    await refresh();
  }
}
