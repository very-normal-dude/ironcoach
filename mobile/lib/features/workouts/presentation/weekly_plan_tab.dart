import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/training_plan.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/exercise_repository.dart';
import '../../../data/repositories/guest_catalog_data.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_plan_provider.dart';
import '../application/workouts_providers.dart';
import 'muscle_map_data.dart';
import 'muscle_map_painter.dart';
import 'muscle_svg_paths.dart';
import 'plan_pdf_exporter.dart';
import 'workout_widgets.dart';

/// Interactive 7-Day Weekly Workout Plan & Schedule Manager tab inside Workouts Hub.
class WeeklyPlanTab extends ConsumerWidget {
  const WeeklyPlanTab({super.key});

  void _startTemplateWorkout(
    BuildContext context,
    WidgetRef ref,
    WorkoutTemplate template,
  ) {
    final isGuest = ref.read(authProvider).isGuest;
    if (isGuest) {
      showGuestAuthGateModal(context, ref);
      return;
    }
    HapticFeedback.selectionClick();
    SoundService.instance.playTap();
    if (!template.isCustom) {
      context.push(AppRoutes.starterWorkoutPath(template.id));
    } else {
      context.push(AppRoutes.logWorkout, extra: template);
    }
  }

  Future<void> _openDaySheet(
    BuildContext context,
    WidgetRef ref,
    int weekday,
    AppStrings strings,
  ) async {
    HapticFeedback.selectionClick();
    SoundService.instance.playTap();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => _DayEditSheet(
        weekday: weekday,
        strings: strings,
        onStartWorkout: (template) {
          Navigator.of(context).pop();
          _startTemplateWorkout(context, ref, template);
        },
      ),
    );
  }

  Future<void> _openProgramsSheet(
    BuildContext context,
    AppStrings strings,
  ) async {
    HapticFeedback.selectionClick();
    SoundService.instance.playTap();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => _ProgramsPickerSheet(strings: strings),
    );
  }

  Future<void> _openPlanOptionsSheet(
    BuildContext context,
    AppStrings strings,
  ) async {
    HapticFeedback.selectionClick();
    SoundService.instance.playTap();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => _PlanOptionsSheet(strings: strings),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final schedule = ref.watch(weeklyScheduleProvider);
    final todayWeekday = DateTime.now().weekday;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        // Top Action Bar: Programs + Plan Options
        Row(
          children: [
            Expanded(
              child: IronButton(
                key: const ValueKey<String>('plan_programs_btn'),
                label: strings.programsButtonLabel,
                icon: Icons.auto_awesome_rounded,
                variant: IronButtonVariant.primary,
                height: 42,
                expanded: true,
                onPressed: () => _openProgramsSheet(context, strings),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: IronButton(
                key: const ValueKey<String>('plan_options_btn'),
                label: strings.planOptionsButtonLabel,
                icon: Icons.tune_rounded,
                variant: IronButtonVariant.secondary,
                height: 42,
                expanded: true,
                onPressed: () => _openPlanOptionsSheet(context, strings),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Schedule Mode Segmented Toggle (Fixed Week / Rotation)
        IronCard(
          padding: const EdgeInsets.all(12),
          borderRadius: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.nearBlack,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.subtleBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _ModeTogglePill(
                        label: strings.scheduleModeFixedWeek,
                        selected: schedule.mode == ScheduleMode.fixedWeek,
                        onTap: () {
                          SoundService.instance.playTap();
                          HapticFeedback.selectionClick();
                          ref
                              .read(weeklyScheduleProvider.notifier)
                              .setMode(ScheduleMode.fixedWeek);
                        },
                      ),
                    ),
                    Expanded(
                      child: _ModeTogglePill(
                        label: strings.scheduleModeRotation,
                        selected: schedule.mode == ScheduleMode.rotation,
                        onTap: () {
                          SoundService.instance.playTap();
                          HapticFeedback.selectionClick();
                          ref
                              .read(weeklyScheduleProvider.notifier)
                              .setMode(ScheduleMode.rotation);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: AppColors.secondaryGray,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      schedule.mode == ScheduleMode.rotation
                          ? strings.scheduleModeRotationHelper
                          : strings.scheduleModeFixedHelper,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.secondaryGray,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 7-Day Schedule Cards (Mon..Sun)
        for (var weekday = 1; weekday <= 7; weekday++) ...[
          if (weekday > 1) const SizedBox(height: 10),
          _ScheduleDayCard(
            weekday: weekday,
            isToday: weekday == todayWeekday,
            template: schedule.templateForWeekday(weekday),
            strings: strings,
            onTap: () => _openDaySheet(context, ref, weekday, strings),
            onStartWorkout: (template) =>
                _startTemplateWorkout(context, ref, template),
          ),
        ],
      ],
    );
  }
}

class _ModeTogglePill extends StatelessWidget {
  const _ModeTogglePill({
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
      pressedScale: 0.97,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.kiwiLime : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? AppColors.nearBlack : AppColors.secondaryGray,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScheduleDayCard extends StatelessWidget {
  const _ScheduleDayCard({
    required this.weekday,
    required this.isToday,
    required this.template,
    required this.strings,
    required this.onTap,
    required this.onStartWorkout,
  });

  final int weekday;
  final bool isToday;
  final WorkoutTemplate? template;
  final AppStrings strings;
  final VoidCallback onTap;
  final ValueChanged<WorkoutTemplate> onStartWorkout;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dayName = strings.weekdayFull(weekday);

    if (template == null) {
      return IronCard(
        key: ValueKey<String>('plan_day_card_$weekday'),
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        borderColor: isToday
            ? AppColors.kiwiLime.withValues(alpha: 0.55)
            : AppColors.subtleBorder,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.nearBlack,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.subtleBorder),
              ),
              child: const Icon(
                Icons.nightlight_round,
                size: 20,
                color: AppColors.secondaryGray,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        dayName,
                        style: textTheme.titleSmall?.copyWith(
                          color: isToday
                              ? AppColors.kiwiLime
                              : AppColors.offWhite,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isToday) _TodayPill(label: strings.todayLabel),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${strings.restDayLabel} • ${strings.tapToPlanLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.secondaryGray,
              size: 20,
            ),
          ],
        ),
      );
    }

    final workedMuscles = MuscleMapCatalog.musclesForApiKeys(
      template!.exercises.map((e) => e.muscleGroup),
    );

    return IronCard(
      key: ValueKey<String>('plan_day_card_$weekday'),
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderColor: isToday
          ? AppColors.kiwiLime.withValues(alpha: 0.65)
          : AppColors.subtleBorder,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Mini Front/Back SVG Muscle Preview
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.nearBlack,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.subtleBorder),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 66,
                    child: AspectRatio(
                      aspectRatio: kMuscleSvgWidth / kMuscleSvgHeight,
                      child: CustomPaint(
                        painter: MuscleMapPainter(
                          isBackView: false,
                          primaryMuscles: workedMuscles.primary,
                          secondaryMuscles: workedMuscles.secondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  SizedBox(
                    height: 66,
                    child: AspectRatio(
                      aspectRatio: kMuscleSvgWidth / kMuscleSvgHeight,
                      child: CustomPaint(
                        painter: MuscleMapPainter(
                          isBackView: true,
                          primaryMuscles: workedMuscles.primary,
                          secondaryMuscles: workedMuscles.secondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Day info & Start Workout action
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      dayName,
                      style: textTheme.labelLarge?.copyWith(
                        color: isToday
                            ? AppColors.kiwiLime
                            : AppColors.secondaryGray,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (isToday) _TodayPill(label: strings.todayLabel),
                    if (template!.isCustom)
                      IronMetaPill(
                        label: strings.customBadgeLabel,
                        accentColor: AppColors.electricBlue,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  template!.title(isArabic: strings.isArabic),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IronMetaPill(
                      label: strings.planExercisesCount(
                        template!.exercises.length,
                      ),
                      icon: Icons.fitness_center_rounded,
                    ),
                    IronTactile(
                      pressedScale: 0.94,
                      child: InkWell(
                        key: ValueKey<String>('plan_start_day_$weekday'),
                        onTap: () => onStartWorkout(template!),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.kiwiLime,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.play_arrow_rounded,
                                size: 15,
                                color: AppColors.nearBlack,
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  strings.startWorkoutShort,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.nearBlack,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayPill extends StatelessWidget {
  const _TodayPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.kiwiLime.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.kiwiLime.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.kiwiLime,
          fontWeight: FontWeight.w800,
          fontSize: 10,
        ),
      ),
    );
  }
}

class _DayEditSheet extends ConsumerWidget {
  const _DayEditSheet({
    required this.weekday,
    required this.strings,
    required this.onStartWorkout,
  });

  final int weekday;
  final AppStrings strings;
  final ValueChanged<WorkoutTemplate> onStartWorkout;

  Future<void> _openSwapPicker(
    BuildContext context,
    WidgetRef ref,
    WeeklySchedule schedule,
  ) async {
    final targetWeekday = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (sheetCtx) {
        final textTheme = Theme.of(sheetCtx).textTheme;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.subtleBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  strings.swapDayPickerTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                for (var other = 1; other <= 7; other++)
                  if (other != weekday) ...[
                    IronCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      borderRadius: 14,
                      backgroundColor: AppColors.nearBlack,
                      onTap: () => Navigator.of(sheetCtx).pop(other),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              strings.weekdayFull(other),
                              style: textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            flex: 2,
                            child: Text(
                              schedule
                                      .templateForWeekday(other)
                                      ?.title(isArabic: strings.isArabic) ??
                                  strings.restDayLabel,
                              textAlign: TextAlign.end,
                              style: textTheme.bodySmall?.copyWith(
                                color:
                                    schedule.templateForWeekday(other) != null
                                    ? AppColors.kiwiLime
                                    : AppColors.secondaryGray,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        );
      },
    );

    if (targetWeekday == null || !context.mounted) return;
    await ref
        .read(weeklyScheduleProvider.notifier)
        .swapDays(weekday, targetWeekday);
    HapticFeedback.mediumImpact();
    SoundService.instance.playSuccess();
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            strings.daysSwappedMessage(
              strings.weekdayFull(weekday),
              strings.weekdayFull(targetWeekday),
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = ref.watch(weeklyScheduleProvider);
    final currentTemplate = schedule.templateForWeekday(weekday);
    final textTheme = Theme.of(context).textTheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (sheetCtx, scrollController) {
        return SafeArea(
          top: false,
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.subtleBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.weekdayFull(weekday),
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          currentTemplate != null
                              ? currentTemplate.title(
                                  isArabic: strings.isArabic,
                                )
                              : strings.restDayLabel,
                          style: textTheme.bodySmall?.copyWith(
                            color: currentTemplate != null
                                ? AppColors.kiwiLime
                                : AppColors.secondaryGray,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (currentTemplate != null)
                    IronButton(
                      label: strings.startWorkoutShort,
                      icon: Icons.play_arrow_rounded,
                      height: 38,
                      onPressed: () => onStartWorkout(currentTemplate),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // Quick Actions: Swap with another day + Mark as Rest Day
              Row(
                children: [
                  Expanded(
                    child: IronButton(
                      key: const ValueKey<String>('day_sheet_swap_btn'),
                      label: strings.swapWithDayAction,
                      icon: Icons.swap_vert_rounded,
                      variant: IronButtonVariant.secondary,
                      height: 40,
                      expanded: true,
                      onPressed: () => _openSwapPicker(context, ref, schedule),
                    ),
                  ),
                  if (currentTemplate != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: IronButton(
                        key: const ValueKey<String>('day_sheet_rest_btn'),
                        label: strings.markAsRestDayAction,
                        icon: Icons.nightlight_round,
                        variant: IronButtonVariant.danger,
                        height: 40,
                        expanded: true,
                        onPressed: () async {
                          await ref
                              .read(weeklyScheduleProvider.notifier)
                              .assignDay(weekday, null);
                          HapticFeedback.selectionClick();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Text(
                strings.assignRoutineTitle,
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.secondaryGray,
                ),
              ),
              const SizedBox(height: 8),

              if (schedule.customTemplates.isNotEmpty) ...[
                Text(
                  strings.customRoutinesSectionTitle,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.electricBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final template in schedule.customTemplates) ...[
                  _RoutineOptionTile(
                    template: template,
                    selected: currentTemplate?.id == template.id,
                    strings: strings,
                    onSelect: () async {
                      await ref
                          .read(weeklyScheduleProvider.notifier)
                          .assignDay(weekday, template.id);
                      HapticFeedback.selectionClick();
                      SoundService.instance.playSuccess();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    onDeleteCustom: () async {
                      await ref
                          .read(weeklyScheduleProvider.notifier)
                          .deleteCustomTemplate(template.id);
                      HapticFeedback.selectionClick();
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 8),
                Text(
                  strings.starterRoutinesSectionTitle,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.secondaryGray,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              for (final template in StarterWorkoutTemplates.all) ...[
                _RoutineOptionTile(
                  template: template,
                  selected: currentTemplate?.id == template.id,
                  strings: strings,
                  onSelect: () async {
                    await ref
                        .read(weeklyScheduleProvider.notifier)
                        .assignDay(weekday, template.id);
                    HapticFeedback.selectionClick();
                    SoundService.instance.playSuccess();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _RoutineOptionTile extends StatelessWidget {
  const _RoutineOptionTile({
    required this.template,
    required this.selected,
    required this.strings,
    required this.onSelect,
    this.onDeleteCustom,
  });

  final WorkoutTemplate template;
  final bool selected;
  final AppStrings strings;
  final VoidCallback onSelect;
  final VoidCallback? onDeleteCustom;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return IronCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 16,
      backgroundColor: AppColors.nearBlack,
      borderColor: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
      onTap: onSelect,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  template.title(isArabic: strings.isArabic),
                  style: textTheme.titleSmall?.copyWith(
                    color: selected ? AppColors.kiwiLime : AppColors.offWhite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${template.subtitle(isArabic: strings.isArabic)} • ${strings.planExercisesCount(template.exercises.length)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
              ],
            ),
          ),
          if (onDeleteCustom != null)
            IconButton(
              tooltip: strings.deleteCustomRoutineTooltip,
              onPressed: onDeleteCustom,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              color: AppColors.secondaryGray,
              visualDensity: VisualDensity.compact,
            ),
          Icon(
            selected
                ? Icons.check_circle_rounded
                : Icons.add_circle_outline_rounded,
            color: selected ? AppColors.kiwiLime : AppColors.secondaryGray,
            size: 20,
          ),
        ],
      ),
    );
  }
}

class _ProgramsPickerSheet extends ConsumerWidget {
  const _ProgramsPickerSheet({required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = ref.watch(weeklyScheduleProvider);
    final textTheme = Theme.of(context).textTheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (sheetCtx, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.subtleBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                strings.programsSheetTitle,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                strings.programsSheetSubtitle,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryGray,
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  itemCount: WeeklyProgramCatalog.all.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final program = WeeklyProgramCatalog.all[index];
                    final isActive = schedule.activeProgramId == program.id;
                    final title = program.title(isArabic: strings.isArabic);
                    return IronCard(
                      key: ValueKey<String>('program_card_${program.id}'),
                      padding: const EdgeInsets.all(14),
                      borderRadius: 18,
                      backgroundColor: AppColors.nearBlack,
                      borderColor: isActive
                          ? AppColors.kiwiLime
                          : AppColors.subtleBorder,
                      onTap: () async {
                        await ref
                            .read(weeklyScheduleProvider.notifier)
                            .applyProgram(program);
                        HapticFeedback.mediumImpact();
                        SoundService.instance.playSuccess();
                        if (!context.mounted) return;
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              behavior: SnackBarBehavior.floating,
                              content: Text(
                                strings.programAppliedMessage(title),
                              ),
                            ),
                          );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: isActive
                                        ? AppColors.kiwiLime
                                        : AppColors.offWhite,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IronMetaPill(
                                label: strings.programDaysPerWeekBadge(
                                  program.trainingDaysPerWeek,
                                ),
                                accentColor: AppColors.kiwiLime,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            program.subtitle(isArabic: strings.isArabic),
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.secondaryGray,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              for (var d = 1; d <= 7; d++) ...[
                                if (d > 1) const SizedBox(width: 4),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: program.days[d] != null
                                          ? AppColors.kiwiLime.withValues(
                                              alpha: 0.16,
                                            )
                                          : AppColors.charcoal,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: program.days[d] != null
                                            ? AppColors.kiwiLime.withValues(
                                                alpha: 0.5,
                                              )
                                            : AppColors.subtleBorder,
                                      ),
                                    ),
                                    child: Text(
                                      strings.weekdayShort(d),
                                      style: textTheme.labelSmall?.copyWith(
                                        color: program.days[d] != null
                                            ? AppColors.kiwiLime
                                            : AppColors.secondaryGray,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlanOptionsSheet extends ConsumerWidget {
  const _PlanOptionsSheet({required this.strings});

  final AppStrings strings;

  Future<void> _exportPlanJson(
    BuildContext context,
    WeeklySchedule schedule,
  ) async {
    final jsonText = schedule.toExportJson();
    await Clipboard.setData(ClipboardData(text: jsonText));
    HapticFeedback.lightImpact();
    SoundService.instance.playSuccess();
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(strings.exportPlanCopiedMessage),
        ),
      );
  }

  Future<void> _importPlanJson(BuildContext context, WidgetRef ref) async {
    Navigator.of(context).pop();
    final imported = await showDialog<WeeklySchedule>(
      context: context,
      builder: (_) => _ImportPlanDialog(strings: strings),
    );
    if (imported == null || !context.mounted) return;
    await ref.read(weeklyScheduleProvider.notifier).replaceSchedule(imported);
    HapticFeedback.mediumImpact();
    SoundService.instance.playSuccess();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(strings.importPlanSuccessMessage),
        ),
      );
  }

  Future<void> _exportPdf(BuildContext context, WeeklySchedule schedule) async {
    Navigator.of(context).pop();
    try {
      await PlanPdfExporter.printOrSaveWeeklyPlan(
        schedule: schedule,
        strings: strings,
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(strings.pdfExportErrorMessage),
          ),
        );
    }
  }

  Future<void> _createRoutineFromHistory(
    BuildContext context,
    WidgetRef ref,
  ) async {
    Navigator.of(context).pop();
    final isGuest = ref.read(authProvider).isGuest;
    if (isGuest) {
      showGuestAuthGateModal(context, ref);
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
      builder: (_) => _RoutineFromWorkoutSheet(strings: strings),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final schedule = ref.watch(weeklyScheduleProvider);
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.subtleBorder,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              strings.planOptionsButtonLabel,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            _PlanOptionTile(
              key: const ValueKey<String>('plan_opt_export_json'),
              icon: Icons.upload_file_rounded,
              accentColor: AppColors.kiwiLime,
              title: strings.exportPlanOptionTitle,
              subtitle: strings.exportPlanOptionSubtitle,
              onTap: () => _exportPlanJson(context, schedule),
            ),
            const SizedBox(height: 10),
            _PlanOptionTile(
              key: const ValueKey<String>('plan_opt_import_json'),
              icon: Icons.download_rounded,
              accentColor: AppColors.electricBlue,
              title: strings.importPlanOptionTitle,
              subtitle: strings.importPlanOptionSubtitle,
              onTap: () => _importPlanJson(context, ref),
            ),
            const SizedBox(height: 10),
            _PlanOptionTile(
              key: const ValueKey<String>('plan_opt_print_pdf'),
              icon: Icons.picture_as_pdf_rounded,
              accentColor: AppColors.kiwiLime,
              title: strings.printPdfOptionTitle,
              subtitle: strings.printPdfOptionSubtitle,
              onTap: () => _exportPdf(context, schedule),
            ),
            const SizedBox(height: 10),
            _PlanOptionTile(
              key: const ValueKey<String>('plan_opt_from_history'),
              icon: Icons.history_rounded,
              accentColor: AppColors.electricBlue,
              title: strings.routineFromWorkoutOptionTitle,
              subtitle: strings.routineFromWorkoutOptionSubtitle,
              onTap: () => _createRoutineFromHistory(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanOptionTile extends StatelessWidget {
  const _PlanOptionTile({
    super.key,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return IronCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 16,
      backgroundColor: AppColors.nearBlack,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accentColor.withValues(alpha: 0.4)),
            ),
            child: Icon(icon, color: accentColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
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
  }
}

class _ImportPlanDialog extends StatefulWidget {
  const _ImportPlanDialog({required this.strings});

  final AppStrings strings;

  @override
  State<_ImportPlanDialog> createState() => _ImportPlanDialogState();
}

class _ImportPlanDialogState extends State<_ImportPlanDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = WeeklySchedule.tryParseImportJson(_controller.text);
    if (parsed == null) {
      setState(() => _error = widget.strings.importPlanInvalidError);
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    return AlertDialog(
      backgroundColor: AppColors.charcoal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.subtleBorder),
      ),
      title: Text(
        strings.importPlanDialogTitle,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[
              IronErrorBanner(message: _error!),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _controller,
              textDirection: TextDirection.ltr,
              maxLines: 7,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                hintText: strings.importPlanInputHint,
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            strings.cancel,
            style: const TextStyle(color: AppColors.offWhite),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            strings.importPlanAction,
            style: const TextStyle(
              color: AppColors.kiwiLime,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _RoutineFromWorkoutSheet extends ConsumerWidget {
  const _RoutineFromWorkoutSheet({required this.strings});

  final AppStrings strings;

  Future<void> _convertWorkout(
    BuildContext context,
    WidgetRef ref,
    Workout workout,
    Map<int, ExerciseNames> nameCache,
  ) async {
    final nameController = TextEditingController(
      text: (workout.notes != null && workout.notes!.trim().isNotEmpty)
          ? workout.notes!.trim()
          : 'Routine ${workout.date}',
    );
    final routineName = await showDialog<String>(
      context: context,
      builder: (dialogCtx) {
        String? error;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: AppColors.charcoal,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: const BorderSide(color: AppColors.subtleBorder),
            ),
            title: Text(strings.routineNameInputLabel),
            content: TextField(
              controller: nameController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: strings.routineNameInputHint,
                errorText: error,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text(strings.cancel),
              ),
              TextButton(
                onPressed: () {
                  final trimmed = nameController.text.trim();
                  if (trimmed.isEmpty) {
                    setDialogState(
                      () => error = strings.routineNameRequiredError,
                    );
                    return;
                  }
                  Navigator.of(dialogCtx).pop(trimmed);
                },
                child: Text(
                  strings.saveRoutineAction,
                  style: const TextStyle(
                    color: AppColors.kiwiLime,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    nameController.dispose();

    if (routineName == null || !context.mounted) return;

    // Group workout sets by exerciseId preserving session order.
    final grouped = <int, List<WorkoutSet>>{};
    for (final s in workout.sets) {
      grouped.putIfAbsent(s.exerciseId, () => <WorkoutSet>[]).add(s);
    }

    final repo = ref.read(exerciseRepositoryProvider);
    final specs = <TemplateExerciseSpec>[];
    for (final entry in grouped.entries) {
      final exId = entry.key;
      final sets = entry.value;
      final avgReps =
          (sets.fold<int>(0, (sum, s) => sum + s.reps) / sets.length).round();

      ExerciseDetail? detail = GuestCatalogData.findExerciseDetailById(exId);
      if (detail == null) {
        try {
          detail = await repo.getExercise(exId);
        } catch (_) {
          // Graceful fallback if offline.
        }
      }

      final exName =
          detail?.name ??
          nameCache[exId]?.name ??
          AppStrings.forLocale(const Locale('en')).exerciseFallbackName(exId);
      specs.add(
        TemplateExerciseSpec(
          exerciseId: exId,
          searchQuery: exName,
          muscleGroup: detail?.muscleGroup ?? 'chest',
          equipment: detail?.equipment,
          defaultSets: sets.length.clamp(1, 15),
          defaultReps: avgReps.clamp(1, 30),
          fallbackName: exName,
          fallbackNameAr: detail?.nameAr ?? nameCache[exId]?.nameAr,
        ),
      );
    }

    if (specs.isEmpty) return;

    final customTemplate = WorkoutTemplate(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      titleEn: routineName,
      titleAr: routineName,
      subtitleEn: '${specs.length} exercises • From ${workout.date}',
      subtitleAr: '${specs.length} تمارين • من ${workout.date}',
      isCustom: true,
      exercises: specs,
    );

    await ref
        .read(weeklyScheduleProvider.notifier)
        .saveCustomTemplate(customTemplate);
    HapticFeedback.mediumImpact();
    SoundService.instance.playSuccess();
    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(strings.routineSavedMessage(routineName)),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(workoutHistoryProvider);
    final nameCache = ref.watch(exerciseNameCacheProvider);
    final textTheme = Theme.of(context).textTheme;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.68,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (sheetCtx, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.subtleBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                strings.pickPastWorkoutTitle,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: historyAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: AppColors.kiwiLime),
                  ),
                  error: (_, _) => Center(
                    child: Text(
                      strings.errorForStatus(null),
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.secondaryGray,
                      ),
                    ),
                  ),
                  data: (workouts) {
                    if (workouts.isEmpty) {
                      return Center(
                        child: Text(
                          strings.noPastWorkoutsForRoutine,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      controller: scrollController,
                      itemCount: workouts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final w = workouts[index];
                        final uniqueExIds = <int>{
                          for (final s in w.sets) s.exerciseId,
                        };
                        final previewNames = uniqueExIds
                            .take(3)
                            .map(
                              (id) =>
                                  nameCache[id]?.localizedName(
                                    strings.isArabic,
                                  ) ??
                                  strings.exerciseFallbackName(id),
                            )
                            .join(' • ');
                        return IronCard(
                          padding: const EdgeInsets.all(14),
                          borderRadius: 16,
                          backgroundColor: AppColors.nearBlack,
                          onTap: () =>
                              _convertWorkout(context, ref, w, nameCache),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Directionality(
                                          textDirection: TextDirection.ltr,
                                          child: Text(
                                            w.date,
                                            style: textTheme.titleSmall
                                                ?.copyWith(
                                                  color: AppColors.kiwiLime,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                        if (w.notes != null &&
                                            w.notes!.trim().isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              w.notes!.trim(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.labelMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(
                                        previewNames,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.secondaryGray,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              IronMetaPill(
                                label: strings.planExercisesCount(
                                  uniqueExIds.length,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
