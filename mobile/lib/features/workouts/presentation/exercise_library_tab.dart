import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/exercise.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../settings/application/settings_provider.dart';
import '../application/exercise_favorites_provider.dart';
import '../application/workouts_providers.dart';
import 'workout_widgets.dart';

/// Searchable, filterable, paginated Exercise Library tab (`GET /exercises`).
class ExerciseLibraryTab extends ConsumerStatefulWidget {
  const ExerciseLibraryTab({super.key});

  @override
  ConsumerState<ExerciseLibraryTab> createState() => _ExerciseLibraryTabState();
}

class _ExerciseLibraryTabState extends ConsumerState<ExerciseLibraryTab> {
  late final TextEditingController _searchController;
  late final ScrollController _scrollController;
  bool _favoritesOnly = false;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(exerciseLibraryProvider).query;
    _searchController = TextEditingController(text: initialQuery);
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 240) {
      ref.read(exerciseLibraryProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final displayMode = ref.watch(
      settingsProvider.select((s) => s.exerciseDisplayMode),
    );
    final pillStrings = displayMode == ExerciseDisplayMode.englishOnly
        ? AppStrings.forLocale(const Locale('en'))
        : strings;
    final libraryState = ref.watch(exerciseLibraryProvider);
    final notifier = ref.read(exerciseLibraryProvider.notifier);
    final favorites = ref.watch(exerciseFavoritesProvider);
    final favoriteIds = ref.watch(favoriteExerciseIdsProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: notifier.setQuery,
                  cursorColor: AppColors.kiwiLime,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: AppColors.offWhite),
                  decoration: InputDecoration(
                    hintText: strings.searchExercisesHint,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.secondaryGray,
                    ),
                    suffixIcon: libraryState.query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              notifier.setQuery('');
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.secondaryGray,
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _FavoritesTogglePill(
                label: favorites.isEmpty
                    ? strings.favoritesFilterLabel
                    : strings.favoritesFilterCountLabel(favorites.length),
                selected: _favoritesOnly,
                onTap: () => setState(() => _favoritesOnly = !_favoritesOnly),
              ),
            ],
          ),
        ),
        _FilterChipStrip(
          items: <({String? key, String label})>[
            (key: null, label: strings.allMusclesFilter),
            for (final muscle in kExerciseMuscleFilters)
              (key: muscle, label: strings.translateMuscle(muscle)),
          ],
          selectedKey: libraryState.selectedMuscle,
          onSelect: notifier.toggleMuscle,
        ),
        const SizedBox(height: 8),
        _FilterChipStrip(
          items: <({String? key, String label})>[
            (key: null, label: strings.allEquipmentFilter),
            for (final equipment in kExerciseEquipmentFilters)
              (key: equipment, label: strings.translateEquipment(equipment)),
          ],
          selectedKey: libraryState.selectedEquipment,
          onSelect: notifier.toggleEquipment,
        ),
        const SizedBox(height: 10),
        Expanded(
          child: _buildBody(
            context,
            strings,
            pillStrings,
            libraryState,
            notifier,
            favorites,
            favoriteIds,
          ),
        ),
      ],
    );
  }

  Future<void> _toggleFavorite(Exercise exercise, AppStrings strings) async {
    HapticFeedback.selectionClick();
    final wasFavorite = ref
        .read(favoriteExerciseIdsProvider)
        .contains(exercise.id);
    await ref.read(exerciseFavoritesProvider.notifier).toggleFavorite(exercise);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            wasFavorite
                ? strings.removedFromFavoritesMessage
                : strings.addedToFavoritesMessage,
          ),
        ),
      );
  }

  List<Exercise> _filterFavorites(
    List<Exercise> favorites,
    ExerciseLibraryState state,
  ) {
    final q = state.query.trim().toLowerCase();
    return favorites
        .where((e) {
          if (q.isNotEmpty && !e.name.toLowerCase().contains(q)) {
            return false;
          }
          if (state.selectedMuscle != null &&
              e.muscleGroup.toLowerCase() !=
                  state.selectedMuscle!.toLowerCase()) {
            return false;
          }
          if (state.selectedEquipment != null &&
              (e.equipment ?? '').toLowerCase() !=
                  state.selectedEquipment!.toLowerCase()) {
            return false;
          }
          return true;
        })
        .toList(growable: false);
  }

  Widget _buildBody(
    BuildContext context,
    AppStrings strings,
    AppStrings pillStrings,
    ExerciseLibraryState state,
    ExerciseLibraryNotifier notifier,
    List<Exercise> favorites,
    Set<int> favoriteIds,
  ) {
    if (_favoritesOnly) {
      final filteredFavorites = _filterFavorites(favorites, state);
      if (favorites.isEmpty) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            IronCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.favorite_border_rounded,
                    color: AppColors.kiwiLime,
                    size: 36,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.favoritesEmptyTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.favoritesEmptySubtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }

      if (filteredFavorites.isEmpty) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            IronCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(
                    Icons.search_off_rounded,
                    color: AppColors.secondaryGray,
                    size: 36,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.noExercisesFoundTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.noExercisesFoundSubtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                  if (state.hasActiveFilters) ...[
                    const SizedBox(height: 16),
                    IronButton(
                      label: strings.clearFilters,
                      variant: IronButtonVariant.secondary,
                      onPressed: () {
                        _searchController.clear();
                        notifier.clearFilters();
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      }

      return ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        itemCount: filteredFavorites.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final exercise = filteredFavorites[index];
          return _ExerciseListCard(
            exercise: exercise,
            strings: pillStrings,
            isFavorite: true,
            favoriteTooltip: strings.toggleFavoriteTooltip,
            onToggleFavorite: () => _toggleFavorite(exercise, strings),
            onTap: () =>
                context.push(AppRoutes.exerciseDetailPath(exercise.id)),
          );
        },
      );
    }

    if (state.isLoading && state.items.isEmpty) {
      return IronLoader(message: strings.loading);
    }

    if (state.error != null && state.items.isEmpty) {
      final message = state.error is ApiException
          ? (state.error as ApiException).localizedMessage(strings)
          : strings.errorForStatus(null);
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          IronCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IronErrorBanner(message: message),
                const SizedBox(height: 12),
                IronButton(
                  label: strings.retry,
                  icon: Icons.refresh_rounded,
                  variant: IronButtonVariant.secondary,
                  expanded: true,
                  onPressed: notifier.refresh,
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (state.items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          IronCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(
                  Icons.search_off_rounded,
                  color: AppColors.secondaryGray,
                  size: 36,
                ),
                const SizedBox(height: 12),
                Text(
                  strings.noExercisesFoundTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.noExercisesFoundSubtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
                if (state.hasActiveFilters) ...[
                  const SizedBox(height: 16),
                  IronButton(
                    label: strings.clearFilters,
                    variant: IronButtonVariant.secondary,
                    onPressed: () {
                      _searchController.clear();
                      notifier.clearFilters();
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return RefreshIndicator(
      color: AppColors.kiwiLime,
      backgroundColor: AppColors.charcoal,
      onRefresh: notifier.refresh,
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: IronLoader(size: 22),
            );
          }

          final exercise = state.items[index];
          return _ExerciseListCard(
            exercise: exercise,
            strings: pillStrings,
            isFavorite: favoriteIds.contains(exercise.id),
            favoriteTooltip: strings.toggleFavoriteTooltip,
            onToggleFavorite: () => _toggleFavorite(exercise, strings),
            onTap: () =>
                context.push(AppRoutes.exerciseDetailPath(exercise.id)),
          );
        },
      ),
    );
  }
}

class _FilterChipStrip extends StatelessWidget {
  const _FilterChipStrip({
    required this.items,
    required this.selectedKey,
    required this.onSelect,
  });

  final List<({String? key, String label})> items;
  final String? selectedKey;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = items[index];
          final isSelected = selectedKey == item.key;

          return IronTactile(
            pressedScale: 0.95,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onSelect(item.key),
                borderRadius: BorderRadius.circular(999),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.kiwiLime.withValues(alpha: 0.16)
                        : AppColors.charcoal,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.kiwiLime
                          : AppColors.subtleBorder,
                    ),
                  ),
                  child: Text(
                    item.label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: isSelected
                          ? AppColors.kiwiLime
                          : AppColors.offWhite,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FavoritesTogglePill extends StatelessWidget {
  const _FavoritesTogglePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IronTactile(
      pressedScale: 0.95,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey<String>('exercise_favorites_filter_btn'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.kiwiLime.withValues(alpha: 0.16)
                  : AppColors.charcoal,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 16,
                  color: selected
                      ? AppColors.kiwiLime
                      : AppColors.secondaryGray,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? AppColors.kiwiLime : AppColors.offWhite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseListCard extends StatelessWidget {
  const _ExerciseListCard({
    required this.exercise,
    required this.strings,
    required this.isFavorite,
    required this.favoriteTooltip,
    required this.onToggleFavorite,
    required this.onTap,
  });

  final Exercise exercise;
  final AppStrings strings;
  final bool isFavorite;
  final String favoriteTooltip;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ExerciseThumbnail(url: exercise.thumbnailUrl, size: 60),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    exercise.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    IronMetaPill(
                      label: strings.translateMuscle(exercise.muscleGroup),
                      accentColor: AppColors.kiwiLime,
                    ),
                    if (exercise.equipment != null &&
                        exercise.equipment!.trim().isNotEmpty)
                      IronMetaPill(
                        label: strings.translateEquipment(exercise.equipment),
                      ),
                    if (exercise.level != null &&
                        exercise.level!.trim().isNotEmpty)
                      IronMetaPill(
                        label: strings.translateLevel(exercise.level),
                        accentColor: AppColors.electricBlue,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: ValueKey<String>('exercise_fav_btn_${exercise.id}'),
            tooltip: favoriteTooltip,
            onPressed: onToggleFavorite,
            icon: Icon(
              isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              size: 20,
            ),
            color: isFavorite ? AppColors.kiwiLime : AppColors.secondaryGray,
            visualDensity: VisualDensity.compact,
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.secondaryGray,
          ),
        ],
      ),
    );
  }
}
