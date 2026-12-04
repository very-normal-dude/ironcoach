import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/nutrition.dart';
import '../../auth/application/auth_provider.dart';
import '../application/nutrition_providers.dart';
import 'nutrition_widgets.dart';

/// Full-screen Food Explorer (`/nutrition/foods`) supporting Arabic/English search,
/// frequent/mine toggle, pagination (`limit=30`, `offset`), and navigation to details.
class FoodsBrowserScreen extends ConsumerWidget {
  const FoodsBrowserScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      appBar: AppBar(title: Text(strings.foodsExplorerTitle)),
      body: FoodsBrowserContent(
        onSelectFood: (food) => context.push(AppRoutes.foodDetailPath(food.id)),
      ),
    );
  }
}

/// Modal bottom sheet picker used inside Log Meal to search & choose a [Food].
class FoodPickerSheet extends ConsumerWidget {
  const FoodPickerSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);

    return DraggableScrollableSheet(
      initialChildSize: 0.86,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, _) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.subtleBorder,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.pickFoodModalTitle,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.close,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.secondaryGray,
                  ),
                ],
              ),
            ),
            Expanded(
              child: FoodsBrowserContent(
                onSelectFood: (food) => Navigator.of(context).pop(food),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Client-side macro/calorie category filters for [FoodsBrowserContent].
enum FoodCategoryFilter { all, highProtein, highCarb, healthyFats, lowCalorie }

/// Shared searchable, filterable, paginated food browser body (`GET /foods`).
class FoodsBrowserContent extends ConsumerStatefulWidget {
  const FoodsBrowserContent({super.key, required this.onSelectFood});

  final ValueChanged<Food> onSelectFood;

  @override
  ConsumerState<FoodsBrowserContent> createState() =>
      _FoodsBrowserContentState();
}

class _FoodsBrowserContentState extends ConsumerState<FoodsBrowserContent> {
  late final TextEditingController _searchController;
  late final ScrollController _scrollController;
  FoodCategoryFilter _selectedCategory = FoodCategoryFilter.all;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(foodsBrowserProvider).query;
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
      ref.read(foodsBrowserProvider.notifier).loadMore();
    }
  }

  bool _matchesCategory(Food food, FoodCategoryFilter category) {
    return switch (category) {
      FoodCategoryFilter.all => true,
      FoodCategoryFilter.highProtein =>
        food.proteinG >= 15 ||
            (food.calories > 0 &&
                (food.proteinG * 4) / food.calories >= 0.28 &&
                food.proteinG >= 8),
      FoodCategoryFilter.highCarb =>
        food.carbsG >= 20 &&
            (food.calories <= 0 || (food.carbsG * 4) / food.calories >= 0.45),
      FoodCategoryFilter.healthyFats =>
        food.fatG >= 10 &&
            (food.calories <= 0 || (food.fatG * 9) / food.calories >= 0.40),
      FoodCategoryFilter.lowCalorie => food.calories <= 100,
    };
  }

  String _categoryLabel(FoodCategoryFilter category, AppStrings strings) {
    return switch (category) {
      FoodCategoryFilter.all => strings.foodCategoryAll,
      FoodCategoryFilter.highProtein => strings.foodCategoryHighProtein,
      FoodCategoryFilter.highCarb => strings.foodCategoryHighCarb,
      FoodCategoryFilter.healthyFats => strings.foodCategoryHealthyFats,
      FoodCategoryFilter.lowCalorie => strings.foodCategoryLowCalorie,
    };
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final browserState = ref.watch(foodsBrowserProvider);
    final notifier = ref.read(foodsBrowserProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: TextField(
            controller: _searchController,
            onChanged: notifier.setQuery,
            cursorColor: AppColors.kiwiLime,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.offWhite),
            decoration: InputDecoration(
              hintText: strings.searchFoodsHint,
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.secondaryGray,
              ),
              suffixIcon: browserState.query.isNotEmpty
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
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Row(
            children: [
              _FoodFilterPill(
                label: strings.foodFilterAllFrequent,
                selected: !browserState.mineOnly,
                onTap: () => notifier.setMineOnly(false),
              ),
              const SizedBox(width: 8),
              _FoodFilterPill(
                label: strings.foodFilterMineOnly,
                selected: !isGuest && browserState.mineOnly,
                onTap: isGuest
                    ? () => showGuestAuthGateModal(context, ref)
                    : () => notifier.setMineOnly(true),
              ),
              if (isGuest) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: GuestModeBadge(
                      strings: strings,
                      onTap: () => showGuestAuthGateModal(context, ref),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: FoodCategoryFilter.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = FoodCategoryFilter.values[index];
              final selected = _selectedCategory == category;
              return IronTactile(
                pressedScale: 0.95,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => setState(() => _selectedCategory = category),
                    borderRadius: BorderRadius.circular(999),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 7,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.kiwiLime.withValues(alpha: 0.16)
                            : AppColors.charcoal,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected
                              ? AppColors.kiwiLime
                              : AppColors.subtleBorder,
                        ),
                      ),
                      child: Text(
                        _categoryLabel(category, strings),
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: selected
                              ? AppColors.kiwiLime
                              : AppColors.offWhite,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(child: _buildBody(context, strings, browserState, notifier)),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppStrings strings,
    FoodsBrowserState state,
    FoodsBrowserNotifier notifier,
  ) {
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

    final filteredItems = _selectedCategory == FoodCategoryFilter.all
        ? state.items
        : state.items
              .where((food) => _matchesCategory(food, _selectedCategory))
              .toList(growable: false);

    if (filteredItems.isEmpty) {
      final hasAnyFilter =
          state.hasActiveFilters ||
          _selectedCategory != FoodCategoryFilter.all;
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
                  strings.noFoodsFoundTitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.noFoodsFoundSubtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
                if (hasAnyFilter) ...[
                  const SizedBox(height: 16),
                  IronButton(
                    label: strings.clearFilters,
                    variant: IronButtonVariant.secondary,
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _selectedCategory = FoodCategoryFilter.all);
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
        itemCount:
            filteredItems.length +
            (state.isLoadingMore || state.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index >= filteredItems.length) {
            if (state.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: IronLoader(size: 22),
              );
            }
            return Center(
              child: TextButton(
                onPressed: notifier.loadMore,
                child: Text(strings.loadMoreLabel),
              ),
            );
          }

          final food = filteredItems[index];
          return FoodListTileCard(
            food: food,
            strings: strings,
            onTap: () => widget.onSelectFood(food),
          );
        },
      ),
    );
  }
}

class _FoodFilterPill extends StatelessWidget {
  const _FoodFilterPill({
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
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.kiwiLime : AppColors.charcoal,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: AppColors.nearBlack,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: selected ? AppColors.nearBlack : AppColors.offWhite,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
