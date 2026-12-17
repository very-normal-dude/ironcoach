import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/exercise.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_tour_provider.dart';
import '../../settings/application/settings_provider.dart';
import '../../workouts/application/workouts_providers.dart';
import '../../workouts/presentation/workout_widgets.dart';
import '../application/progress_providers.dart';
import 'progress_body_tab.dart';
import 'progress_widgets.dart';

enum _ProgressTab { overview, body, lifts }

/// Progress & Statistics dashboard organized into 3 tabs:
/// - `Overview`: Activity & Consistency heatmap (metric switcher) + Muscle Volume
/// - `Body`: Local Body Weight log + trend chart + 1RM/BMI/Calorie calculators
/// - `Lifts`: Exercise 1RM Progress inspector (`GET /exercises/{id}/progress`)
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  late _ProgressTab _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = ref.read(authProvider).isGuest
        ? _ProgressTab.body
        : _ProgressTab.overview;
  }

  Future<void> _refresh() async {
    if (ref.read(authProvider).isGuest) return;
    final selectedExercise = ref.read(selectedProgressExerciseProvider);
    ref.invalidate(activityStatsProvider);
    ref.invalidate(muscleVolumeStatsProvider);
    ref.invalidate(workoutHistoryProvider);
    if (selectedExercise != null) {
      ref.invalidate(exerciseProgressProvider(selectedExercise.id));
    }
    try {
      await Future.wait<dynamic>([
        ref.read(activityStatsProvider.future),
        ref.read(muscleVolumeStatsProvider.future),
        if (selectedExercise != null)
          ref.read(exerciseProgressProvider(selectedExercise.id).future),
      ]);
    } catch (_) {
      // Errors are rendered cleanly inside each section card.
    }
  }

  Future<void> _openExercisePicker() async {
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => const ProgressExercisePickerSheet(),
    );
    if (picked != null) {
      ref.read(selectedProgressExerciseProvider.notifier).state = picked;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              key: ref.read(walkthroughTargetsProvider).progressAreaKey,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.navProgress,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    strings.progressSubtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.charcoal,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.subtleBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ProgressTabButton(
                        label: strings.progressTabOverview,
                        selected: _activeTab == _ProgressTab.overview,
                        onTap: () {
                          if (_activeTab != _ProgressTab.overview) {
                            SoundService.instance.playTap();
                          }
                          setState(() => _activeTab = _ProgressTab.overview);
                          if (isGuest) {
                            showGuestAuthGateModal(context, ref);
                          }
                        },
                      ),
                    ),
                    Expanded(
                      child: _ProgressTabButton(
                        label: strings.progressTabBody,
                        selected: _activeTab == _ProgressTab.body,
                        onTap: () {
                          if (_activeTab != _ProgressTab.body) {
                            SoundService.instance.playTap();
                          }
                          setState(() => _activeTab = _ProgressTab.body);
                        },
                      ),
                    ),
                    Expanded(
                      child: _ProgressTabButton(
                        label: strings.progressTabLifts,
                        selected: _activeTab == _ProgressTab.lifts,
                        onTap: () {
                          if (_activeTab != _ProgressTab.lifts) {
                            SoundService.instance.playTap();
                          }
                          setState(() => _activeTab = _ProgressTab.lifts);
                          if (isGuest) {
                            showGuestAuthGateModal(context, ref);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.kiwiLime,
                backgroundColor: AppColors.charcoal,
                onRefresh: _refresh,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchInCurve: Curves.easeOutCubic,
                  child: KeyedSubtree(
                    key: ValueKey<_ProgressTab>(_activeTab),
                    child: switch (_activeTab) {
                      _ProgressTab.overview =>
                        isGuest
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  4,
                                  20,
                                  28,
                                ),
                                children: [
                                  GuestLockedSectionCard(
                                    strings: strings,
                                    icon: Icons.analytics_outlined,
                                    title: strings.guestProgressLockedTitle,
                                    subtitle:
                                        strings.guestProgressLockedSubtitle,
                                    onSignInTap: () =>
                                        exitGuestAndOpenAuth(context, ref),
                                    secondaryLabel:
                                        strings.guestOpenCalculatorsCta,
                                    secondaryIcon: Icons.calculate_outlined,
                                    onSecondaryTap: () => setState(
                                      () => _activeTab = _ProgressTab.body,
                                    ),
                                  ),
                                ],
                              )
                            : ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  4,
                                  20,
                                  28,
                                ),
                                children: [
                                  _ActivityConsistencyCard(strings: strings),
                                  const SizedBox(height: 14),
                                  _MuscleVolumeCard(strings: strings),
                                ],
                              ),
                      _ProgressTab.body => ProgressBodyTab(strings: strings),
                      _ProgressTab.lifts =>
                        isGuest
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  4,
                                  20,
                                  28,
                                ),
                                children: [
                                  GuestLockedSectionCard(
                                    strings: strings,
                                    icon: Icons.trending_up_rounded,
                                    title: strings.guestProgressLockedTitle,
                                    subtitle:
                                        strings.guestProgressLockedSubtitle,
                                    onSignInTap: () =>
                                        exitGuestAndOpenAuth(context, ref),
                                    secondaryLabel:
                                        strings.guestOpenCalculatorsCta,
                                    secondaryIcon: Icons.calculate_outlined,
                                    onSecondaryTap: () => setState(
                                      () => _activeTab = _ProgressTab.body,
                                    ),
                                  ),
                                ],
                              )
                            : ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  4,
                                  20,
                                  28,
                                ),
                                children: [
                                  _ExerciseProgressInspectorCard(
                                    strings: strings,
                                    onPickExercise: _openExercisePicker,
                                  ),
                                ],
                              ),
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressTabButton extends StatelessWidget {
  const _ProgressTabButton({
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
      pressedScale: 0.965,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.kiwiLime : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected
                      ? AppColors.nearBlack
                      : AppColors.secondaryGray,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityConsistencyCard extends ConsumerWidget {
  const _ActivityConsistencyCard({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final windowDays = ref.watch(activityWindowDaysProvider);
    final heatmapMetric = ref.watch(heatmapMetricProvider);
    final activityAsync = ref.watch(activityStatsProvider);
    final today = ref.watch(streakTodayProvider);
    final freeze = ref.watch(streakFreezeProvider);

    return IronCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.grid_view_rounded,
                    color: AppColors.kiwiLime,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      strings.activityConsistencyTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final days in kActivityWindowOptions)
                    ProgressWindowChip(
                      label: strings.daysWindowLabel(days),
                      selected: windowDays == days,
                      onTap: () =>
                          ref.read(activityWindowDaysProvider.notifier).state =
                              days,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutCubic,
            child: activityAsync.when(
              loading: () => Padding(
                key: const ValueKey<String>('activity_loading'),
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: IronLoader(message: strings.loading),
              ),
              error: (error, _) => Column(
                key: const ValueKey<String>('activity_error'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IronErrorBanner(
                    message: error is ApiException
                        ? error.localizedMessage(strings)
                        : strings.errorForStatus(null),
                  ),
                  const SizedBox(height: 12),
                  IronButton(
                    label: strings.retry,
                    icon: Icons.refresh_rounded,
                    variant: IronButtonVariant.secondary,
                    expanded: true,
                    onPressed: () => ref.invalidate(activityStatsProvider),
                  ),
                ],
              ),
              data: (rawActivity) {
                final summary = buildActivityTimelineSummary(
                  rawActivity,
                  windowDays,
                  anchorDate: today,
                );
                return Column(
                  key: ValueKey<String>('activity_data_$windowDays'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ActivitySummaryTile(
                            label: strings.workoutsCountLabel,
                            value: summary.totalWorkouts.toString(),
                            accentColor: AppColors.kiwiLime,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ActivitySummaryTile(
                            label: strings.activeDaysLabel,
                            value: strings.activeDaysOfWindow(
                              summary.activeDays,
                              summary.days,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ActivitySummaryTile(
                            label: strings.totalSetsLabel,
                            value: summary.totalSets.toString(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ActivitySummaryTile(
                            label: strings.totalVolumeLabel,
                            value:
                                '${formatWeightValue(summary.totalVolumeKg)} ${strings.unitKg}',
                            accentColor: AppColors.electricBlue,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (final metric in HeatmapMetric.values) ...[
                          if (metric != HeatmapMetric.workouts)
                            const SizedBox(width: 6),
                          Expanded(
                            child: _HeatmapMetricChip(
                              label: switch (metric) {
                                HeatmapMetric.workouts =>
                                  strings.heatmapMetricWorkouts,
                                HeatmapMetric.sets => strings.heatmapMetricSets,
                                HeatmapMetric.volumeKg =>
                                  strings.heatmapMetricVolume,
                              },
                              selected: heatmapMetric == metric,
                              onTap: () =>
                                  ref
                                          .read(heatmapMetricProvider.notifier)
                                          .state =
                                      metric,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    ActivityHeatmapGrid(
                      summary: summary,
                      strings: strings,
                      metric: heatmapMetric,
                      protectedDates: freeze.protectedDates,
                    ),
                    if (rawActivity.isEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        strings.activityEmptySubtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HeatmapMetricChip extends StatelessWidget {
  const _HeatmapMetricChip({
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.kiwiLime : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected
                      ? AppColors.nearBlack
                      : AppColors.secondaryGray,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MuscleVolumeCard extends ConsumerWidget {
  const _MuscleVolumeCard({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final windowDays = ref.watch(muscleVolumeWindowDaysProvider);
    final volumeAsync = ref.watch(muscleVolumeStatsProvider);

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
                  strings.muscleVolumeTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final days in kMuscleVolumeWindowOptions)
                    ProgressWindowChip(
                      label: strings.daysWindowLabel(days),
                      selected: windowDays == days,
                      onTap: () =>
                          ref
                                  .read(muscleVolumeWindowDaysProvider.notifier)
                                  .state =
                              days,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          volumeAsync.when(
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: IronLoader(message: strings.loading),
            ),
            error: (error, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IronErrorBanner(
                  message: error is ApiException
                      ? error.localizedMessage(strings)
                      : strings.errorForStatus(null),
                ),
                const SizedBox(height: 12),
                IronButton(
                  label: strings.retry,
                  icon: Icons.refresh_rounded,
                  variant: IronButtonVariant.secondary,
                  expanded: true,
                  onPressed: () => ref.invalidate(muscleVolumeStatsProvider),
                ),
              ],
            ),
            data: (items) {
              if (items.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.nearBlack,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.subtleBorder),
                  ),
                  child: Column(
                    children: [
                      Text(
                        strings.muscleVolumeEmptyTitle,
                        textAlign: TextAlign.center,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.muscleVolumeEmptySubtitle,
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return MuscleVolumeChartSection(items: items, strings: strings);
            },
          ),
        ],
      ),
    );
  }
}

class _ExerciseProgressInspectorCard extends ConsumerWidget {
  const _ExerciseProgressInspectorCard({
    required this.strings,
    required this.onPickExercise,
  });

  final AppStrings strings;
  final VoidCallback onPickExercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final selectedExercise = ref.watch(selectedProgressExerciseProvider);
    final quickExercises = ref.watch(progressQuickExercisesProvider);

    return IronCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.trending_up_rounded,
                color: AppColors.kiwiLime,
                size: 19,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.exerciseProgressTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: onPickExercise,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  selectedExercise == null
                      ? strings.selectExerciseButton
                      : strings.changeExerciseButton,
                ),
              ),
            ],
          ),
          if (quickExercises.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              strings.recentExercisesLabel,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: quickExercises.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final exercise = quickExercises[index];
                  final isSelected = selectedExercise?.id == exercise.id;
                  return IronTactile(
                    pressedScale: 0.95,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () =>
                            ref
                                    .read(
                                      selectedProgressExerciseProvider.notifier,
                                    )
                                    .state =
                                exercise,
                        borderRadius: BorderRadius.circular(999),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.kiwiLime.withValues(alpha: 0.16)
                                : AppColors.nearBlack,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.kiwiLime
                                  : AppColors.subtleBorder,
                            ),
                          ),
                          child: Directionality(
                            textDirection:
                                strings.isArabic && exercise.nameAr != null
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                            child: Text(
                              exercise.localizedName(strings.isArabic),
                              style: textTheme.labelSmall?.copyWith(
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
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (selectedExercise == null)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.nearBlack,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.subtleBorder),
              ),
              child: Column(
                children: [
                  Text(
                    strings.exerciseProgressEmptyPrompt,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                  const SizedBox(height: 12),
                  IronButton(
                    label: strings.selectExerciseButton,
                    icon: Icons.fitness_center_rounded,
                    variant: IronButtonVariant.secondary,
                    onPressed: onPickExercise,
                  ),
                ],
              ),
            )
          else
            _SelectedExerciseProgressBody(
              exercise: selectedExercise,
              strings: strings,
            ),
        ],
      ),
    );
  }
}

class _SelectedExerciseProgressBody extends ConsumerWidget {
  const _SelectedExerciseProgressBody({
    required this.exercise,
    required this.strings,
  });

  final Exercise exercise;
  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final progressAsync = ref.watch(exerciseProgressProvider(exercise.id));

    return progressAsync.when(
      loading: () => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: IronLoader(message: strings.loading),
      ),
      error: (error, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IronErrorBanner(
            message: error is ApiException
                ? error.localizedMessage(strings)
                : strings.errorForStatus(null),
          ),
          const SizedBox(height: 10),
          IronButton(
            label: strings.retry,
            variant: IronButtonVariant.secondary,
            expanded: true,
            onPressed: () =>
                ref.invalidate(exerciseProgressProvider(exercise.id)),
          ),
        ],
      ),
      data: (points) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Directionality(
                    textDirection: strings.isArabic && exercise.nameAr != null
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Text(
                      exercise.localizedName(strings.isArabic),
                      textAlign: TextAlign.start,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (points.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '${points.last.bestEstimated1rmKg.toStringAsFixed(1)} ${strings.unitKg}',
                      style: textTheme.labelLarge?.copyWith(
                        color: AppColors.kiwiLime,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            if (points.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.nearBlack,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.subtleBorder),
                ),
                child: Text(
                  strings.exerciseProgressNoPoints,
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
              )
            else
              ExerciseOneRmLineChart(points: points, strings: strings),
          ],
        );
      },
    );
  }
}
