import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/exercise.dart';
import '../../../data/repositories/local_exercise_favorites_repository.dart';
import '../../auth/application/auth_provider.dart';

final exerciseFavoritesProvider =
    NotifierProvider<ExerciseFavoritesNotifier, List<Exercise>>(
      ExerciseFavoritesNotifier.new,
    );

/// Set of favorited exercise IDs for fast O(1) lookup across workout screens.
final favoriteExerciseIdsProvider = Provider<Set<int>>((ref) {
  final favorites = ref.watch(exerciseFavoritesProvider);
  return <int>{for (final item in favorites) item.id};
});

/// Reactive, deduplicated, user-scoped exercise favorites controller.
class ExerciseFavoritesNotifier extends Notifier<List<Exercise>> {
  String? _loadedScope;

  @override
  List<Exercise> build() {
    final email = ref.watch(authProvider.select((s) => s.user?.email));
    _loadedScope = email;

    final repo = ref.watch(localExerciseFavoritesRepositoryProvider);
    final sync = repo.loadSync(userScope: email);
    if (sync != null) {
      return sync;
    }

    Future<void>.microtask(() => _hydrate(email));
    return const <Exercise>[];
  }

  Future<void> _hydrate(String? scope) async {
    final loaded = await ref
        .read(localExerciseFavoritesRepositoryProvider)
        .listFavorites(userScope: scope);
    if (_loadedScope != scope) return;
    state = loaded;
  }

  bool isFavorite(int exerciseId) => state.any((item) => item.id == exerciseId);

  /// Toggles favorite status instantaneously and persists deduplicated state.
  /// Returns `true` if the exercise is now favorited, `false` if removed.
  Future<bool> toggleFavorite(Exercise exercise) async {
    final scope = _loadedScope;
    final alreadyFavorited = state.any((e) => e.id == exercise.id);
    final next = alreadyFavorited
        ? state.where((e) => e.id != exercise.id).toList(growable: false)
        : LocalExerciseFavoritesRepository.deduplicate(<Exercise>[
            exercise,
            ...state,
          ]);

    state = next;
    await ref
        .read(localExerciseFavoritesRepositoryProvider)
        .saveFavorites(next, userScope: scope);
    return !alreadyFavorited;
  }

  /// Toggles favorite status from an [ExerciseDetail] view.
  Future<bool> toggleFavoriteDetail(ExerciseDetail detail) {
    return toggleFavorite(
      Exercise(
        id: detail.id,
        name: detail.name,
        nameAr: detail.nameAr,
        muscleGroup: detail.muscleGroup,
        equipment: detail.equipment,
        level: detail.level,
        category: detail.category,
        thumbnailUrl: detail.thumbnailUrl,
      ),
    );
  }

  Future<void> removeFavorite(int exerciseId) async {
    if (!isFavorite(exerciseId)) return;
    final scope = _loadedScope;
    final next = state.where((e) => e.id != exerciseId).toList(growable: false);
    state = next;
    await ref
        .read(localExerciseFavoritesRepositoryProvider)
        .saveFavorites(next, userScope: scope);
  }
}
