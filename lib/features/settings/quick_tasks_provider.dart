
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'quick_tasks_repository.dart';

final quickTasksRepositoryProvider =
    Provider<QuickTasksRepository>(
  (ref) => QuickTasksRepository(),
);

final quickTasksProvider =
    AsyncNotifierProvider<QuickTasksNotifier, List<QuickTask>>(
  QuickTasksNotifier.new,
);

class QuickTasksNotifier extends AsyncNotifier<List<QuickTask>> {
  QuickTasksRepository get _repository =>
      ref.read(quickTasksRepositoryProvider);

  @override
  Future<List<QuickTask>> build() {
    return _repository.loadAll();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_repository.loadAll);
  }

  Future<void> add({
    required String title,
    required int category,
    required int difficulty,
    required int minutes,
  }) async {
    await _repository.add(
      title: title,
      category: category,
      difficulty: difficulty,
      minutes: minutes,
    );

    await refresh();
  }

  Future<void> updateTask({
    required String id,
    required String title,
    required int category,
    required int difficulty,
    required int minutes,
  }) async {
    await _repository.update(
      id: id,
      title: title,
      category: category,
      difficulty: difficulty,
      minutes: minutes,
    );

    await refresh();
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    await refresh();
  }

  Future<void> reorder(List<QuickTask> tasks) async {
    await _repository.reorder(tasks);
    await refresh();
  }
}
