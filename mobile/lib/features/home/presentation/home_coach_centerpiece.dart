import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_coach_robot_icon.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/ai_coach.dart';
import '../../../data/models/training_plan.dart';
import '../../coach/application/coach_providers.dart';
import '../application/home_dashboard_provider.dart';

/// Compact daily advice with optional detailed actions.
class HomeCoachCenterpieceCard extends StatefulWidget {
  const HomeCoachCenterpieceCard({
    super.key,
    required this.strings,
    required this.isGuest,
    required this.summary,
    required this.todayTemplate,
    required this.adviceState,
    this.dailyRecommendation,
    required this.onOpenCoach,
    required this.onTrainingAction,
    required this.onNutritionAction,
    this.onDailyRecommendationAction,
  });

  final AppStrings strings;
  final bool isGuest;
  final HomeDashboardSummary? summary;
  final WorkoutTemplate? todayTemplate;
  final CoachAdviceState adviceState;
  final DailyRecommendation? dailyRecommendation;
  final VoidCallback onOpenCoach;
  final VoidCallback onTrainingAction;
  final VoidCallback onNutritionAction;
  final ValueChanged<DailyRecommendation>? onDailyRecommendationAction;

  @override
  State<HomeCoachCenterpieceCard> createState() =>
      _HomeCoachCenterpieceCardState();
}

class _HomeCoachCenterpieceCardState extends State<HomeCoachCenterpieceCard> {
  bool _expanded = false;

  String _trainingRecommendationText(AppStrings strings) {
    final summary = widget.summary;
    final today = widget.todayTemplate;
    if (summary?.completedToday ?? false) {
      return strings.homeRecWorkoutDone;
    }
    if (today != null) {
      return strings.homeRecWorkoutToday(
        today.title(isArabic: strings.isArabic),
      );
    }
    final next = summary?.nextWorkout;
    if (next != null) {
      return strings.homeRecWorkoutNext(
        next.template.title(isArabic: strings.isArabic),
      );
    }
    return strings.homeRecWorkoutStart;
  }

  ({String label, String text, IconData icon, VoidCallback onTap})
  _secondaryRecommendation(AppStrings strings) {
    final advice = widget.adviceState.result?.advice.trim();
    if (!widget.isGuest && advice != null && advice.isNotEmpty) {
      final normalized = advice.replaceAll(RegExp(r'\s+'), ' ').trim();
      final firstSentenceMatch = RegExp(
        r'^[^.!؟\n]+[.!؟]?',
      ).firstMatch(normalized);
      final snippet = (firstSentenceMatch?.group(0) ?? normalized).trim();
      return (
        label: widget.adviceState.result!.isMock
            ? strings.demoTextBadge
            : strings.homeRecCoachInsightLabel,
        text: snippet,
        icon: Icons.auto_awesome_rounded,
        onTap: widget.onOpenCoach,
      );
    }

    if (widget.isGuest) {
      return (
        label: strings.homeRecNutritionLabel,
        text: strings.homeRecNutritionGuest,
        icon: Icons.restaurant_rounded,
        onTap: widget.onNutritionAction,
      );
    }

    final summary = widget.summary;
    final targets = summary?.targets;
    final remaining = summary?.remainingCalories;
    if (summary != null && targets != null && remaining != null) {
      if (summary.isOverCalorieTarget) {
        return (
          label: strings.homeRecNutritionLabel,
          text: strings.homeRecNutritionOver(remaining.abs()),
          icon: Icons.restaurant_rounded,
          onTap: widget.onNutritionAction,
        );
      }
      if (summary.proteinProgress < 0.6) {
        return (
          label: strings.homeRecNutritionLabel,
          text: strings.homeRecNutritionProtein(
            remaining,
            targets.proteinTargetG,
          ),
          icon: Icons.restaurant_rounded,
          onTap: widget.onNutritionAction,
        );
      }
      return (
        label: strings.homeRecNutritionLabel,
        text: strings.homeRecNutritionOnTrack(remaining),
        icon: Icons.restaurant_rounded,
        onTap: widget.onNutritionAction,
      );
    }

    return (
      label: strings.homeRecNutritionLabel,
      text: strings.homeRecNutritionEmpty,
      icon: Icons.restaurant_rounded,
      onTap: widget.onNutritionAction,
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final textTheme = Theme.of(context).textTheme;
    final trainingRec = _trainingRecommendationText(strings);
    final secondaryRec = _secondaryRecommendation(strings);

    final dailyRec = widget.dailyRecommendation;

    return IronCard(
      key: const ValueKey<String>('home_ai_coach_centerpiece'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IronCoachRobotIcon(size: 30, active: true),
              const SizedBox(width: 10),
              Expanded(
                child: Text(strings.navAiCoach, style: textTheme.titleMedium),
              ),
              IconButton(
                key: const ValueKey<String>('home_ai_coach_open_btn'),
                tooltip: strings.homeCoachOpenCta,
                onPressed: widget.onOpenCoach,
                icon: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: AppColors.kiwiLime,
                ),
              ),
            ],
          ),
          if (!_expanded)
            Text(
              !widget.isGuest && dailyRec != null
                  ? dailyRec.recommendation
                  : trainingRec,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium,
            ),
          if (_expanded) ...[
            if (!widget.isGuest && dailyRec != null) ...[
              _RecommendationHighlightTile(
                key: const ValueKey<String>('home_daily_recommendation_tile'),
                icon: switch (dailyRec.kind) {
                  DailyRecommendationKind.getStarted =>
                    Icons.rocket_launch_rounded,
                  DailyRecommendationKind.logWorkout =>
                    Icons.fitness_center_rounded,
                  DailyRecommendationKind.logMeal => Icons.restaurant_rounded,
                  DailyRecommendationKind.reviewDay => Icons.fact_check_rounded,
                },
                badge: '${strings.dailyCoachBadgeLabel} · ${dailyRec.title}',
                text: dailyRec.recommendation,
                actionLabel: switch (dailyRec.kind) {
                  DailyRecommendationKind.getStarted =>
                    strings.dailyRecActionGetStarted,
                  DailyRecommendationKind.logWorkout =>
                    strings.dailyRecActionLogWorkout,
                  DailyRecommendationKind.logMeal =>
                    strings.dailyRecActionLogMeal,
                  DailyRecommendationKind.reviewDay =>
                    strings.dailyRecActionReviewDay,
                },
                onTap: () => widget.onDailyRecommendationAction?.call(dailyRec),
              ),
              const SizedBox(height: 8),
            ],
            _RecommendationHighlightTile(
              icon: Icons.fitness_center_rounded,
              badge: strings.homeRecTrainingLabel,
              text: trainingRec,
              onTap: widget.onTrainingAction,
            ),
            const SizedBox(height: 8),
            _RecommendationHighlightTile(
              icon: secondaryRec.icon,
              badge: secondaryRec.label,
              text: secondaryRec.text,
              onTap: secondaryRec.onTap,
            ),
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              label: Text(
                _expanded
                    ? strings.hideCoachDetails
                    : strings.homeRecommendationsTitle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecommendationHighlightTile extends StatelessWidget {
  const _RecommendationHighlightTile({
    super.key,
    required this.icon,
    required this.badge,
    required this.text,
    this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final String badge;
  final String text;
  final String? actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronTactile(
      pressedScale: 0.98,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            SoundService.instance.playTap();
            onTap();
          },
          borderRadius: BorderRadius.circular(14),
          splashColor: AppColors.kiwiLime.withValues(alpha: 0.08),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.charcoalElevated.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.kiwiLime.withValues(alpha: 0.24),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: AppColors.kiwiLime.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 15, color: AppColors.kiwiLime),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        badge,
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.kiwiLime,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        text,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.offWhite.withValues(alpha: 0.92),
                          height: 1.38,
                        ),
                      ),
                      if (actionLabel != null && actionLabel!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          actionLabel!,
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.kiwiLime,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.secondaryGray,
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

/// Elevated 2x2 quick-access grid positioned in the upper Home hierarchy so
/// users can jump immediately to AI Coach, Workouts, Nutrition, and Progress.
class HomeMainSectionsGrid extends StatelessWidget {
  const HomeMainSectionsGrid({super.key, required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final items =
        <
          ({
            Widget iconWidget,
            String title,
            String subtitle,
            String route,
            bool highlight,
          })
        >[
          (
            iconWidget: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.charcoalElevated,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppColors.kiwiLime.withValues(alpha: 0.55),
                ),
                boxShadow: IronGlow.robotBadge,
              ),
              alignment: Alignment.center,
              child: const IronCoachRobotIcon(size: 20, active: true),
            ),
            title: strings.navAiCoach,
            subtitle: strings.quickCoachSubtitle,
            route: AppRoutes.coach,
            highlight: true,
          ),
          (
            iconWidget: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.kiwiLime.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppColors.kiwiLime.withValues(alpha: 0.35),
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.fitness_center_rounded,
                color: AppColors.kiwiLime,
                size: 19,
              ),
            ),
            title: strings.navWorkouts,
            subtitle: strings.quickWorkoutsSubtitle,
            route: AppRoutes.workouts,
            highlight: false,
          ),
          (
            iconWidget: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.kiwiLime.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppColors.kiwiLime.withValues(alpha: 0.35),
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.restaurant_menu_rounded,
                color: AppColors.kiwiLime,
                size: 19,
              ),
            ),
            title: strings.navNutrition,
            subtitle: strings.quickNutritionSubtitle,
            route: AppRoutes.nutrition,
            highlight: false,
          ),
          (
            iconWidget: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.electricBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: AppColors.electricBlue.withValues(alpha: 0.35),
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.show_chart_rounded,
                color: AppColors.electricBlue,
                size: 19,
              ),
            ),
            title: strings.navProgress,
            subtitle: strings.quickProgressSubtitle,
            route: AppRoutes.progress,
            highlight: false,
          ),
        ];

    Widget buildTile(int index) {
      final item = items[index];
      return IronCard(
        elevated: item.highlight,
        borderColor: item.highlight
            ? AppColors.kiwiLime.withValues(alpha: 0.45)
            : null,
        onTap: () => context.go(item.route),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                item.iconWidget,
                const Spacer(),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: item.highlight
                      ? AppColors.kiwiLime
                      : AppColors.secondaryGray,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    item.title,
                    maxLines: 1,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: item.highlight
                          ? AppColors.kiwiLime
                          : AppColors.offWhite,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      key: const ValueKey<String>('home_main_sections_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: buildTile(0)),
              const SizedBox(width: 12),
              Expanded(child: buildTile(1)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: buildTile(2)),
              const SizedBox(width: 12),
              Expanded(child: buildTile(3)),
            ],
          ),
        ),
      ],
    );
  }
}
