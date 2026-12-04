import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/stats.dart';
import '../../../data/models/training_plan.dart';
import '../application/home_dashboard_provider.dart';
import '../application/home_plan_provider.dart';

String _isoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Horizontal Mon–Sun week strip highlighting today and showing planned/logged days.
class HomeWeeklyStrip extends StatelessWidget {
  const HomeWeeklyStrip({
    super.key,
    required this.schedule,
    required this.weeklyActivity,
    required this.strings,
    required this.onOpenSchedule,
  });

  final WeeklySchedule schedule;
  final List<ActivityDay> weeklyActivity;
  final AppStrings strings;
  final ValueChanged<int> onOpenSchedule;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));

    final loggedDates = <String>{
      for (final day in weeklyActivity)
        if (day.workouts > 0) day.date,
    };

    return IronCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_view_week_rounded,
                size: 18,
                color: AppColors.kiwiLime,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.weeklyPlanTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => onOpenSchedule(today.weekday),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(strings.weeklyScheduleTitle),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _WeekDayPill(
                    weekday: i + 1,
                    dayNumber: monday.add(Duration(days: i)).day,
                    isToday: today.weekday == i + 1,
                    isLogged: loggedDates.contains(
                      _isoDate(monday.add(Duration(days: i))),
                    ),
                    hasPlannedWorkout:
                        schedule.templateForWeekday(i + 1) != null,
                    label: strings.weekdayShort(i + 1),
                    onTap: () => onOpenSchedule(i + 1),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekDayPill extends StatelessWidget {
  const _WeekDayPill({
    required this.weekday,
    required this.dayNumber,
    required this.isToday,
    required this.isLogged,
    required this.hasPlannedWorkout,
    required this.label,
    required this.onTap,
  });

  final int weekday;
  final int dayNumber;
  final bool isToday;
  final bool isLogged;
  final bool hasPlannedWorkout;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronTactile(
      pressedScale: 0.94,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            decoration: BoxDecoration(
              color: isToday ? AppColors.kiwiLime : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isToday
                    ? AppColors.kiwiLime
                    : (hasPlannedWorkout
                          ? AppColors.electricBlue.withValues(alpha: 0.45)
                          : AppColors.subtleBorder),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: textTheme.labelSmall?.copyWith(
                      color: isToday
                          ? AppColors.nearBlack
                          : AppColors.secondaryGray,
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '$dayNumber',
                    style: textTheme.labelLarge?.copyWith(
                      color: isToday ? AppColors.nearBlack : AppColors.offWhite,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isLogged
                        ? (isToday ? AppColors.nearBlack : AppColors.kiwiLime)
                        : (hasPlannedWorkout
                              ? (isToday
                                    ? AppColors.nearBlack.withValues(
                                        alpha: 0.55,
                                      )
                                    : AppColors.electricBlue)
                              : Colors.transparent),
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

/// "Today: Rest Day / Planned Workout" card with quick `+`, completion status,
/// next scheduled workout, and template chooser.
class TodayPlanCard extends StatelessWidget {
  const TodayPlanCard({
    super.key,
    required this.todayTemplate,
    required this.strings,
    required this.onStartQuickLog,
    required this.onChooseDifferent,
    this.completedToday = false,
    this.todayWorkoutsCount = 0,
    this.nextWorkout,
  });

  final WorkoutTemplate? todayTemplate;
  final AppStrings strings;
  final VoidCallback onStartQuickLog;
  final VoidCallback onChooseDifferent;
  final bool completedToday;
  final int todayWorkoutsCount;
  final NextScheduledWorkout? nextWorkout;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasPlan = todayTemplate != null;
    final title = hasPlan
        ? strings.todayPlannedLabel(
            todayTemplate!.title(isArabic: strings.isArabic),
          )
        : strings.todayRestDayTitle;
    final subtitle = hasPlan
        ? '${todayTemplate!.subtitle(isArabic: strings.isArabic)} • ${strings.exercisesCountShort(todayTemplate!.exercises.length)}'
        : (completedToday
              ? strings.todayWorkoutsLoggedCount(todayWorkoutsCount)
              : strings.todayRestDaySubtitle);

    return IronCard(
      padding: const EdgeInsets.all(16),
      borderColor: (hasPlan || completedToday)
          ? AppColors.kiwiLime.withValues(alpha: 0.45)
          : AppColors.subtleBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (hasPlan || completedToday)
                      ? AppColors.kiwiLime.withValues(alpha: 0.16)
                      : AppColors.nearBlack,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (hasPlan || completedToday)
                        ? AppColors.kiwiLime.withValues(alpha: 0.45)
                        : AppColors.subtleBorder,
                  ),
                ),
                child: Icon(
                  completedToday
                      ? Icons.check_circle_rounded
                      : (hasPlan
                            ? Icons.fitness_center_rounded
                            : Icons.self_improvement_rounded),
                  color: (hasPlan || completedToday)
                      ? AppColors.kiwiLime
                      : AppColors.electricBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (completedToday) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.kiwiLime.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.kiwiLime.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),
                            child: Text(
                              strings.todayCompletedBadge,
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.kiwiLime,
                                fontWeight: FontWeight.w700,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 3,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.secondaryGray,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              IronTactile(
                pressedScale: 0.92,
                child: IconButton(
                  tooltip: strings.startPlannedWorkout,
                  onPressed: onStartQuickLog,
                  icon: const Icon(Icons.add_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.kiwiLime,
                    foregroundColor: AppColors.nearBlack,
                    padding: const EdgeInsets.all(11),
                  ),
                ),
              ),
            ],
          ),
          if (nextWorkout != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.nearBlack,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.subtleBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.event_available_rounded,
                    size: 14,
                    color: AppColors.electricBlue,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      strings.nextWorkoutLabel(
                        strings.weekdayFull(nextWorkout!.weekday),
                        nextWorkout!.template.title(isArabic: strings.isArabic),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.offWhite,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: IronButton(
                  label: strings.chooseDifferentWorkout,
                  icon: Icons.swap_horiz_rounded,
                  variant: IronButtonVariant.secondary,
                  height: 42,
                  onPressed: onChooseDifferent,
                ),
              ),
              if (hasPlan) ...[
                const SizedBox(width: 10),
                IronButton(
                  label: strings.startPlannedWorkout,
                  icon: Icons.play_arrow_rounded,
                  height: 42,
                  onPressed: onStartQuickLog,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Horizontal carousel of starter workout templates launching directly into logging.
class StarterTemplatesStrip extends StatelessWidget {
  const StarterTemplatesStrip({
    super.key,
    required this.strings,
    required this.onSelectTemplate,
  });

  final AppStrings strings;
  final ValueChanged<WorkoutTemplate> onSelectTemplate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          strings.starterTemplatesTitle,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 122,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: StarterWorkoutTemplates.all.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final template = StarterWorkoutTemplates.all[index];
              return SizedBox(
                width: 184,
                child: IronCard(
                  onTap: () => onSelectTemplate(template),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                template.title(isArabic: strings.isArabic),
                                maxLines: 1,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.play_circle_outline_rounded,
                            size: 18,
                            color: AppColors.kiwiLime,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        template.subtitle(isArabic: strings.isArabic),
                        maxLines: 2,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryGray,
                          fontSize: 11.5,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        strings.exercisesCountShort(template.exercises.length),
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.kiwiLime,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Streak summary card displaying consecutive weeks/days, weekly & total
/// workouts, and Streak Freeze indicator (cleanly displaying `0` when empty).
class WorkoutStreakCard extends StatelessWidget {
  const WorkoutStreakCard({
    super.key,
    required this.streak,
    required this.streakFreezeEnabled,
    required this.strings,
    this.onTapSettings,
  });

  final WorkoutStreakSummary streak;
  final bool streakFreezeEnabled;
  final AppStrings strings;
  final VoidCallback? onTapSettings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronCard(
      onTap: onTapSettings,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bolt_rounded,
                color: AppColors.kiwiLime,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.streakCardTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (streakFreezeEnabled)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.electricBlue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppColors.electricBlue.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.ac_unit_rounded,
                        size: 12,
                        color: AppColors.electricBlue,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        strings.streakFreezeActiveBadge,
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.electricBlue,
                          fontWeight: FontWeight.w700,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StreakTile(
                  label: strings.consecutiveWeeksLabel,
                  value: '${streak.consecutiveWeeks}',
                  accentColor: AppColors.kiwiLime,
                  glow: streak.consecutiveWeeks > 0,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StreakTile(
                  label: strings.consecutiveDaysLabel,
                  value: '${streak.consecutiveDays}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StreakTile(
                  label: strings.thisWeekLabel,
                  value: '${streak.workoutsThisWeek}',
                  accentColor: AppColors.electricBlue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StreakTile(
                  label: strings.totalWorkoutsLabel,
                  value: '${streak.totalWorkouts}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StreakTile extends StatelessWidget {
  const _StreakTile({
    required this.label,
    required this.value,
    this.accentColor = AppColors.offWhite,
    this.glow = false,
  });

  final String label;
  final String value;
  final Color accentColor;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: glow
              ? AppColors.kiwiLime.withValues(alpha: 0.45)
              : AppColors.subtleBorder,
        ),
        boxShadow: glow ? IronGlow.highlight : null,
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
              style: textTheme.titleMedium?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w800,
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
                fontSize: 10.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet allowing Mon–Sun assignment of starter templates or Rest Day.
class WeeklyScheduleSheet extends ConsumerStatefulWidget {
  const WeeklyScheduleSheet({
    super.key,
    required this.strings,
    this.initialWeekday,
  });

  final AppStrings strings;
  final int? initialWeekday;

  @override
  ConsumerState<WeeklyScheduleSheet> createState() =>
      _WeeklyScheduleSheetState();
}

class _WeeklyScheduleSheetState extends ConsumerState<WeeklyScheduleSheet> {
  int? _editingWeekday;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _editingWeekday = widget.initialWeekday;
  }

  Future<void> _assignDay(String? templateId, AppStrings strings) async {
    final weekday = _editingWeekday;
    if (weekday == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      await ref
          .read(weeklyScheduleProvider.notifier)
          .assignDay(weekday, templateId);
      if (!mounted) return;
      setState(() => _editingWeekday = null);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.scheduleUpdatedMessage)));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final schedule = ref.watch(weeklyScheduleProvider);
    final textTheme = Theme.of(context).textTheme;
    final todayWeekday = DateTime.now().weekday;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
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
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _editingWeekday == null
                              ? strings.weeklyScheduleTitle
                              : strings.assignDayTitle(
                                  strings.weekdayFull(_editingWeekday!),
                                ),
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          strings.tapDayToScheduleHint,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.secondaryGray,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_editingWeekday != null)
                    TextButton(
                      onPressed: () => setState(() => _editingWeekday = null),
                      child: Text(strings.back),
                    )
                  else
                    IconButton(
                      tooltip: strings.close,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      color: AppColors.secondaryGray,
                    ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: _editingWeekday == null
                  ? ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      itemCount: 7,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final weekday = index + 1;
                        final template = schedule.templateForWeekday(weekday);
                        final isToday = weekday == todayWeekday;

                        return IronCard(
                          onTap: () =>
                              setState(() => _editingWeekday = weekday),
                          borderRadius: 20,
                          borderColor: isToday
                              ? AppColors.kiwiLime.withValues(alpha: 0.65)
                              : AppColors.subtleBorder,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isToday
                                      ? AppColors.kiwiLime
                                      : AppColors.nearBlack,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  strings.weekdayShort(weekday),
                                  style: textTheme.labelMedium?.copyWith(
                                    color: isToday
                                        ? AppColors.nearBlack
                                        : AppColors.offWhite,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      strings.weekdayFull(weekday),
                                      style: textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      template != null
                                          ? template.title(
                                              isArabic: strings.isArabic,
                                            )
                                          : strings.restDayLabel,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: template != null
                                            ? AppColors.kiwiLime
                                            : AppColors.secondaryGray,
                                        fontWeight: template != null
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.secondaryGray,
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  : ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      children: [
                        IronCard(
                          onTap: _isSaving
                              ? null
                              : () => _assignDay(null, strings),
                          borderRadius: 20,
                          borderColor:
                              schedule.templateIdForWeekday(_editingWeekday!) ==
                                  null
                              ? AppColors.kiwiLime
                              : AppColors.subtleBorder,
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.self_improvement_rounded,
                                color: AppColors.electricBlue,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  strings.restDayLabel,
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final template in StarterWorkoutTemplates.all) ...[
                          IronCard(
                            onTap: _isSaving
                                ? null
                                : () => _assignDay(template.id, strings),
                            borderRadius: 20,
                            borderColor:
                                schedule.templateIdForWeekday(
                                      _editingWeekday!,
                                    ) ==
                                    template.id
                                ? AppColors.kiwiLime
                                : AppColors.subtleBorder,
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.fitness_center_rounded,
                                  color: AppColors.kiwiLime,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        template.title(
                                          isArabic: strings.isArabic,
                                        ),
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        template.subtitle(
                                          isArabic: strings.isArabic,
                                        ),
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.secondaryGray,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Modal bottom sheet to pick any Starter Template (or blank log) from Today card.
class StarterTemplatePickerSheet extends StatelessWidget {
  const StarterTemplatePickerSheet({super.key, required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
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
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.starterTemplatesTitle,
                      style: textTheme.titleMedium?.copyWith(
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
            const Divider(),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                children: [
                  IronButton(
                    label: strings.logWorkoutCta,
                    icon: Icons.add_rounded,
                    variant: IronButtonVariant.secondary,
                    expanded: true,
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.push(AppRoutes.logWorkout);
                    },
                  ),
                  const SizedBox(height: 12),
                  for (final template in StarterWorkoutTemplates.all) ...[
                    IronCard(
                      onTap: () async {
                        Navigator.of(context).pop();
                        await showStarterTemplateDetailSheet(
                          context,
                          template: template,
                          strings: strings,
                        );
                      },
                      borderRadius: 20,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  template.title(isArabic: strings.isArabic),
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${template.subtitle(isArabic: strings.isArabic)} • ${strings.exercisesCountShort(template.exercises.length)}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.secondaryGray,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.play_arrow_rounded,
                            color: AppColors.kiwiLime,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Opens a modal bottom sheet displaying [template]'s EN/AR description and
/// planned exercise list, with a primary button to start logging it.
Future<void> showStarterTemplateDetailSheet(
  BuildContext context, {
  required WorkoutTemplate template,
  required AppStrings strings,
}) async {
  final router = GoRouter.of(context);
  final start = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.charcoal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      side: BorderSide(color: AppColors.subtleBorder),
    ),
    builder: (_) =>
        StarterTemplateDetailSheet(template: template, strings: strings),
  );
  if (start != true) return;
  if (!template.isCustom) {
    router.push(AppRoutes.starterWorkoutPath(template.id));
  } else {
    router.push(AppRoutes.logWorkout, extra: template);
  }
}

class StarterTemplateDetailSheet extends StatelessWidget {
  const StarterTemplateDetailSheet({
    super.key,
    required this.template,
    required this.strings,
  });

  final WorkoutTemplate template;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isArabic = strings.isArabic;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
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
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          template.title(isArabic: isArabic),
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          template.subtitle(isArabic: isArabic),
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.kiwiLime,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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
            const Divider(),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                children: [
                  IronCard(
                    backgroundColor: AppColors.nearBlack,
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      template.description(isArabic: isArabic),
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.offWhite,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.templateExercisesTitle,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        strings.exercisesCountShort(template.exercises.length),
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.kiwiLime,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (var i = 0; i < template.exercises.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _TemplateExercisePreviewRow(
                      index: i + 1,
                      spec: template.exercises[i],
                      strings: strings,
                    ),
                  ],
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                color: AppColors.charcoal,
                border: Border(
                  top: BorderSide(color: AppColors.subtleBorder, width: 1),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: IronButton(
                    label: strings.startTemplateWorkoutButton,
                    icon: Icons.play_arrow_rounded,
                    expanded: true,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TemplateExercisePreviewRow extends StatelessWidget {
  const _TemplateExercisePreviewRow({
    required this.index,
    required this.spec,
    required this.strings,
  });

  final int index;
  final TemplateExerciseSpec spec;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return IronCard(
      backgroundColor: AppColors.nearBlack,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.kiwiLime.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.kiwiLime.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              '$index',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.kiwiLime,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  spec.displayName(isArabic: strings.isArabic),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(
                      strings.translateMuscle(spec.muscleGroup),
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.kiwiLime,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (spec.equipment != null &&
                        spec.equipment!.trim().isNotEmpty) ...[
                      Text(
                        '•',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                      Text(
                        strings.translateEquipment(spec.equipment),
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.charcoal,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.subtleBorder),
            ),
            child: Text(
              strings.templateSetsRepsLabel(spec.defaultSets, spec.defaultReps),
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.offWhite,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
