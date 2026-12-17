import 'dart:math' as math;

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
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/exercise_repository.dart';
import '../../../data/repositories/guest_catalog_data.dart';
import '../../auth/application/auth_provider.dart';
import '../application/workouts_providers.dart';
import 'muscle_map_data.dart';
import 'muscle_map_painter.dart';
import 'workout_widgets.dart';

/// Interactive Anatomical SVG Muscle Map tab inside the Workouts Hub.
class MuscleMapTab extends ConsumerStatefulWidget {
  const MuscleMapTab({super.key});

  @override
  ConsumerState<MuscleMapTab> createState() => _MuscleMapTabState();
}

class _MuscleMapTabState extends ConsumerState<MuscleMapTab> {
  bool _isBackView = false;
  BodyMuscleGroup _selectedMuscle = BodyMuscleGroup.chest;

  bool _isLoadingExercises = false;
  final Map<BodyMuscleGroup, List<Exercise>> _exerciseCache =
      <BodyMuscleGroup, List<Exercise>>{};
  final Map<int, String> _exerciseMuscleById = <int, String>{};

  @override
  void initState() {
    super.initState();
    for (final ex in GuestCatalogData.exerciseDetails) {
      _exerciseMuscleById[ex.id] = ex.muscleGroup.toLowerCase();
    }
    Future<void>.microtask(() => _loadExercisesFor(_selectedMuscle));
  }

  void _toggleSide(bool back) {
    if (_isBackView == back) return;
    HapticFeedback.selectionClick();
    SoundService.instance.playTap();
    setState(() => _isBackView = back);
  }

  void _selectMuscle(BodyMuscleGroup group, {bool autoFlipToMuscle = false}) {
    HapticFeedback.selectionClick();
    SoundService.instance.playTap();
    final info = MuscleMapCatalog.info(group);
    setState(() {
      _selectedMuscle = group;
      if (autoFlipToMuscle) {
        _isBackView = info.isBackPrimary;
      }
    });
    _loadExercisesFor(group);
  }

  Future<void> _loadExercisesFor(BodyMuscleGroup group) async {
    if (_exerciseCache.containsKey(group)) return;
    setState(() => _isLoadingExercises = true);
    final info = MuscleMapCatalog.info(group);
    try {
      final results = await ref
          .read(exerciseRepositoryProvider)
          .listExercises(muscle: info.primaryApiKey, limit: 12);
      if (!mounted) return;
      ref.read(exerciseNameCacheProvider.notifier).seedExercises(results);
      for (final ex in results) {
        _exerciseMuscleById[ex.id] = ex.muscleGroup.toLowerCase();
      }
      setState(() {
        _exerciseCache[group] = results;
        _isLoadingExercises = false;
      });
    } catch (_) {
      final fallback = GuestCatalogData.searchExercises(limit: 100)
          .where(
            (e) => info.matchingApiKeys.contains(e.muscleGroup.toLowerCase()),
          )
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _exerciseCache[group] = fallback;
        _isLoadingExercises = false;
      });
    }
  }

  ({int sessions, int sets, String? lastDate}) _computeMuscleHistory(
    BodyMuscleGroup group,
    List<Workout> workouts,
  ) {
    final info = MuscleMapCatalog.info(group);
    final matchingIds = <int>{
      for (final ex in _exerciseCache[group] ?? const <Exercise>[]) ex.id,
      for (final entry in _exerciseMuscleById.entries)
        if (info.matchingApiKeys.contains(entry.value)) entry.key,
    };
    if (matchingIds.isEmpty || workouts.isEmpty) {
      return (sessions: 0, sets: 0, lastDate: null);
    }

    var sessionCount = 0;
    var setCount = 0;
    String? latestDate;

    for (final workout in workouts) {
      final matchingSets = workout.sets
          .where((s) => matchingIds.contains(s.exerciseId))
          .length;
      if (matchingSets > 0) {
        sessionCount++;
        setCount += matchingSets;
        if (latestDate == null || workout.date.compareTo(latestDate) > 0) {
          latestDate = workout.date;
        }
      }
    }
    return (sessions: sessionCount, sets: setCount, lastDate: latestDate);
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final workouts =
        ref.watch(workoutHistoryProvider).valueOrNull ?? const <Workout>[];
    final textTheme = Theme.of(context).textTheme;

    final info = MuscleMapCatalog.info(_selectedMuscle);
    final exercises = _exerciseCache[_selectedMuscle] ?? const <Exercise>[];
    final history = _computeMuscleHistory(_selectedMuscle, workouts);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      children: [
        IronCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _SideToggleSegmentedPill(
                    frontLabel: strings.muscleMapFrontLabel,
                    backLabel: strings.muscleMapBackLabel,
                    isBackView: _isBackView,
                    onChanged: _toggleSide,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 360),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final rotate = Tween<double>(
                    begin: math.pi * 0.5,
                    end: 0.0,
                  ).animate(animation);
                  return AnimatedBuilder(
                    animation: rotate,
                    child: child,
                    builder: (context, childWidget) {
                      return Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0012)
                          ..rotateY(rotate.value),
                        child: Opacity(
                          opacity: animation.value.clamp(0.0, 1.0),
                          child: childWidget,
                        ),
                      );
                    },
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey<bool>(_isBackView),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final canvasSize = Size(constraints.maxWidth, 320);
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) {
                          final tapped = MuscleMapPainter.hitTestMuscle(
                            details.localPosition,
                            canvasSize,
                            isBackView: _isBackView,
                          );
                          if (tapped != null) {
                            _selectMuscle(tapped);
                          }
                        },
                        child: SizedBox(
                          width: canvasSize.width,
                          height: canvasSize.height,
                          child: CustomPaint(
                            painter: MuscleMapPainter(
                              isBackView: _isBackView,
                              selectedMuscle: _selectedMuscle,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.touch_app_rounded,
                    size: 14,
                    color: AppColors.secondaryGray,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      strings.muscleMapRotateHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.secondaryGray,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ExerciseFilterChipStrip(
          padding: EdgeInsets.zero,
          items: <({String? key, String label})>[
            for (final group in BodyMuscleGroup.values)
              (
                key: group.name,
                label: MuscleMapCatalog.info(
                  group,
                ).name(isArabic: strings.isArabic),
              ),
          ],
          selectedKey: _selectedMuscle.name,
          onSelect: (key) {
            if (key == null) return;
            final match = BodyMuscleGroup.values.firstWhere(
              (g) => g.name == key,
            );
            _selectMuscle(match, autoFlipToMuscle: true);
          },
        ),
        const SizedBox(height: 14),
        IronCard(
          padding: const EdgeInsets.all(16),
          borderColor: AppColors.kiwiLime.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.kiwiLime,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      info.name(isArabic: strings.isArabic),
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.kiwiLime,
                      ),
                    ),
                  ),
                  Text(
                    info.name(isArabic: !strings.isArabic),
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.secondaryGray,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                strings.primaryMusclesLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.secondaryGray,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in info.primaryMuscles(
                    isArabic: strings.isArabic,
                  ))
                    IronMetaPill(label: m, accentColor: AppColors.kiwiLime),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                strings.secondaryMusclesLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.secondaryGray,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final m in info.secondaryMuscles(
                    isArabic: strings.isArabic,
                  ))
                    IronMetaPill(label: m),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                strings.involvedJointsLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.secondaryGray,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final j in info.involvedJoints)
                    IronMetaPill(
                      label: MuscleMapCatalog.jointLabel(
                        j,
                        isArabic: strings.isArabic,
                      ),
                      icon: Icons.hub_outlined,
                      accentColor: AppColors.electricBlue,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IronCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.electricBlue.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppColors.electricBlue.withValues(alpha: 0.4),
                  ),
                ),
                child: const Icon(
                  Icons.history_rounded,
                  color: AppColors.electricBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.muscleHistoryTitle,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (history.sessions == 0)
                      Text(
                        strings.notTrainedYetLabel,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      )
                    else
                      Text(
                        '${strings.muscleLastTrainedLabel(history.lastDate ?? '')} • ${strings.muscleSessionsSetsSummary(history.sessions, history.sets)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.kiwiLime,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          strings.matchingExercisesTitle,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (_isLoadingExercises && exercises.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: IronLoader(skeleton: true, message: strings.loading),
          )
        else if (exercises.isEmpty)
          IronCard(
            padding: const EdgeInsets.all(16),
            child: Text(
              strings.noExercisesFoundTitle,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
          )
        else
          for (var i = 0; i < exercises.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _MuscleExerciseActionCard(
              exercise: exercises[i],
              strings: strings,
              onOpenDetail: () =>
                  context.push(AppRoutes.exerciseDetailPath(exercises[i].id)),
              onTrainNow: isGuest
                  ? () => showGuestAuthGateModal(context, ref)
                  : () => context.push(
                      AppRoutes.logWorkoutPath(exerciseId: exercises[i].id),
                      extra: exercises[i],
                    ),
            ),
          ],
      ],
    );
  }
}

class _SideToggleSegmentedPill extends StatelessWidget {
  const _SideToggleSegmentedPill({
    required this.frontLabel,
    required this.backLabel,
    required this.isBackView,
    required this.onChanged,
  });

  final String frontLabel;
  final String backLabel;
  final bool isBackView;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SideSegmentButton(
            label: frontLabel,
            selected: !isBackView,
            onTap: () => onChanged(false),
          ),
          _SideSegmentButton(
            label: backLabel,
            selected: isBackView,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _SideSegmentButton extends StatelessWidget {
  const _SideSegmentButton({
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.kiwiLime : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: selected ? AppColors.nearBlack : AppColors.secondaryGray,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _MuscleExerciseActionCard extends StatelessWidget {
  const _MuscleExerciseActionCard({
    required this.exercise,
    required this.strings,
    required this.onOpenDetail,
    required this.onTrainNow,
  });

  final Exercise exercise;
  final AppStrings strings;
  final VoidCallback onOpenDetail;
  final VoidCallback onTrainNow;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return IronCard(
      onTap: onOpenDetail,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ExerciseThumbnail(
            url: exercise.thumbnailUrl,
            size: 48,
            borderRadius: 12,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Directionality(
                  textDirection: strings.isArabic && exercise.nameAr != null
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: Text(
                    exercise.localizedName(strings.isArabic),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                if (exercise.equipment != null &&
                    exercise.equipment!.trim().isNotEmpty)
                  IronMetaPill(
                    label: strings.translateEquipment(exercise.equipment),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IronTactile(
            pressedScale: 0.94,
            child: InkWell(
              onTap: onTrainNow,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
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
                    Text(
                      strings.trainNowShort,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.nearBlack,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
