import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_coach_robot_icon.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/ai_coach.dart';
import '../../../data/models/training_plan.dart';
import '../../coach/application/coach_providers.dart';
import '../application/home_dashboard_provider.dart';

/// Focal centerpiece on [HomeScreen] featuring a continuous animated Kiwi Lime
/// glowing border frame, the living animated AI Coach avatar, and highlighted
/// Smart Recommendations derived from live user data.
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

class _HomeCoachCenterpieceCardState extends State<HomeCoachCenterpieceCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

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
      final firstSentenceMatch = RegExp(r'^[^.!؟\n]+[.!؟]?').firstMatch(normalized);
      final snippet = (firstSentenceMatch?.group(0) ?? normalized).trim();
      return (
        label: strings.homeRecCoachInsightLabel,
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

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _glowController,
        builder: (context, child) {
          final t = _glowController.value;
          final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
          final sweepAngle = t * 2 * math.pi;

          return Container(
            key: const ValueKey<String>('home_ai_coach_centerpiece'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: AppColors.kiwiLime.withValues(
                    alpha: 0.14 + 0.12 * pulse,
                  ),
                  blurRadius: 22 + 10 * pulse,
                  spreadRadius: -2,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.52),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: CustomPaint(
              foregroundPainter: _AnimatedGlowBorderPainter(
                angle: sweepAngle,
                pulse: pulse,
                borderRadius: 26,
              ),
              child: child,
            ),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.charcoal,
            borderRadius: BorderRadius.circular(26),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: Stack(
              children: [
                // Subtle corner Kiwi Lime glow (RTL-aware).
                PositionedDirectional(
                  top: -64,
                  start: -46,
                  width: 190,
                  height: 190,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.kiwiLime.withValues(alpha: 0.17),
                            AppColors.kiwiLime.withValues(alpha: 0.04),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(
                  bottom: -74,
                  end: -48,
                  width: 180,
                  height: 180,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            AppColors.kiwiLime.withValues(alpha: 0.10),
                            AppColors.electricBlue.withValues(alpha: 0.04),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: () {
                              SoundService.instance.playTap();
                              widget.onOpenCoach();
                            },
                            child: const LivingAiCoachAvatar(
                              size: 56,
                              iconSize: 30,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      strings.navAiCoach,
                                      style: textTheme.titleMedium?.copyWith(
                                        color: AppColors.offWhite,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.kiwiLime.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: AppColors.kiwiLime.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(
                                              color: AppColors.kiwiLime,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            strings.homeCoachLiveBadge,
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                                  color: AppColors.kiwiLime,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 0.5,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  strings.homeCoachHeroSubtitle,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.secondaryGray,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      IronButton(
                        key: const ValueKey<String>('home_ai_coach_open_btn'),
                        label: strings.homeCoachOpenCta,
                        icon: Icons.chat_bubble_outline_rounded,
                        expanded: true,
                        height: 44,
                        onPressed: widget.onOpenCoach,
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.nearBlack.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.kiwiLime.withValues(alpha: 0.36),
                          ),
                          boxShadow: IronGlow.custom(
                            opacity: 0.10,
                            blurRadius: 16,
                            spreadRadius: -3,
                            offset: const Offset(0, 2),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 16,
                                  color: AppColors.kiwiLime,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    strings.homeRecommendationsTitle,
                                    style: textTheme.labelLarge?.copyWith(
                                      color: AppColors.kiwiLime,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (!widget.isGuest && dailyRec != null) ...[
                              _RecommendationHighlightTile(
                                key: const ValueKey<String>(
                                  'home_daily_recommendation_tile',
                                ),
                                icon: switch (dailyRec.kind) {
                                  DailyRecommendationKind.getStarted =>
                                    Icons.rocket_launch_rounded,
                                  DailyRecommendationKind.logWorkout =>
                                    Icons.fitness_center_rounded,
                                  DailyRecommendationKind.logMeal =>
                                    Icons.restaurant_rounded,
                                  DailyRecommendationKind.reviewDay =>
                                    Icons.fact_check_rounded,
                                },
                                badge:
                                    '${strings.dailyCoachBadgeLabel} · ${dailyRec.title}',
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
                                onTap: () => widget.onDailyRecommendationAction
                                    ?.call(dailyRec),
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
                        ),
                      ),
                    ],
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

class _AnimatedGlowBorderPainter extends CustomPainter {
  const _AnimatedGlowBorderPainter({
    required this.angle,
    required this.pulse,
    required this.borderRadius,
  });

  final double angle;
  final double pulse;
  final double borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.9),
      Radius.circular(borderRadius),
    );

    final gradient = SweepGradient(
      center: Alignment.center,
      transform: GradientRotation(angle),
      colors: [
        AppColors.kiwiLime.withValues(alpha: 0.85),
        AppColors.kiwiLime.withValues(alpha: 0.22 + 0.14 * pulse),
        AppColors.electricBlue.withValues(alpha: 0.30),
        AppColors.kiwiLime.withValues(alpha: 0.22 + 0.14 * pulse),
        AppColors.kiwiLime.withValues(alpha: 0.85),
      ],
      stops: const [0.0, 0.28, 0.5, 0.75, 1.0],
    );

    final paint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65;

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _AnimatedGlowBorderPainter oldDelegate) {
    return oldDelegate.angle != angle || oldDelegate.pulse != pulse;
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
