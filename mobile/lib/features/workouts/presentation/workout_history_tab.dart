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
import '../../../data/models/exercise.dart';
import '../../../data/models/workout.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_dashboard_provider.dart';
import '../../home/application/home_plan_provider.dart';
import '../application/workouts_providers.dart';
import 'workout_widgets.dart';

/// Workouts History tab displaying logged sessions, PR badges, and deletion.
class WorkoutHistoryTab extends ConsumerWidget {
  const WorkoutHistoryTab({super.key, this.onBrowseExercises});

  final VoidCallback? onBrowseExercises;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(homeDashboardProvider);
    ref.invalidate(yearlyActivityProvider);
    await ref.read(workoutHistoryProvider.notifier).refresh();
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Workout workout,
    AppStrings strings,
  ) async {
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
            strings.deleteWorkoutTitle,
            style: Theme.of(
              dialogContext,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          content: Text(
            strings.deleteWorkoutConfirmBody(workout.date),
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
      await ref.read(workoutHistoryProvider.notifier).deleteWorkout(workout.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(strings.workoutDeletedMessage)),
          );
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
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    if (isGuest) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          GuestLockedSectionCard(
            strings: strings,
            icon: Icons.history_rounded,
            title: strings.guestWorkoutsLockedTitle,
            subtitle: strings.guestWorkoutsLockedSubtitle,
            onSignInTap: () => exitGuestAndOpenAuth(context, ref),
            secondaryLabel: onBrowseExercises != null
                ? strings.guestBrowseExercisesCta
                : null,
            secondaryIcon: Icons.fitness_center_rounded,
            onSecondaryTap: onBrowseExercises,
          ),
        ],
      );
    }
    final historyAsync = ref.watch(workoutHistoryProvider);
    final nameCache = ref.watch(exerciseNameCacheProvider);

    return RefreshIndicator(
      color: AppColors.kiwiLime,
      backgroundColor: AppColors.charcoal,
      onRefresh: () => _refresh(ref),
      child: historyAsync.when(
        loading: () => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 64),
              child: IronLoader(message: strings.loading),
            ),
          ],
        ),
        error: (error, _) {
          final message = error is ApiException
              ? error.localizedMessage(strings)
              : strings.errorForStatus(null);
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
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
                      onPressed: () => _refresh(ref),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        data: (workouts) {
          if (workouts.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                IronCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.kiwiLime.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.kiwiLime.withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Icon(
                          Icons.fitness_center_rounded,
                          color: AppColors.kiwiLime,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        strings.historyEmptyTitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.historyEmptySubtitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                      const SizedBox(height: 18),
                      IronButton(
                        label: strings.logWorkoutCta,
                        icon: Icons.add_rounded,
                        expanded: true,
                        onPressed: () => context.push(AppRoutes.logWorkout),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }

          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            itemCount: workouts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final workout = workouts[index];
              return _WorkoutHistoryCard(
                workout: workout,
                strings: strings,
                nameCache: nameCache,
                onDelete: () => _confirmDelete(context, ref, workout, strings),
                onExerciseTap: (exerciseId) =>
                    context.push(AppRoutes.exerciseDetailPath(exerciseId)),
              );
            },
          );
        },
      ),
    );
  }
}

class _WorkoutHistoryCard extends StatelessWidget {
  const _WorkoutHistoryCard({
    required this.workout,
    required this.strings,
    required this.nameCache,
    required this.onDelete,
    required this.onExerciseTap,
  });

  final Workout workout;
  final AppStrings strings;
  final Map<int, ExerciseNames> nameCache;
  final VoidCallback onDelete;
  final ValueChanged<int> onExerciseTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final prCount = workout.sets.where((s) => s.isPr).length;
    final totalVolume = workout.sets.fold<double>(
      0,
      (sum, set) => sum + (set.weightKg * set.reps),
    );

    // Group sets by exercise_id preserving logged order.
    final grouped = <int, List<WorkoutSet>>{};
    for (final set in workout.sets) {
      grouped.putIfAbsent(set.exerciseId, () => <WorkoutSet>[]).add(set);
    }

    return IronCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_today_rounded,
                size: 16,
                color: AppColors.kiwiLime,
              ),
              const SizedBox(width: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  workout.date,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (prCount > 0) ...[
                const SizedBox(width: 10),
                IronPrBadge(label: strings.prCountBadge(prCount)),
              ],
              const Spacer(),
              IconButton(
                tooltip: strings.deleteWorkoutTooltip,
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppColors.secondaryGray,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (workout.notes != null && workout.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              workout.notes!.trim(),
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              IronMetaPill(
                label: strings.setsCount(workout.sets.length),
                icon: Icons.layers_outlined,
              ),
              const SizedBox(width: 8),
              IronMetaPill(
                label:
                    '${formatWeightValue(totalVolume)} ${strings.unitKg} ${strings.totalVolumeLabel}',
                icon: Icons.fitness_center_rounded,
                accentColor: AppColors.electricBlue,
              ),
            ],
          ),
          if (grouped.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 10),
            for (final entry in grouped.entries) ...[
              _WorkoutExerciseSummary(
                exerciseName:
                    nameCache[entry.key]?.localizedName(strings.isArabic) ??
                    strings.exerciseFallbackName(entry.key),
                useAppDirection:
                    !nameCache.containsKey(entry.key) ||
                    (strings.isArabic && nameCache[entry.key]?.nameAr != null),
                sets: entry.value,
                strings: strings,
                onTap: () => onExerciseTap(entry.key),
              ),
              if (entry.key != grouped.keys.last) const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

class _WorkoutExerciseSummary extends StatelessWidget {
  const _WorkoutExerciseSummary({
    required this.exerciseName,
    required this.useAppDirection,
    required this.sets,
    required this.strings,
    required this.onTap,
  });

  final String exerciseName;
  final bool useAppDirection;
  final List<WorkoutSet> sets;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                Expanded(
                  child: useAppDirection
                      ? Text(
                          exerciseName,
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            exerciseName,
                            textAlign: TextAlign.start,
                            style: textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.secondaryGray,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final set in sets)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: set.isPr
                        ? AppColors.kiwiLime.withValues(alpha: 0.12)
                        : AppColors.charcoal,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: set.isPr
                          ? AppColors.kiwiLime.withValues(alpha: 0.65)
                          : AppColors.subtleBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '${formatWeightValue(set.weightKg)} ${strings.unitKg} × ${set.reps}',
                          style: textTheme.labelMedium?.copyWith(
                            color: set.isPr
                                ? AppColors.kiwiLime
                                : AppColors.offWhite,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (set.isPr) ...[
                        const SizedBox(width: 6),
                        const IronPrBadge(),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
