import 'dart:typed_data';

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
import '../../../core/widgets/iron_logo.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_profile_avatar.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/ai_coach.dart';
import '../../../data/models/training_plan.dart';
import '../../../data/models/workout.dart';
import '../../auth/application/auth_provider.dart';
import '../../coach/application/coach_providers.dart';
import '../../profile/application/profile_avatar_provider.dart';
import '../application/home_dashboard_provider.dart';
import '../application/home_plan_provider.dart';
import '../../workouts/application/active_workout_provider.dart';
import 'home_coach_centerpiece.dart';
import 'home_plan_widgets.dart';

/// Main athlete dashboard showing greeting, goal, real API summaries, and quick access.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(homeDashboardProvider);
    ref.invalidate(yearlyActivityProvider);
    ref.invalidate(dailyAdviceProvider);
    try {
      await ref.read(homeDashboardProvider.future);
    } catch (_) {
      // Error state is handled declaratively by AsyncValue.when.
    }
  }

  Future<void> _openWeeklySchedule(AppStrings strings, int weekday) async {
    if (ref.read(authProvider).isGuest) {
      await showGuestAuthGateModal(context, ref);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) =>
          WeeklyScheduleSheet(strings: strings, initialWeekday: weekday),
    );
  }

  Future<void> _openTemplatePicker(AppStrings strings) async {
    if (ref.read(authProvider).isGuest) {
      await showGuestAuthGateModal(context, ref);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => StarterTemplatePickerSheet(strings: strings),
    );
  }

  void _launchTemplate(WorkoutTemplate? template) {
    if (ref.read(authProvider).isGuest) {
      showGuestAuthGateModal(context, ref);
      return;
    }
    if (template != null) {
      final strings = AppStrings.forLocale(ref.read(localeProvider));
      showStarterTemplateDetailSheet(
        context,
        template: template,
        strings: strings,
      );
      return;
    }
    context.push(AppRoutes.logWorkout);
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final authState = ref.watch(authProvider);
    final avatarState = ref.watch(profileAvatarProvider);
    final schedule = ref.watch(weeklyScheduleProvider);
    final streak = ref.watch(workoutStreakProvider);
    final dashboardAsync = ref.watch(homeDashboardSummaryProvider);
    final active = ref.watch(activeWorkoutSessionProvider);
    final resume =
        !authState.isGuest &&
        active != null &&
        (active.exercises.isNotEmpty ||
            active.hasRecordedProgress ||
            active.isPaused);
    final adviceState = ref.watch(coachAdviceProvider);
    final dailyAdvice = ref.watch(dailyAdviceProvider).valueOrNull;
    final summary = dashboardAsync.valueOrNull;
    final todayTemplate =
        summary?.todayTemplate ??
        schedule.templateForWeekday(DateTime.now().weekday);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.kiwiLime,
          backgroundColor: AppColors.charcoal,
          onRefresh: _refresh,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _HomeHeader(
                      isGuest: authState.isGuest,
                      displayName: authState.displayName,
                      goalLabel: strings.translateGoal(authState.user?.goal),
                      avatarBytes: avatarState.bytes,
                      strings: strings,
                      onProfileTap: () => context.push(AppRoutes.profile),
                      onSettingsTap: () => context.push(AppRoutes.settings),
                      onGuestBadgeTap: () =>
                          showGuestAuthGateModal(context, ref),
                    ),
                    const SizedBox(height: 16),
                    TodayPlanCard(
                      todayTemplate: todayTemplate,
                      completedToday: summary?.completedToday ?? false,
                      todayWorkoutsCount: summary?.todayWorkoutsCount ?? 0,
                      nextWorkout: summary?.nextWorkout,
                      strings: strings,
                      resume: resume,
                      onStartQuickLog: resume
                          ? () => context.push(AppRoutes.logWorkout)
                          : () => _launchTemplate(todayTemplate),
                      onChooseDifferent: () => _openTemplatePicker(strings),
                    ),
                    const SizedBox(height: 18),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      switchInCurve: Curves.easeOutCubic,
                      child: dashboardAsync.when(
                        loading: () => Padding(
                          key: const ValueKey<String>('home_loading'),
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: IronLoader(
                            skeleton: true,
                            message: strings.loading,
                          ),
                        ),
                        error: (error, _) => _DashboardErrorCard(
                          key: const ValueKey<String>('home_error'),
                          strings: strings,
                          error: error,
                          onRetry: _refresh,
                        ),
                        data: (summary) => _TodayNutritionCard(
                          onLog: authState.isGuest
                              ? () => showGuestAuthGateModal(context, ref)
                              : () => context.push(AppRoutes.logMeal),
                          summary: summary,
                          strings: strings,
                          onTap: () => context.go(AppRoutes.nutrition),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    HomeCoachCenterpieceCard(
                      strings: strings,
                      isGuest: authState.isGuest,
                      summary: summary,
                      todayTemplate: todayTemplate,
                      adviceState: adviceState,
                      dailyRecommendation: dailyAdvice,
                      onOpenCoach: () => context.go(AppRoutes.coach),
                      onDailyRecommendationAction: (rec) {
                        if (authState.isGuest) {
                          showGuestAuthGateModal(context, ref);
                          return;
                        }
                        switch (rec.kind) {
                          case DailyRecommendationKind.getStarted:
                          case DailyRecommendationKind.logWorkout:
                            if (todayTemplate != null &&
                                !(summary?.completedToday ?? false)) {
                              _launchTemplate(todayTemplate);
                            } else {
                              context.push(AppRoutes.logWorkout);
                            }
                          case DailyRecommendationKind.logMeal:
                            context.push(AppRoutes.logMeal);
                          case DailyRecommendationKind.reviewDay:
                            context.go(AppRoutes.progress);
                        }
                      },
                      onTrainingAction: () {
                        if (authState.isGuest) {
                          context.go(AppRoutes.workouts);
                        } else if (todayTemplate != null &&
                            !(summary?.completedToday ?? false)) {
                          _launchTemplate(todayTemplate);
                        } else {
                          context.go(AppRoutes.workouts);
                        }
                      },
                      onNutritionAction: () {
                        if (authState.isGuest) {
                          showGuestAuthGateModal(context, ref);
                        } else {
                          context.go(AppRoutes.nutrition);
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    HomeWeeklyStrip(
                      schedule: schedule,
                      weeklyActivity: summary?.data.weeklyActivity ?? const [],
                      strings: strings,
                      onOpenSchedule: (day) =>
                          _openWeeklySchedule(strings, day),
                    ),
                    const SizedBox(height: 14),
                    WorkoutStreakCard(
                      streak: streak,
                      strings: strings,
                      onTapSettings: () => context.push(AppRoutes.settings),
                    ),
                    const SizedBox(height: 18),
                    if (summary != null) ...[
                      if (!authState.isGuest) ...[
                        _GoalProgressCard(
                          summary: summary,
                          strings: strings,
                          onTap: summary.targets == null
                              ? () => context.push(AppRoutes.profile)
                              : () => context.go(AppRoutes.progress),
                        ),
                        const SizedBox(height: 14),
                      ],
                      _WeeklyActivityCard(
                        data: summary.data,
                        strings: strings,
                        onTap: authState.isGuest
                            ? () => showGuestAuthGateModal(context, ref)
                            : () => context.go(AppRoutes.progress),
                      ),
                      const SizedBox(height: 14),
                      _RecentWorkoutsCard(
                        onLog: () => _launchTemplate(null),
                        workouts: summary.data.recentWorkouts,
                        strings: strings,
                        onTap: authState.isGuest
                            ? () => showGuestAuthGateModal(context, ref)
                            : () => context.go(AppRoutes.workouts),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Text(
                      strings.quickActionsTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    HomeMainSectionsGrid(strings: strings),
                    const SizedBox(height: 18),
                    StarterTemplatesStrip(
                      strings: strings,
                      onSelectTemplate: _launchTemplate,
                    ),
                    const SizedBox(height: 16),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.isGuest,
    required this.displayName,
    required this.goalLabel,
    required this.avatarBytes,
    required this.strings,
    required this.onProfileTap,
    required this.onSettingsTap,
    required this.onGuestBadgeTap,
  });

  final bool isGuest;
  final String? displayName;
  final String goalLabel;
  final List<int>? avatarBytes;
  final AppStrings strings;
  final VoidCallback onProfileTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onGuestBadgeTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IronLogo(size: 32, showGlow: false),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isGuest
                          ? strings.guestGreeting
                          : strings.welcomeBackUser(displayName),
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (isGuest)
                GuestModeBadge(strings: strings, onTap: onGuestBadgeTap)
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.charcoal,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColors.kiwiLime.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.kiwiLime,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          goalLabel,
                          style: textTheme.labelMedium?.copyWith(
                            color: AppColors.offWhite,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        IronTactile(
          pressedScale: 0.94,
          child: IconButton(
            tooltip: strings.settingsTitle,
            onPressed: onSettingsTap,
            icon: const Icon(Icons.settings_outlined),
            color: AppColors.offWhite,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.charcoal,
              padding: const EdgeInsets.all(11),
              side: const BorderSide(color: AppColors.subtleBorder),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IronTactile(
          pressedScale: 0.94,
          child: Tooltip(
            message: strings.navProfile,
            child: Semantics(
              button: true,
              label: strings.navProfile,
              child: InkWell(
                onTap: onProfileTap,
                borderRadius: BorderRadius.circular(999),
                child: IronProfileAvatar(
                  bytes: avatarBytes == null
                      ? null
                      : Uint8List.fromList(avatarBytes!),
                  size: 46,
                  ringWidth: 1.6,
                  displayName: displayName,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DashboardErrorCard extends StatelessWidget {
  const _DashboardErrorCard({
    super.key,
    required this.strings,
    required this.error,
    required this.onRetry,
  });

  final AppStrings strings;
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message = error is ApiException
        ? (error as ApiException).localizedMessage(strings)
        : strings.dashboardLoadError;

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

class _TodayNutritionCard extends StatelessWidget {
  const _TodayNutritionCard({
    required this.summary,
    required this.strings,
    required this.onTap,
    required this.onLog,
  });

  final HomeDashboardSummary summary;
  final AppStrings strings;
  final VoidCallback onTap;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final totals = summary.data.todayMeals.totals;
    final mealCount = summary.data.todayMeals.entries.length;
    final targets = summary.targets;
    final remaining = summary.remainingCalories;
    final isOver = summary.isOverCalorieTarget;

    return IronCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                  strings.todayNutritionTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                mealCount == 0
                    ? '—'
                    : '${totals.calories.round()} ${strings.unitKcal}',
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.kiwiLime,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  mealCount == 0
                      ? strings.noMealsToday
                      : strings.mealsLoggedCount(mealCount),
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
              ),
              if (targets != null && remaining != null)
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      isOver
                          ? strings.caloriesOverValue(remaining.abs())
                          : strings.caloriesRemainingValue(remaining),
                      maxLines: 1,
                      style: textTheme.labelMedium?.copyWith(
                        color: isOver ? AppColors.errorRed : AppColors.offWhite,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (mealCount == 0)
            TextButton.icon(
              onPressed: onLog,
              icon: const Icon(Icons.restaurant_menu_rounded),
              label: Text(strings.firstMealAction),
            ),
          if (targets != null) ...[
            const SizedBox(height: 6),
            Text(
              strings.proteinLeft(
                (targets.proteinTargetG - totals.proteinG)
                    .clamp(0, double.infinity)
                    .round(),
              ),
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: summary.calorieProgress,
                minHeight: 7,
                backgroundColor: AppColors.nearBlack,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isOver ? AppColors.errorRed : AppColors.kiwiLime,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '${strings.calorieTargetLabel}: ${targets.calorieTarget} ${strings.unitKcal}',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
                const Spacer(),
                if (mealCount > 0)
                  Text(
                    '${(summary.calorieProgress * 100).round()}%',
                    style: textTheme.labelSmall?.copyWith(
                      color: isOver ? AppColors.errorRed : AppColors.kiwiLime,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MacroPill(
                  label: strings.proteinLabel,
                  value: mealCount == 0
                      ? '—'
                      : '${totals.proteinG.toStringAsFixed(0)} ${strings.unitGram}',
                  targetText: targets == null
                      ? null
                      : '${strings.targetPrefix} ${targets.proteinTargetG} ${strings.unitGram}',
                  progress: targets == null || mealCount == 0
                      ? null
                      : summary.proteinProgress,
                  progressColor: AppColors.kiwiLime,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroPill(
                  label: strings.carbsLabel,
                  value: mealCount == 0
                      ? '—'
                      : '${totals.carbsG.toStringAsFixed(0)} ${strings.unitGram}',
                  targetText: targets == null
                      ? null
                      : '${strings.targetPrefix} ${targets.carbsTargetG} ${strings.unitGram}',
                  progress: targets == null || mealCount == 0
                      ? null
                      : summary.carbsProgress,
                  progressColor: AppColors.electricBlue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MacroPill(
                  label: strings.fatLabel,
                  value: mealCount == 0
                      ? '—'
                      : '${totals.fatG.toStringAsFixed(0)} ${strings.unitGram}',
                  targetText: targets == null
                      ? null
                      : '${strings.targetPrefix} ${targets.fatTargetG} ${strings.unitGram}',
                  progress: targets == null || mealCount == 0
                      ? null
                      : summary.fatProgress,
                  progressColor: AppColors.offWhite,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MacroPill extends StatelessWidget {
  const _MacroPill({
    required this.label,
    required this.value,
    this.targetText,
    this.progress,
    this.progressColor = AppColors.kiwiLime,
  });

  final String label;
  final String value;
  final String? targetText;
  final double? progress;
  final Color progressColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              maxLines: 1,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              maxLines: 1,
              style: textTheme.labelLarge?.copyWith(
                color: AppColors.offWhite,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (targetText != null) ...[
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                targetText!,
                maxLines: 1,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.secondaryGray,
                  fontSize: 10,
                ),
              ),
            ),
          ],
          if (progress != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: AppColors.charcoal,
                valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GoalProgressCard extends StatelessWidget {
  const _GoalProgressCard({
    required this.summary,
    required this.strings,
    required this.onTap,
  });

  final HomeDashboardSummary summary;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pct = (summary.goalProgressScore * 100).round();
    final targets = summary.targets;
    final totals = summary.data.todayMeals.totals;
    final weightValue = summary.currentWeightKg;
    final weightLabel = weightValue == null
        ? '—'
        : '${weightValue % 1 == 0 ? weightValue.toStringAsFixed(0) : weightValue.toStringAsFixed(1)} ${strings.unitKg}';

    return IronCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.flag_rounded,
                color: AppColors.kiwiLime,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.goalProgressTitle,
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
                  color: AppColors.kiwiLime.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.kiwiLime.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  strings.goalProgressPercent(pct),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.kiwiLime,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            strings.translateGoal(summary.goal),
            style: textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryGray,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: summary.goalProgressScore,
              minHeight: 7,
              backgroundColor: AppColors.nearBlack,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.kiwiLime,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActivityStatTile(
                  label: strings.weeklyWorkoutsProgressLabel,
                  value: strings.goalProgressRatio(
                    summary.completedWeeklyWorkouts,
                    summary.plannedWeeklyWorkouts,
                  ),
                  accentColor: AppColors.kiwiLime,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActivityStatTile(
                  label: strings.dailyProteinTargetLabel,
                  value: targets == null
                      ? '${totals.proteinG.round()} ${strings.unitGram}'
                      : '${totals.proteinG.round()}/${targets.proteinTargetG} ${strings.unitGram}',
                  accentColor: AppColors.electricBlue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActivityStatTile(
                  label: strings.currentWeightLabel,
                  value: weightLabel,
                ),
              ),
            ],
          ),
          if (targets == null) ...[
            const SizedBox(height: 10),
            Text(
              strings.completeMetricsForTargetsHint,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.electricBlue,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeeklyActivityCard extends StatelessWidget {
  const _WeeklyActivityCard({
    required this.data,
    required this.strings,
    required this.onTap,
  });

  final HomeDashboardData data;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.show_chart_rounded,
                color: AppColors.electricBlue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.weeklyActivityTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _ActivityStatTile(
                  label: strings.workoutsCountLabel,
                  value: data.weeklyWorkoutCount.toString(),
                  accentColor: AppColors.kiwiLime,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActivityStatTile(
                  label: strings.activeDaysLabel,
                  value: '${data.weeklyActiveDays}/7',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActivityStatTile(
                  label: strings.totalSetsLabel,
                  value: data.weeklyTotalSets.toString(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActivityStatTile(
                  label: strings.totalVolumeLabel,
                  value:
                      '${data.weeklyTotalVolumeKg.round()} ${strings.unitKg}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActivityStatTile extends StatelessWidget {
  const _ActivityStatTile({
    required this.label,
    required this.value,
    this.accentColor = AppColors.offWhite,
  });

  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              maxLines: 1,
              style: textTheme.titleSmall?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              maxLines: 1,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryGray,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentWorkoutsCard extends StatelessWidget {
  const _RecentWorkoutsCard({
    required this.workouts,
    required this.strings,
    required this.onTap,
    required this.onLog,
  });

  final List<Workout> workouts;
  final AppStrings strings;
  final VoidCallback onTap;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fitness_center_rounded,
                color: AppColors.kiwiLime,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.recentWorkoutsTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (workouts.isEmpty) ...[
            Text(
              strings.noWorkoutsYet,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
            TextButton.icon(
              onPressed: onLog,
              icon: const Icon(Icons.fitness_center_rounded),
              label: Text(strings.firstWorkoutAction),
            ),
          ] else
            Column(
              children: [
                for (var i = 0; i < workouts.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _WorkoutRow(workout: workouts[i], strings: strings),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.workout, required this.strings});

  final Workout workout;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasPr = workout.sets.any((s) => s.isPr);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    workout.date,
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.offWhite,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (workout.notes != null &&
                    workout.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    workout.notes!.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasPr) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.kiwiLime.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.kiwiLime.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                strings.prBadge,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.kiwiLime,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            strings.setsCount(workout.sets.length),
            style: textTheme.labelMedium?.copyWith(
              color: AppColors.secondaryGray,
            ),
          ),
        ],
      ),
    );
  }
}
