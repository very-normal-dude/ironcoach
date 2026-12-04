import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/active_workout_session.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/local_active_workout_repository.dart';
import '../../auth/application/auth_provider.dart';

final activeWorkoutSessionProvider =
    NotifierProvider<ActiveWorkoutSessionNotifier, ActiveWorkoutSession?>(
      ActiveWorkoutSessionNotifier.new,
    );

/// Reactive, persisted in-progress workout session controller supporting
/// pause/resume timing, set completion tracking, and in-session editing.
class ActiveWorkoutSessionNotifier extends Notifier<ActiveWorkoutSession?> {
  String? _loadedScope;
  int _idSeed = 0;

  @override
  ActiveWorkoutSession? build() {
    final email = ref.watch(authProvider.select((s) => s.user?.email));
    _loadedScope = email;
    if (email == null) {
      return null;
    }

    final repo = ref.watch(localActiveWorkoutRepositoryProvider);
    final sync = repo.loadSync(userScope: email);
    if (sync != null) {
      return sync;
    }

    Future<void>.microtask(() => _hydrate(email));
    return null;
  }

  String _nextId(String prefix) {
    _idSeed++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idSeed';
  }

  Future<void> _hydrate(String scope) async {
    final loaded = await ref
        .read(localActiveWorkoutRepositoryProvider)
        .loadSession(userScope: scope);
    if (_loadedScope != scope) return;
    if (state == null && loaded != null) {
      state = loaded;
    }
  }

  Future<void> _persist(ActiveWorkoutSession next) async {
    final scope = _loadedScope;
    state = next;
    await ref
        .read(localActiveWorkoutRepositoryProvider)
        .saveSession(next, userScope: scope);
  }

  Future<void> startNewSession({
    required String dateIso,
    String notes = '',
    List<ActiveExerciseBlock> exercises = const <ActiveExerciseBlock>[],
    bool autoStart = false,
  }) async {
    final session = ActiveWorkoutSession.startNew(
      dateIso: dateIso,
      notes: notes,
      exercises: exercises,
      autoStart: autoStart,
    );
    await _persist(session);
  }

  Future<void> pauseSession() async {
    final current = state;
    if (current == null || !current.isRunning) return;
    await _persist(current.pauseAt(DateTime.now().toUtc()));
  }

  Future<void> resumeSession() async {
    final current = state;
    if (current == null || current.isRunning) return;
    await _persist(current.resumeAt(DateTime.now().toUtc()));
  }

  Future<void> startIfIdle() async {
    final current = state;
    if (current == null || !current.isIdle) return;
    await _persist(current.resumeAt(DateTime.now().toUtc()));
  }

  Future<void> setDate(String dateIso) async {
    final current = state;
    if (current == null || current.dateIso == dateIso) return;
    await _persist(current.copyWith(dateIso: dateIso));
  }

  Future<void> setNotes(String notes) async {
    final current = state;
    if (current == null || current.notes == notes) return;
    await _persist(current.copyWith(notes: notes));
  }

  Future<void> replaceSessionExercises(
    List<ActiveExerciseBlock> exercises,
  ) async {
    final current = state;
    if (current == null) return;
    await _persist(
      current.copyWith(
        exercises: List<ActiveExerciseBlock>.unmodifiable(exercises),
      ),
    );
  }

  /// Creates an [ActiveExerciseBlock] for [exercise] with either supplied sets
  /// or one blank pending set.
  ActiveExerciseBlock createBlock(
    Exercise exercise, {
    List<ActiveSetEntry>? sets,
  }) {
    return ActiveExerciseBlock(
      blockId: _nextId('blk'),
      exercise: exercise,
      sets: List<ActiveSetEntry>.unmodifiable(
        sets ?? <ActiveSetEntry>[ActiveSetEntry(id: _nextId('set'))],
      ),
    );
  }

  ActiveSetEntry createSet({
    double? plannedWeightKg,
    int? plannedReps,
    double? recordedWeightKg,
    int? recordedReps,
    bool isCompleted = false,
  }) {
    return ActiveSetEntry(
      id: _nextId('set'),
      plannedWeightKg: plannedWeightKg,
      plannedReps: plannedReps,
      recordedWeightKg: recordedWeightKg,
      recordedReps: recordedReps,
      isCompleted: isCompleted,
      completedAtUtc: isCompleted ? DateTime.now().toUtc() : null,
    );
  }

  Future<ActiveExerciseBlock> addExercise(
    Exercise exercise, {
    List<ActiveSetEntry>? sets,
  }) async {
    final current = state;
    final block = createBlock(exercise, sets: sets);
    if (current == null) {
      final now = DateTime.now();
      final iso =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      await startNewSession(dateIso: iso, exercises: [block]);
      return block;
    }
    await _persist(
      current.copyWith(
        exercises: <ActiveExerciseBlock>[...current.exercises, block],
      ),
    );
    return block;
  }

  Future<void> removeExercise(String blockId) async {
    final current = state;
    if (current == null) return;
    await _persist(
      current.copyWith(
        exercises: current.exercises
            .where((b) => b.blockId != blockId)
            .toList(growable: false),
      ),
    );
  }

  Future<void> replaceExercise(
    String blockId,
    Exercise replacement, {
    required bool keepProgress,
  }) async {
    final current = state;
    if (current == null) return;
    final nextExercises = current.exercises
        .map((block) {
          if (block.blockId != blockId) return block;
          if (keepProgress) {
            return block.copyWith(exercise: replacement);
          }
          return block.copyWith(
            exercise: replacement,
            sets: <ActiveSetEntry>[createSet()],
          );
        })
        .toList(growable: false);
    await _persist(current.copyWith(exercises: nextExercises));
  }

  Future<void> addSet(String blockId) async {
    final current = state;
    if (current == null) return;
    final nextExercises = current.exercises
        .map((block) {
          if (block.blockId != blockId) return block;
          final prev = block.sets.isNotEmpty ? block.sets.last : null;
          final added = createSet(
            plannedWeightKg: prev?.plannedWeightKg,
            plannedReps: prev?.plannedReps,
            recordedWeightKg: prev?.recordedWeightKg,
            recordedReps: prev?.recordedReps,
          );
          return block.copyWith(sets: <ActiveSetEntry>[...block.sets, added]);
        })
        .toList(growable: false);
    await _persist(current.copyWith(exercises: nextExercises));
  }

  Future<void> removeSet(String blockId, int setIndex) async {
    final current = state;
    if (current == null) return;
    final nextExercises = current.exercises
        .map((block) {
          if (block.blockId != blockId) return block;
          if (block.sets.length <= 1 ||
              setIndex < 0 ||
              setIndex >= block.sets.length) {
            return block;
          }
          final updated = List<ActiveSetEntry>.from(block.sets)
            ..removeAt(setIndex);
          return block.copyWith(
            sets: List<ActiveSetEntry>.unmodifiable(updated),
          );
        })
        .toList(growable: false);
    await _persist(current.copyWith(exercises: nextExercises));
  }

  Future<void> updateSet(
    String blockId,
    int setIndex,
    ActiveSetEntry Function(ActiveSetEntry current) transform,
  ) async {
    final current = state;
    if (current == null) return;
    final nextExercises = current.exercises
        .map((block) {
          if (block.blockId != blockId) return block;
          if (setIndex < 0 || setIndex >= block.sets.length) return block;
          final updated = List<ActiveSetEntry>.from(block.sets);
          updated[setIndex] = transform(updated[setIndex]);
          return block.copyWith(
            sets: List<ActiveSetEntry>.unmodifiable(updated),
          );
        })
        .toList(growable: false);
    await _persist(current.copyWith(exercises: nextExercises));
  }

  Future<void> applyLastSession(
    String blockId,
    List<LastSessionSet> lastSets, {
    required bool preserveCompleted,
  }) async {
    final current = state;
    if (current == null || lastSets.isEmpty) return;

    final nextExercises = current.exercises
        .map((block) {
          if (block.blockId != blockId) return block;
          final completed = preserveCompleted
              ? block.sets.where((s) => s.isCompleted).toList(growable: false)
              : const <ActiveSetEntry>[];

          final newSets = <ActiveSetEntry>[...completed];
          for (var i = completed.length; i < lastSets.length; i++) {
            final s = lastSets[i];
            newSets.add(
              createSet(
                plannedWeightKg: s.weightKg,
                plannedReps: s.reps,
                recordedWeightKg: s.weightKg,
                recordedReps: s.reps,
              ),
            );
          }
          if (newSets.isEmpty) {
            for (final s in lastSets) {
              newSets.add(
                createSet(
                  plannedWeightKg: s.weightKg,
                  plannedReps: s.reps,
                  recordedWeightKg: s.weightKg,
                  recordedReps: s.reps,
                ),
              );
            }
          }
          return block.copyWith(
            sets: List<ActiveSetEntry>.unmodifiable(newSets),
          );
        })
        .toList(growable: false);

    await _persist(current.copyWith(exercises: nextExercises));
  }

  Future<void> clearSession() async {
    final scope = _loadedScope;
    state = null;
    await ref
        .read(localActiveWorkoutRepositoryProvider)
        .clearSession(userScope: scope);
  }
}
