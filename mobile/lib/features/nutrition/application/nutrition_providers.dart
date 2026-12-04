import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/repositories/food_repository.dart';
import '../../../data/repositories/guest_catalog_data.dart';
import '../../../data/repositories/meal_repository.dart';
import '../../../data/repositories/stats_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_dashboard_provider.dart';

/// Formats a [DateTime] into an API-compatible `YYYY-MM-DD` string.
String formatIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Parses a `YYYY-MM-DD` date string into a local date-only [DateTime].
DateTime? parseIsoDate(String? raw) {
  if (raw == null) return null;
  final parts = raw.trim().split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  return DateTime(year, month, day);
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Currently selected date on the Nutrition Hub (defaults to today).
class SelectedNutritionDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => _dateOnly(DateTime.now());

  void setDate(DateTime date) {
    final normalized = _dateOnly(date);
    if (normalized != state) {
      state = normalized;
    }
  }

  void previousDay() {
    state = DateTime(state.year, state.month, state.day - 1);
  }

  void nextDay() {
    state = DateTime(state.year, state.month, state.day + 1);
  }

  void resetToday() {
    state = _dateOnly(DateTime.now());
  }
}

final selectedNutritionDateProvider =
    NotifierProvider<SelectedNutritionDateNotifier, DateTime>(
      SelectedNutritionDateNotifier.new,
    );

/// Fetches meals and daily totals for a given `YYYY-MM-DD` date (`GET /meals?date=...`).
final dayMealsProvider = FutureProvider.family<DayMeals, String>((
  ref,
  dateIso,
) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) {
    return DayMeals(
      date: dateIso,
      totals: const Macros(calories: 0, proteinG: 0, carbsG: 0, fatG: 0),
      entries: const <MealLog>[],
    );
  }
  return ref.read(mealRepositoryProvider).getMealsForDay(date: dateIso);
});

/// Fetches 7-day nutrition aggregates (`GET /stats/nutrition?days=7`).
final nutritionStatsProvider = FutureProvider<List<NutritionDay>>((ref) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) {
    return const <NutritionDay>[];
  }
  return ref.read(statsRepositoryProvider).getNutritionStats(days: 7);
});

/// Builds a continuous 7-day series ending on [anchorDate] (inclusive),
/// filling any missing days (with no logged meals) as zero.
List<NutritionDay> fillSevenDayNutritionSeries(
  List<NutritionDay> stats, {
  DateTime? anchorDate,
}) {
  final today = _dateOnly(anchorDate ?? DateTime.now());
  final byDate = <String, NutritionDay>{
    for (final item in stats) item.date: item,
  };
  return List<NutritionDay>.generate(7, (index) {
    final day = _dateOnly(today.subtract(Duration(days: 6 - index)));
    final iso = formatIsoDate(day);
    return byDate[iso] ??
        NutritionDay(
          date: iso,
          calories: 0,
          proteinG: 0,
          carbsG: 0,
          fatG: 0,
          meals: 0,
        );
  }, growable: false);
}

/// Controller for nutrition mutations so hub, stats, and home dashboard stay synced.
class NutritionActionsController {
  NutritionActionsController(this._ref);

  final Ref _ref;

  Future<MealLog> logMeal(MealCreate request) async {
    if (_ref.read(authProvider).isGuest) {
      throw const ApiException(
        statusCode: 401,
        message: 'Sign in required to log meals.',
      );
    }
    final created = await _ref.read(mealRepositoryProvider).logMeal(request);
    final affectedDate = created.date;
    _ref.invalidate(dayMealsProvider(affectedDate));
    if (request.date != null && request.date != affectedDate) {
      _ref.invalidate(dayMealsProvider(request.date!));
    }
    final activeIso = formatIsoDate(_ref.read(selectedNutritionDateProvider));
    if (activeIso != affectedDate) {
      _ref.invalidate(dayMealsProvider(activeIso));
    }
    _ref.invalidate(nutritionStatsProvider);
    _ref.invalidate(homeDashboardProvider);
    // Refresh frequent-foods order in the background if already loaded.
    _ref.invalidate(foodsBrowserProvider);
    return created;
  }

  Future<void> deleteMeal({
    required int mealId,
    required String dateIso,
  }) async {
    if (_ref.read(authProvider).isGuest) {
      return;
    }
    await _ref.read(mealRepositoryProvider).deleteMeal(mealId);
    _ref.invalidate(dayMealsProvider(dateIso));
    _ref.invalidate(nutritionStatsProvider);
    _ref.invalidate(homeDashboardProvider);
  }
}

final nutritionActionsProvider = Provider<NutritionActionsController>((ref) {
  return NutritionActionsController(ref);
});

/// State for searchable, filterable, paginated Food Explorer (`GET /foods`).
class FoodsBrowserState {
  const FoodsBrowserState({
    this.items = const <Food>[],
    this.query = '',
    this.mineOnly = false,
    this.isLoading = true,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.error,
  });

  final List<Food> items;
  final String query;
  final bool mineOnly;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final Object? error;

  bool get hasActiveFilters => query.trim().isNotEmpty || mineOnly;

  FoodsBrowserState copyWith({
    List<Food>? items,
    String? query,
    bool? mineOnly,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    Object? error,
    bool clearError = false,
  }) {
    return FoodsBrowserState(
      items: items ?? this.items,
      query: query ?? this.query,
      mineOnly: mineOnly ?? this.mineOnly,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class FoodsBrowserNotifier extends Notifier<FoodsBrowserState> {
  static const int pageSize = 30;
  static const Duration _searchDebounceDuration = Duration(milliseconds: 350);

  Timer? _debounceTimer;
  int _requestSerial = 0;

  @override
  FoodsBrowserState build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
    });
    final authSlice = ref.watch(
      authProvider.select((s) => (userId: s.user?.id, isGuest: s.isGuest)),
    );
    if (!authSlice.isGuest && authSlice.userId == null) {
      return const FoodsBrowserState(isLoading: false, hasMore: false);
    }
    Future<void>.microtask(_loadInitial);
    return const FoodsBrowserState(isLoading: true);
  }

  void setQuery(String value) {
    if (value == state.query) return;
    state = state.copyWith(query: value);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_searchDebounceDuration, _loadInitial);
  }

  void setMineOnly(bool value) {
    if (value == state.mineOnly) return;
    _debounceTimer?.cancel();
    state = state.copyWith(mineOnly: value);
    _loadInitial();
  }

  void clearFilters() {
    _debounceTimer?.cancel();
    state = const FoodsBrowserState(isLoading: true);
    _loadInitial();
  }

  Future<void> refresh() => _loadInitial();

  Future<void> _loadInitial() async {
    final auth = ref.read(authProvider);
    if (!auth.isGuest && auth.user?.id == null) {
      state = const FoodsBrowserState(isLoading: false, hasMore: false);
      return;
    }

    final serial = ++_requestSerial;
    if (auth.isGuest) {
      final results = GuestCatalogData.searchFoods(
        q: state.query,
        limit: pageSize,
        offset: 0,
      );
      state = state.copyWith(
        items: results,
        isLoading: false,
        isLoadingMore: false,
        hasMore: results.length >= pageSize,
        clearError: true,
      );
      return;
    }

    state = state.copyWith(
      isLoading: true,
      isLoadingMore: false,
      clearError: true,
    );

    try {
      final results = await ref
          .read(foodRepositoryProvider)
          .listFoods(
            q: state.query,
            mine: state.mineOnly,
            limit: pageSize,
            offset: 0,
          );
      if (serial != _requestSerial) return;
      state = state.copyWith(
        items: results,
        isLoading: false,
        hasMore: results.length >= pageSize,
        clearError: true,
      );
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
    if (ref.read(authProvider).isGuest) {
      final more = GuestCatalogData.searchFoods(
        q: state.query,
        limit: pageSize,
        offset: offset,
      );
      state = state.copyWith(
        items: <Food>[...state.items, ...more],
        isLoadingMore: false,
        hasMore: more.length >= pageSize,
      );
      return;
    }
    state = state.copyWith(isLoadingMore: true);

    try {
      final more = await ref
          .read(foodRepositoryProvider)
          .listFoods(
            q: state.query,
            mine: state.mineOnly,
            limit: pageSize,
            offset: offset,
          );
      if (serial != _requestSerial) return;
      state = state.copyWith(
        items: <Food>[...state.items, ...more],
        isLoadingMore: false,
        hasMore: more.length >= pageSize,
      );
    } catch (_) {
      if (serial != _requestSerial) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }
}

final foodsBrowserProvider =
    NotifierProvider<FoodsBrowserNotifier, FoodsBrowserState>(
      FoodsBrowserNotifier.new,
    );

/// Fetches a single food detail (`GET /foods/{food_id}`).
final foodDetailProvider = FutureProvider.family<Food, int>((
  ref,
  foodId,
) async {
  final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
  if (isGuest) {
    final local = GuestCatalogData.findFoodById(foodId);
    if (local != null) return local;
    throw const ApiException(statusCode: 404, message: 'Food not found');
  }
  return ref.read(foodRepositoryProvider).getFood(foodId);
});
