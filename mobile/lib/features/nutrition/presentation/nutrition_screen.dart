import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/content_direction.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/l10n/nutrition_preview_strings.dart';
import '../../../core/l10n/nutrition_history_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../data/models/nutrition.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_dashboard_provider.dart';
import '../../home/application/home_tour_provider.dart';
import '../application/nutrition_providers.dart';
import '../application/water_providers.dart';
import 'custom_meals_widgets.dart';
import 'nutrition_preview_dialog.dart';
import 'saved_nutrition_dialog.dart';
import '../../../core/l10n/nutrition_saved_strings.dart';
import 'nutrition_history_card.dart';
import 'nutrition_widgets.dart';
import 'water_card.dart';

/// Phase 4 Nutrition Hub: date selector, daily macro totals, 7-day trend chart,
/// grouped logged meals with deletion, and direct access to Food Explorer & Log Meal.
class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});

  Future<void> _refresh(WidgetRef ref, String dateIso) async {
    ref.invalidate(waterDayProvider(dateIso));
    ref.invalidate(dayMealsProvider(dateIso));
    ref.invalidate(nutritionStatsProvider);
    ref.invalidate(homeDashboardProvider);
    try {
      await Future.wait<dynamic>([
        ref.read(waterDayProvider(dateIso).future),
        ref.read(dayMealsProvider(dateIso).future),
        ref.read(nutritionStatsProvider.future),
      ]);
    } catch (_) {
      // Errors are displayed declaratively via AsyncValue.when.
    }
  }

  Future<void> _pickDate(
    BuildContext context,
    WidgetRef ref,
    DateTime current,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.kiwiLime,
              onPrimary: AppColors.nearBlack,
              surface: AppColors.charcoal,
              onSurface: AppColors.offWhite,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      ref.read(selectedNutritionDateProvider.notifier).setDate(picked);
    }
  }

  Future<void> _confirmDeleteMeal(
    BuildContext context,
    WidgetRef ref,
    MealLog entry,
    String dateIso,
    AppStrings strings,
  ) async {
    final foodName = entry.food.displayName(isArabic: strings.isArabic);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.charcoal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.subtleBorder),
          ),
          title: Text(
            strings.deleteMealTitle,
            style: Theme.of(
              dialogContext,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          content: Text(
            strings.deleteMealConfirmBody(foodName),
            style: Theme.of(
              dialogContext,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                strings.cancel,
                style: const TextStyle(color: AppColors.offWhite),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                strings.delete,
                style: const TextStyle(
                  color: AppColors.errorRed,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(nutritionActionsProvider)
          .deleteMeal(mealId: entry.id, dateIso: dateIso);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(strings.mealDeletedMessage)));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.localizedMessage(strings))));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(strings.errorForStatus(null))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final selectedDate = ref.watch(selectedNutritionDateProvider);
    final dateIso = formatIsoDate(selectedDate);
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final userId = ref.watch(authProvider.select((s) => s.user?.id));
    final canPreview = ref.watch(authProvider.select((s) => s.isAuthenticated));
    final dayMealsAsync = ref.watch(dayMealsProvider(dateIso));
    final statsAsync = ref.watch(nutritionStatsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              key: ref.read(walkthroughTargetsProvider).nutritionAreaKey,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.navNutrition,
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          strings.nutritionHubSubtitle,
                          maxLines: 2,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: strings.browseFoodsCta,
                    onPressed: () => context.push(AppRoutes.foodsBrowser),
                    icon: const Icon(Icons.search_rounded),
                    color: AppColors.offWhite,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.charcoal,
                      padding: const EdgeInsets.all(11),
                      side: const BorderSide(color: AppColors.subtleBorder),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IronButton(
                    label: strings.logMealCta,
                    icon: Icons.add_rounded,
                    height: 44,
                    onPressed: isGuest
                        ? () => showGuestAuthGateModal(context, ref)
                        : () => context.push(
                            AppRoutes.logMealPath(date: dateIso),
                          ),
                  ),
                ],
              ),
            ),
            if (!isGuest)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: _DateSelectorBar(
                  selectedDate: selectedDate,
                  dateIso: dateIso,
                  strings: strings,
                  onPrevious: () => ref
                      .read(selectedNutritionDateProvider.notifier)
                      .previousDay(),
                  onNext: () => ref
                      .read(selectedNutritionDateProvider.notifier)
                      .nextDay(),
                  onPickDate: () => _pickDate(context, ref, selectedDate),
                ),
              ),
            Expanded(
              child: isGuest
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: [
                        GuestLockedSectionCard(
                          strings: strings,
                          icon: Icons.restaurant_menu_rounded,
                          title: strings.guestNutritionLockedTitle,
                          subtitle: strings.guestNutritionLockedSubtitle,
                          onSignInTap: () => exitGuestAndOpenAuth(context, ref),
                          secondaryLabel: strings.guestBrowseFoodsCta,
                          secondaryIcon: Icons.search_rounded,
                          onSecondaryTap: () =>
                              context.push(AppRoutes.foodsBrowser),
                        ),
                      ],
                    )
                  : RefreshIndicator(
                      color: AppColors.kiwiLime,
                      backgroundColor: AppColors.charcoal,
                      onRefresh: () => _refresh(ref, dateIso),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                        children: [
                          if (userId != null) ...[
                            WaterCard(
                              key: ValueKey(userId),
                              date: dateIso,
                              strings: strings,
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (canPreview && userId != null) ...[
                            OutlinedButton.icon(
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (context) =>
                                    NutritionPreviewDialog(userId: userId),
                              ),
                              icon: const Icon(Icons.calculate_outlined),
                              label: Text(strings.previewTitle),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (userId != null)
                            TextButton.icon(
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (context) =>
                                    SavedNutritionDialog(userId: userId),
                              ),
                              icon: const Icon(Icons.history),
                              label: Text(strings.historyTitle),
                            ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            switchInCurve: Curves.easeOutCubic,
                            child: dayMealsAsync.when(
                              loading: () => Padding(
                                key: const ValueKey<String>(
                                  'nutrition_loading',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 48,
                                ),
                                child: IronLoader(
                                  skeleton: true,
                                  message: strings.loading,
                                ),
                              ),
                              error: (error, _) => _NutritionErrorCard(
                                key: const ValueKey<String>('nutrition_error'),
                                error: error,
                                strings: strings,
                                onRetry: () => _refresh(ref, dateIso),
                              ),
                              data: (dayMeals) => Column(
                                key: ValueKey<String>(
                                  'nutrition_data_$dateIso',
                                ),
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _DailySummaryCard(
                                    dayMeals: dayMeals,
                                    strings: strings,
                                  ),
                                  const SizedBox(height: 14),
                                  if (canPreview &&
                                      userId != null &&
                                      dayMeals.mealRevision != null) ...[
                                    NutritionHistoryCard(
                                      key: ValueKey((userId, dayMeals.date)),
                                      day: dayMeals,
                                      strings: strings,
                                      accountId: userId,
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  _SevenDayNutritionSection(
                                    statsAsync: statsAsync,
                                    activeDateIso: dateIso,
                                    strings: strings,
                                    onRetry: () =>
                                        ref.invalidate(nutritionStatsProvider),
                                  ),
                                  const SizedBox(height: 18),
                                  _LoggedMealsSection(
                                    dayMeals: dayMeals,
                                    strings: strings,
                                    onLogMealTap: () => context.push(
                                      AppRoutes.logMealPath(date: dateIso),
                                    ),
                                    onDeleteMeal: (entry) => _confirmDeleteMeal(
                                      context,
                                      ref,
                                      entry,
                                      dateIso,
                                      strings,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          CustomMealsSection(
                            activeDateIso: dateIso,
                            strings: strings,
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateSelectorBar extends StatelessWidget {
  const _DateSelectorBar({
    required this.selectedDate,
    required this.dateIso,
    required this.strings,
    required this.onPrevious,
    required this.onNext,
    required this.onPickDate,
  });

  final DateTime selectedDate;
  final String dateIso;
  final AppStrings strings;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickDate;

  String? _relativeDayBadge() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final normalized = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );
    if (normalized == today) return strings.todayLabel;
    if (normalized == yesterday) return strings.yesterdayLabel;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final relativeLabel = _relativeDayBadge();

    return IronCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      borderRadius: 20,
      child: Row(
        children: [
          IconButton(
            tooltip: strings.previousDayTooltip,
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
            color: AppColors.offWhite,
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: InkWell(
              onTap: onPickDate,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 16,
                          color: AppColors.kiwiLime,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            dateIso,
                            textDirection: TextDirection.ltr,
                            style: textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (relativeLabel != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.kiwiLime.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.kiwiLime.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          relativeLabel,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.kiwiLime,
                            fontWeight: FontWeight.w700,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: strings.nextDayTooltip,
            onPressed:
                DateUtils.dateOnly(
                  selectedDate,
                ).isBefore(DateUtils.dateOnly(DateTime.now()))
                ? onNext
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
            color: AppColors.offWhite,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _DailySummaryCard extends StatelessWidget {
  const _DailySummaryCard({required this.dayMeals, required this.strings});

  final DayMeals dayMeals;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final totals = dayMeals.totals;
    final hasMeals = dayMeals.entries.isNotEmpty;

    return IronCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.restaurant_menu_rounded,
                color: AppColors.kiwiLime,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.dailySummaryTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.nearBlack,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.subtleBorder),
                ),
                child: Text(
                  strings.mealsCountLabel(dayMeals.entries.length),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.secondaryGray,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                hasMeals ? formatMacroValue(totals.calories) : '—',
                style: textTheme.displaySmall?.copyWith(
                  color: AppColors.kiwiLime,
                  fontWeight: FontWeight.w800,
                  fontSize: 34,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                strings.unitKcal,
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.secondaryGray,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: MacroMetricTile(
                  label: strings.proteinLabel,
                  value: hasMeals
                      ? '${formatMacroValue(totals.proteinG)} ${strings.unitGram}'
                      : '—',
                  dotColor: AppColors.kiwiLime,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MacroMetricTile(
                  label: strings.carbsLabel,
                  value: hasMeals
                      ? '${formatMacroValue(totals.carbsG)} ${strings.unitGram}'
                      : '—',
                  dotColor: AppColors.electricBlue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MacroMetricTile(
                  label: strings.fatLabel,
                  value: hasMeals
                      ? '${formatMacroValue(totals.fatG)} ${strings.unitGram}'
                      : '—',
                  dotColor: AppColors.offWhite,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SevenDayNutritionSection extends StatelessWidget {
  const _SevenDayNutritionSection({
    required this.statsAsync,
    required this.activeDateIso,
    required this.strings,
    required this.onRetry,
  });

  final AsyncValue<List<NutritionDay>> statsAsync;
  final String activeDateIso;
  final AppStrings strings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return statsAsync.when(
      loading: () => IronCard(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          height: 140,
          child: IronLoader(skeleton: true, message: strings.loading),
        ),
      ),
      error: (error, _) => IronCard(
        padding: const EdgeInsets.all(16),
        child: IronErrorBanner(
          message: error is ApiException
              ? error.localizedMessage(strings)
              : strings.errorForStatus(null),
          onRetry: onRetry,
          retryLabel: strings.retry,
        ),
      ),
      data: (rawStats) {
        final series = fillSevenDayNutritionSeries(rawStats);
        final loggedDays = series.where((d) => d.meals > 0 || d.calories > 0);
        final avgCalories = loggedDays.isEmpty
            ? 0
            : (loggedDays.fold<double>(0, (s, d) => s + d.calories) /
                      loggedDays.length)
                  .round();

        return IronCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.bar_chart_rounded,
                    color: AppColors.electricBlue,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.nutrition7DayChartTitle,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (loggedDays.isNotEmpty)
                    Text(
                      loggedDays.isEmpty
                          ? strings.noMealData
                          : strings.avgDailyCaloriesLabel(avgCalories),
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.secondaryGray,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (rawStats.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 18,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.nearBlack,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.subtleBorder),
                  ),
                  child: Text(
                    strings.nutrition7DayEmptyHint,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                )
              else
                _SevenDayCaloriesBarChart(
                  series: series,
                  activeDateIso: activeDateIso,
                  strings: strings,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SevenDayCaloriesBarChart extends StatelessWidget {
  const _SevenDayCaloriesBarChart({
    required this.series,
    required this.activeDateIso,
    required this.strings,
  });

  final List<NutritionDay> series;
  final String activeDateIso;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final maxCal = series.fold<double>(
      0,
      (best, item) => item.calories > best ? item.calories : best,
    );
    final maxY = maxCal <= 0 ? 500.0 : (maxCal * 1.25).ceilToDouble();

    return SizedBox(
      height: 145,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY,
            minY: 0,
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.charcoalElevated,
                tooltipBorder: const BorderSide(color: AppColors.subtleBorder),
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  if (groupIndex < 0 || groupIndex >= series.length) {
                    return null;
                  }
                  final item = series[groupIndex];
                  final shortDate = item.date.length >= 10
                      ? item.date.substring(5)
                      : item.date;
                  return BarTooltipItem(
                    item.meals == 0
                        ? '$shortDate\n${strings.noMealData}'
                        : '$shortDate\n${item.calories.round()} ${strings.unitKcal}',
                    textTheme.labelSmall!.copyWith(
                      color: AppColors.offWhite,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxY / 2,
              getDrawingHorizontalLine: (_) =>
                  const FlLine(color: AppColors.subtleBorder, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 38,
                  interval: maxY / 2,
                  getTitlesWidget: (value, meta) => Text(
                    value.toInt().toString(),
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryGray,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  getTitlesWidget: (value, meta) {
                    final idx = value.toInt();
                    if (idx < 0 || idx >= series.length) {
                      return const SizedBox.shrink();
                    }
                    final raw = series[idx].date;
                    final label = raw.length >= 10 ? raw.substring(5) : raw;
                    final isActive = raw == activeDateIso;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        label,
                        style: textTheme.labelSmall?.copyWith(
                          color: isActive
                              ? AppColors.kiwiLime
                              : AppColors.secondaryGray,
                          fontWeight: isActive
                              ? FontWeight.w700
                              : FontWeight.w500,
                          fontSize: 10,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < series.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: series[i].calories,
                      width: 16,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                      color: series[i].date == activeDateIso
                          ? AppColors.kiwiLime
                          : series[i].calories > 0
                          ? AppColors.electricBlue
                          : AppColors.subtleBorder,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoggedMealsSection extends StatelessWidget {
  const _LoggedMealsSection({
    required this.dayMeals,
    required this.strings,
    required this.onLogMealTap,
    required this.onDeleteMeal,
  });

  final DayMeals dayMeals;
  final AppStrings strings;
  final VoidCallback onLogMealTap;
  final ValueChanged<MealLog> onDeleteMeal;

  static const List<String?> _mealTypeOrder = <String?>[
    'breakfast',
    'lunch',
    'dinner',
    'snack',
    null,
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (dayMeals.entries.isEmpty) {
      return IronCard(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: AppColors.kiwiLime.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.kiwiLime.withValues(alpha: 0.4),
                ),
              ),
              child: const Icon(
                Icons.restaurant_menu_rounded,
                color: AppColors.kiwiLime,
                size: 26,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              strings.noMealsForDateTitle,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              strings.noMealsForDateSubtitle,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
            const SizedBox(height: 18),
            IronButton(
              label: strings.logMealCta,
              icon: Icons.add_rounded,
              expanded: true,
              onPressed: onLogMealTap,
            ),
          ],
        ),
      );
    }

    // Group entries by meal_type while preserving canonical order.
    final grouped = <String?, List<MealLog>>{};
    for (final entry in dayMeals.entries) {
      final normalized =
          entry.mealType != null && entry.mealType!.trim().isNotEmpty
          ? entry.mealType!.trim().toLowerCase()
          : null;
      grouped.putIfAbsent(normalized, () => <MealLog>[]).add(entry);
    }

    final orderedKeys = <String?>[
      for (final key in _mealTypeOrder)
        if (grouped.containsKey(key)) key,
      for (final key in grouped.keys)
        if (!_mealTypeOrder.contains(key)) key,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.loggedMealsTitle,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              strings.mealsCountLabel(dayMeals.entries.length),
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final groupKey in orderedKeys) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [MealTypeBadge(mealType: groupKey, strings: strings)],
            ),
          ),
          for (final entry in grouped[groupKey]!) ...[
            _MealEntryCard(
              entry: entry,
              strings: strings,
              onDelete: () => onDeleteMeal(entry),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 4),
        ],
      ],
    );
  }
}

class _MealEntryCard extends StatelessWidget {
  const _MealEntryCard({
    required this.entry,
    required this.strings,
    required this.onDelete,
  });

  final MealLog entry;
  final AppStrings strings;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // IMPORTANT: entry.nutrition is already scaled to quantity_g by the backend.
    // Display it directly without any client-side multiplication.
    final scaled = entry.nutrition;

    return IronCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.food.displayName(isArabic: strings.isArabic),
                      textDirection: contentDirection(
                        entry.food.displayName(isArabic: strings.isArabic),
                      ),
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          '${formatMacroValue(entry.quantityG)} ${strings.unitGram}',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.secondaryGray,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '•',
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${formatMacroValue(scaled.calories)} ${strings.unitKcal}',
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.kiwiLime,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: strings.deleteMealTooltip,
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppColors.secondaryGray,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: MacroMetricTile(
                  label: strings.proteinLabel,
                  value:
                      '${formatMacroValue(scaled.proteinG)} ${strings.unitGram}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MacroMetricTile(
                  label: strings.carbsLabel,
                  value:
                      '${formatMacroValue(scaled.carbsG)} ${strings.unitGram}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MacroMetricTile(
                  label: strings.fatLabel,
                  value: '${formatMacroValue(scaled.fatG)} ${strings.unitGram}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NutritionErrorCard extends StatelessWidget {
  const _NutritionErrorCard({
    super.key,
    required this.error,
    required this.strings,
    required this.onRetry,
  });

  final Object error;
  final AppStrings strings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = error is ApiException
        ? (error as ApiException).localizedMessage(strings)
        : strings.errorForStatus(null);
    return IronCard(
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
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
