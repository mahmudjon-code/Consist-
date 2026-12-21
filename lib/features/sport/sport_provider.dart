import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data_refresh.dart';
import 'sport_repository.dart';

final sportRepositoryProvider = Provider<SportRepository>(
  (ref) => SportRepository(),
);

final sportProvider =
    AsyncNotifierProvider<SportNotifier, SportData>(
  SportNotifier.new,
);

class SportNotifier extends AsyncNotifier<SportData> {
  SportRepository get _repository =>
      ref.read(sportRepositoryProvider);

  @override
  Future<SportData> build() {
    return _repository.loadSport();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();

    state = await AsyncValue.guard(
      _repository.loadSport,
    );
    notifyAppDataChanged();
  }

  Future<void> addEntry({
    required String exerciseId,
    required double amount,
  }) async {
    await _repository.addEntry(
      exerciseId: exerciseId,
      amount: amount,
    );

    await refresh();
  }

  Future<void> addTimedRecord({
    required String exerciseId,
    required int durationSeconds,
    required int repetitions,
  }) async {
    await _repository.addTimedRecord(
      exerciseId: exerciseId,
      durationSeconds: durationSeconds,
      repetitions: repetitions,
    );
    await refresh();
  }

  Future<void> addExercise({
    required String name,
    required String unit,
  }) async {
    await _repository.addExercise(
      name: name,
      unit: unit,
    );

    await refresh();
  }

  Future<void> deleteExercise(String exerciseId) async {
    await _repository.deleteExercise(exerciseId);

    await refresh();
  }

  /// Undo the latest entry for the selected exercise today.
  Future<void> undoLastEntry(String exerciseId) async {
    await _repository.undoLastEntry(exerciseId);

    await refresh();
  }

  Future<void> deleteEntry(int entryId) async {
    await _repository.deleteEntry(entryId);

    await refresh();
  }
}
