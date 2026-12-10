import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/stats.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/exercise_repository.dart';
import '../../../data/repositories/guest_catalog_data.dart';
import '../../../data/repositories/workout_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_dashboard_provider.dart';
import '../../home/application/home_plan_provider.dart';
import '../../progress/application/progress_providers.dart';

/// Lightweight cache of both localized names per exercise ID.
///
/// Seeded automatically when exercises are loaded in the library or picker,
/// and lazily fetches `GET /exercises/{id}` for workout history items.
class ExerciseNameCacheNotifier extends Notifier<Map<int, ExerciseNames>> {
  final Set<int> _attemptedIds = <int>{};

  @override
  Map<int, ExerciseNames> build() => const {};

  void seedExercises(Iterable<Exercise> exercises) {
    final updates = <int, ExerciseNames>{};
    for (final exercise in exercises) {
      final names = (
        name: exercise.name,
        nameAr: exercise.nameAr ?? state[exercise.id]?.nameAr,
      );
      if (state[exercise.id] != names) {
        updates[exercise.id] = names;
      }
      _attemptedIds.add(exercise.id);
    }
    if (updates.isNotEmpty) {
      state = {...state, ...updates};
    }
  }

  void seedDetail(ExerciseDetail detail) {
    _attemptedIds.add(detail.id);
    final names = (
      name: detail.name,
      nameAr: detail.nameAr ?? state[detail.id]?.nameAr,
    );
    if (state[detail.id] != names) {
      state = {...state, detail.id: names};
    }
  }

  Future<void> ensureNames(Iterable<int> exerciseIds) async {
    final missing = exerciseIds
        .where((id) => !state.containsKey(id) && !_attemptedIds.contains(id))
        .toSet();
    if (missing.isEmpty) return;

    _attemptedIds.addAll(missing);
    final repo = ref.read(exerciseRepositoryProvider);
    final resolved = <int, ExerciseNames>{};

    await Future.wait(
      missing.map((id) async {
        try {
          final detail = await repo.getExercise(id);
          resolved[id] = (
            name: detail.name,
            nameAr: detail.nameAr ?? state[id]?.nameAr,
          );
        } catch (_) {
          // Keep graceful fallback when an individual lookup fails.
        }
      }),
    );

    if (resolved.isNotEmpty) {
      state = {...state, ...resolved};
    }
  }
}

final exerciseNameCacheProvider =
    NotifierProvider<ExerciseNameCacheNotifier, Map<int, ExerciseNames>>(
      ExerciseNameCacheNotifier.new,
    );

/// Workout history state powered by `GET /workouts` and `DELETE /workouts/{id}`.
class WorkoutHistoryNotifier extends AsyncNotifier<List<Workout>> {
  @override
  Future<List<Workout>> build() async {
    final userId = ref.watch(authProvider.select((s) => s.user?.id));
    if (userId == null) {
      return const <Workout>[];
    }
    return _fetchWorkouts();
  }

  Future<List<Workout>> _fetchWorkouts() async {
    final repo = ref.read(workoutRepositoryProvider);
    final workouts = await repo.listWorkouts(limit: 30);
    final exerciseIds = <int>{
      for (final workout in workouts)
        for (final set in workout.sets) set.exerciseId,
    };
    if (exerciseIds.isNotEmpty) {
      Future<void>.microtask(() {
        ref.read(exerciseNameCacheProvider.notifier).ensureNames(exerciseIds);
      });
    }
    return workouts;
  }

  Future<void> refresh() async {
    state = const AsyncLoading<List<Workout>>();
    state = await AsyncValue.guard(_fetchWorkouts);
  }

  Future<void> deleteWorkout(int workoutId) async {
    await ref.read(workoutRepositoryProvider).deleteWorkout(workoutId);
    ref.invalidate(homeDashboardProvider);
    ref.invalidate(yearlyActivityProvider);
    ref.invalidate(activityStatsProvider);
    ref.invalidate(muscleVolumeStatsProvider);
    state = await AsyncValue.guard(_fetchWorkouts);
  }
}

final workoutHistoryProvider =
    AsyncNotifierProvider<WorkoutHistoryNotifier, List<Workout>>(
      WorkoutHistoryNotifier.new,
    );

/// Supported muscle filter keys matching `free-exercise-db` `muscle_group`.
const List<String> kExerciseMuscleFilters = <String>[
  'chest',
  'lats',
  'quadriceps',
  'shoulders',
  'biceps',
  'triceps',
  'abdominals',
  'middle back',
  'glutes',
  'hamstrings',
];

/// Supported equipment filter keys matching `free-exercise-db` `equipment`.
const List<String> kExerciseEquipmentFilters = <String>[
  'barbell',
  'dumbbell',
  'machine',
  'cable',
  'body only',
];

/// State for the paginated, searchable Exercise Library tab.
class ExerciseLibraryState {
  const ExerciseLibraryState({
    this.items = const <Exercise>[],
    this.query = '',
    this.selectedMuscle,
    this.selectedEquipment,
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  final List<Exercise> items;
  final String query;
  final String? selectedMuscle;
  final String? selectedEquipment;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final Object? error;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty ||
      selectedMuscle != null ||
      selectedEquipment != null;

  ExerciseLibraryState copyWith({
    List<Exercise>? items,
    String? query,
    String? selectedMuscle,
    bool clearMuscle = false,
    String? selectedEquipment,
    bool clearEquipment = false,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    Object? error,
    bool clearError = false,
  }) {
    return ExerciseLibraryState(
      items: items ?? this.items,
      query: query ?? this.query,
      selectedMuscle: clearMuscle
          ? null
          : (selectedMuscle ?? this.selectedMuscle),
      selectedEquipment: clearEquipment
          ? null
          : (selectedEquipment ?? this.selectedEquipment),
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ExerciseLibraryNotifier extends Notifier<ExerciseLibraryState> {
  static const int pageSize = 50;
  static const Duration _searchDebounceDuration = Duration(milliseconds: 350);

  Timer? _debounceTimer;
  int _requestSerial = 0;
  bool _usingGuestFallback = false;

  @override
  ExerciseLibraryState build() {
    ref.watch(authProvider.select((s) => s.isGuest));
    ref.onDispose(() {
      _debounceTimer?.cancel();
    });
    Future<void>.microtask(_loadInitial);
    return const ExerciseLibraryState(isLoading: true);
  }

  void setQuery(String value) {
    if (value == state.query) return;
    state = state.copyWith(query: value);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_searchDebounceDuration, _loadInitial);
  }

  void toggleMuscle(String? muscle) {
    final nextMuscle = state.selectedMuscle == muscle ? null : muscle;
    _debounceTimer?.cancel();
    state = state.copyWith(
      selectedMuscle: nextMuscle,
      clearMuscle: nextMuscle == null,
    );
    _loadInitial();
  }

  void toggleEquipment(String? equipment) {
    final nextEquipment = state.selectedEquipment == equipment
        ? null
        : equipment;
    _debounceTimer?.cancel();
    state = state.copyWith(
      selectedEquipment: nextEquipment,
      clearEquipment: nextEquipment == null,
    );
    _loadInitial();
  }

  void clearFilters() {
    _debounceTimer?.cancel();
    state = const ExerciseLibraryState(isLoading: true);
    _loadInitial();
  }

  Future<void> refresh() => _loadInitial();

  Future<void> _loadInitial() async {
    final serial = ++_requestSerial;
    _usingGuestFallback = false;
    state = state.copyWith(
      isLoading: true,
      isLoadingMore: false,
      clearError: true,
    );

    try {
      final results = await ref
          .read(exerciseRepositoryProvider)
          .listExercises(
            q: state.query,
            muscle: state.selectedMuscle,
            equipment: state.selectedEquipment,
            limit: pageSize,
            offset: 0,
          );
      if (serial != _requestSerial) return;
      ref.read(exerciseNameCacheProvider.notifier).seedExercises(results);
      state = state.copyWith(
        items: results,
        isLoading: false,
        hasMore: results.length >= pageSize,
        clearError: true,
      );
    } on ApiException catch (e) {
      if (serial != _requestSerial) return;
      if (ref.read(authProvider).isGuest &&
          (e.isNetworkError || e.isTimeout || e.isUnauthorized)) {
        _usingGuestFallback = true;
        final fallback = GuestCatalogData.searchExercises(
          q: state.query,
          muscle: state.selectedMuscle,
          equipment: state.selectedEquipment,
          limit: pageSize,
          offset: 0,
        );
        ref.read(exerciseNameCacheProvider.notifier).seedExercises(fallback);
        state = state.copyWith(
          items: fallback,
          isLoading: false,
          hasMore: fallback.length >= pageSize,
          clearError: true,
        );
        return;
      }
      state = state.copyWith(isLoading: false, error: e);
    } catch (e) {
      if (serial != _requestSerial) return;
      state = state.copyWith(isLoading: false, error: e);
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) {
      return;
    }

    final serial = _requestSerial;
    final offset = state.items.length;
    state = state.copyWith(isLoadingMore: true);

    if (_usingGuestFallback) {
      final more = GuestCatalogData.searchExercises(
        q: state.query,
        muscle: state.selectedMuscle,
        equipment: state.selectedEquipment,
        limit: pageSize,
        offset: offset,
      );
      if (serial != _requestSerial) return;
      ref.read(exerciseNameCacheProvider.notifier).seedExercises(more);
      state = state.copyWith(
        items: <Exercise>[...state.items, ...more],
        isLoadingMore: false,
        hasMore: more.length >= pageSize,
      );
      return;
    }

    try {
      final more = await ref
          .read(exerciseRepositoryProvider)
          .listExercises(
            q: state.query,
            muscle: state.selectedMuscle,
            equipment: state.selectedEquipment,
            limit: pageSize,
            offset: offset,
          );
      if (serial != _requestSerial) return;
      ref.read(exerciseNameCacheProvider.notifier).seedExercises(more);
      state = state.copyWith(
        items: <Exercise>[...state.items, ...more],
        isLoadingMore: false,
        hasMore: more.length >= pageSize,
      );
    } catch (_) {
      if (serial != _requestSerial) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }
}

final exerciseLibraryProvider =
    NotifierProvider<ExerciseLibraryNotifier, ExerciseLibraryState>(
      ExerciseLibraryNotifier.new,
    );

/// Full detail provider for `GET /exercises/{exercise_id}`.
final exerciseDetailProvider = FutureProvider.family<ExerciseDetail, int>((
  ref,
  exerciseId,
) async {
  try {
    final detail = await ref
        .read(exerciseRepositoryProvider)
        .getExercise(exerciseId);
    Future<void>.microtask(() {
      ref.read(exerciseNameCacheProvider.notifier).seedDetail(detail);
    });
    return detail;
  } on ApiException catch (e) {
    if (ref.read(authProvider).isGuest &&
        (e.isNetworkError || e.isTimeout || e.isUnauthorized)) {
      final fallback = GuestCatalogData.findExerciseDetailById(exerciseId);
      if (fallback != null) {
        Future<void>.microtask(() {
          ref.read(exerciseNameCacheProvider.notifier).seedDetail(fallback);
        });
        return fallback;
      }
    }
    rethrow;
  }
});

/// 1RM progress points provider for `GET /exercises/{exercise_id}/progress`.
final exerciseProgressProvider = FutureProvider.family<List<OneRMPoint>, int>((
  ref,
  exerciseId,
) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) {
    return const <OneRMPoint>[];
  }
  return ref.read(exerciseRepositoryProvider).getProgress(exerciseId);
});
