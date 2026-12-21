import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/exercise_repository.dart';
import '../../../data/repositories/guest_catalog_data.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../settings/application/settings_provider.dart';
import 'muscle_map_data.dart';
import 'muscle_map_painter.dart';
import 'muscle_svg_paths.dart';
import 'workout_widgets.dart';

/// Per-exercise metadata snapshot passed from [LogWorkoutScreen] into
/// [WorkoutSummaryScreen].
class WorkoutSummaryExerciseInput {
  const WorkoutSummaryExerciseInput({
    required this.exercise,
    this.lastSession,
    this.detail,
  });

  final Exercise exercise;
  final LastSession? lastSession;
  final ExerciseDetail? detail;
}

/// Complete session snapshot consumed by [WorkoutSummaryScreen].
class WorkoutSummaryInput {
  const WorkoutSummaryInput({
    required this.workout,
    required this.elapsedDuration,
    required this.exercises,
    required this.previousWorkouts,
  });

  final Workout workout;
  final Duration elapsedDuration;
  final List<WorkoutSummaryExerciseInput> exercises;
  final List<Workout> previousWorkouts;
}

class _PrAchievement {
  const _PrAchievement({
    required this.exerciseId,
    required this.exerciseName,
    required this.bestSet,
  });

  final int exerciseId;
  final String exerciseName;
  final WorkoutSet bestSet;
}

enum _SessionComparisonStatus { firstTime, newPr, improved, matched, lighter }

class _NextTimeTarget {
  const _NextTimeTarget({
    required this.targetDisplay,
    required this.deltaBadge,
  });

  final String targetDisplay;
  final String deltaBadge;
}

class _ExerciseSummaryItem {
  const _ExerciseSummaryItem({
    required this.exerciseId,
    required this.exerciseName,
    required this.nameDirection,
    required this.muscleGroup,
    required this.todaySets,
    required this.previousSets,
    required this.status,
    required this.volumeDeltaPercent,
    required this.nextTarget,
  });

  final int exerciseId;
  final String exerciseName;
  final TextDirection nameDirection;
  final String muscleGroup;
  final List<WorkoutSet> todaySets;
  final List<({double weightKg, int reps})> previousSets;
  final _SessionComparisonStatus status;
  final int? volumeDeltaPercent;
  final _NextTimeTarget nextTarget;
}

/// Rich Workout Completed Summary screen shown automatically right after a
/// workout session is saved in `LogWorkoutScreen`.
class WorkoutSummaryScreen extends ConsumerStatefulWidget {
  const WorkoutSummaryScreen({super.key, required this.input});

  final WorkoutSummaryInput input;

  @override
  ConsumerState<WorkoutSummaryScreen> createState() =>
      _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends ConsumerState<WorkoutSummaryScreen> {
  bool _playedSummary = false;
  final Map<int, ExerciseDetail> _resolvedDetails = <int, ExerciseDetail>{};

  @override
  void initState() {
    super.initState();
    for (final entry in widget.input.exercises) {
      final localDetail =
          entry.detail ??
          GuestCatalogData.findExerciseDetailById(entry.exercise.id);
      if (localDetail != null) {
        _resolvedDetails[entry.exercise.id] = localDetail;
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_enrichExerciseDetails());
    });
  }

  Future<void> _enrichExerciseDetails() async {
    final missingIds = widget.input.exercises
        .map((e) => e.exercise.id)
        .where((id) => !_resolvedDetails.containsKey(id))
        .toSet();
    if (missingIds.isEmpty) return;

    final repo = ref.read(exerciseRepositoryProvider);
    final fetched = <int, ExerciseDetail>{};
    await Future.wait(
      missingIds.map((id) async {
        try {
          fetched[id] = await repo.getExercise(id);
        } catch (_) {
          // Non-blocking enrichment: muscle_group fallback is already active.
        }
      }),
    );

    if (mounted && fetched.isNotEmpty) {
      setState(() {
        _resolvedDetails.addAll(fetched);
      });
    }
  }

  void _closeSummary({bool withFeedback = false}) {
    if (withFeedback) {
      HapticFeedback.selectionClick();
      SoundService.instance.playTap();
    }
    Navigator.of(context).pop();
  }

  static double _estimate1Rm(double weightKg, int reps) {
    if (reps <= 1) return weightKg;
    return weightKg * (1.0 + reps / 30.0);
  }

  static String _formatDuration(Duration duration) {
    final total = duration.inSeconds < 0 ? 0 : duration.inSeconds;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final seconds = total % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  static String _formatNumberCompact(
    double value, {
    required bool useGrouping,
  }) {
    final isWhole = (value - value.roundToDouble()).abs() < 0.05;
    if (useGrouping) {
      final formatter = isWhole
          ? NumberFormat('#,##0')
          : NumberFormat('#,##0.0');
      return formatter.format(value);
    }
    return formatWeightValue(value);
  }

  static Set<BodyMuscleGroup> _mapMuscleStringToGroups(String raw) {
    final key = raw.trim().toLowerCase();
    if (key.isEmpty) return const <BodyMuscleGroup>{};

    return switch (key) {
      'chest' ||
      'pectoralis major' ||
      'pectoralis minor' => const <BodyMuscleGroup>{BodyMuscleGroup.chest},
      'shoulders' ||
      'anterior deltoid' ||
      'anterior deltoids' ||
      'lateral deltoid' ||
      'posterior deltoid' ||
      'posterior deltoids' ||
      'rear deltoids' ||
      'deltoids' => const <BodyMuscleGroup>{BodyMuscleGroup.shoulders},
      'biceps' ||
      'biceps brachii' ||
      'brachialis' => const <BodyMuscleGroup>{BodyMuscleGroup.biceps},
      'triceps' ||
      'triceps long head' ||
      'lateral & medial heads' ||
      'anconeus' => const <BodyMuscleGroup>{BodyMuscleGroup.triceps},
      'forearms' || 'brachioradialis' || 'wrist flexors & extensors' =>
        const <BodyMuscleGroup>{BodyMuscleGroup.forearms},
      'abdominals' ||
      'abs' ||
      'core' ||
      'rectus abdominis' ||
      'obliques' ||
      'transverse abdominis' => const <BodyMuscleGroup>{BodyMuscleGroup.abs},
      'lats' ||
      'latissimus dorsi' ||
      'middle back' ||
      'rhomboids' ||
      'traps' ||
      'trapezius' ||
      'neck' => const <BodyMuscleGroup>{BodyMuscleGroup.upperBack},
      'lower back' ||
      'erector spinae' ||
      'multifidus' => const <BodyMuscleGroup>{BodyMuscleGroup.lowerBack},
      'quadriceps' ||
      'quads' ||
      'adductors' ||
      'rectus femoris' ||
      'vastus lateralis' ||
      'vastus medialis' => const <BodyMuscleGroup>{BodyMuscleGroup.quads},
      'hamstrings' ||
      'biceps femoris' ||
      'semitendinosus' ||
      'semimembranosus' => const <BodyMuscleGroup>{BodyMuscleGroup.hamstrings},
      'glutes' ||
      'abductors' ||
      'gluteus maximus' ||
      'gluteus medius' ||
      'hip flexors' => const <BodyMuscleGroup>{BodyMuscleGroup.glutes},
      'calves' ||
      'gastrocnemius' ||
      'soleus' ||
      'tibialis' => const <BodyMuscleGroup>{BodyMuscleGroup.calves},
      _ => _fuzzyMuscleLookup(key),
    };
  }

  static Set<BodyMuscleGroup> _fuzzyMuscleLookup(String key) {
    final result = <BodyMuscleGroup>{};
    if (key.contains('chest') || key.contains('pec')) {
      result.add(BodyMuscleGroup.chest);
    }
    if (key.contains('delt') || key.contains('shoulder')) {
      result.add(BodyMuscleGroup.shoulders);
    }
    if (key.contains('bicep') && !key.contains('femoris')) {
      result.add(BodyMuscleGroup.biceps);
    }
    if (key.contains('tricep')) {
      result.add(BodyMuscleGroup.triceps);
    }
    if (key.contains('forearm')) {
      result.add(BodyMuscleGroup.forearms);
    }
    if (key.contains('abdom') ||
        key.contains('core') ||
        key.contains('obliq')) {
      result.add(BodyMuscleGroup.abs);
    }
    if (key.contains('lat') ||
        key.contains('trap') ||
        key.contains('middle back') ||
        key.contains('upper back')) {
      result.add(BodyMuscleGroup.upperBack);
    }
    if (key.contains('lower back') || key.contains('erector')) {
      result.add(BodyMuscleGroup.lowerBack);
    }
    if (key.contains('quad') || key.contains('vastus')) {
      result.add(BodyMuscleGroup.quads);
    }
    if (key.contains('hamstring') || key.contains('biceps femoris')) {
      result.add(BodyMuscleGroup.hamstrings);
    }
    if (key.contains('glute')) {
      result.add(BodyMuscleGroup.glutes);
    }
    if (key.contains('calf') ||
        key.contains('calves') ||
        key.contains('soleus')) {
      result.add(BodyMuscleGroup.calves);
    }
    return result;
  }

  ({Set<BodyMuscleGroup> primary, Set<BodyMuscleGroup> secondary})
  _computeWorkedMuscles(List<int> exerciseIds) {
    final primary = <BodyMuscleGroup>{};
    final secondary = <BodyMuscleGroup>{};
    final inputById = <int, WorkoutSummaryExerciseInput>{
      for (final item in widget.input.exercises) item.exercise.id: item,
    };

    for (final exId in exerciseIds) {
      final inputItem = inputById[exId];
      final detail = _resolvedDetails[exId];
      final primaryBefore = <BodyMuscleGroup>{};

      if (detail != null && detail.primaryMuscles.isNotEmpty) {
        for (final raw in detail.primaryMuscles) {
          primaryBefore.addAll(_mapMuscleStringToGroups(raw));
        }
      }
      if (primaryBefore.isEmpty && inputItem != null) {
        primaryBefore.addAll(
          _mapMuscleStringToGroups(inputItem.exercise.muscleGroup),
        );
      }
      primary.addAll(primaryBefore);

      if (detail != null && detail.secondaryMuscles.isNotEmpty) {
        for (final raw in detail.secondaryMuscles) {
          secondary.addAll(_mapMuscleStringToGroups(raw));
        }
      } else {
        for (final group in primaryBefore) {
          final info = MuscleMapCatalog.info(group);
          for (final raw in info.secondaryMusclesEn) {
            secondary.addAll(_mapMuscleStringToGroups(raw));
          }
        }
      }
    }

    secondary.removeAll(primary);
    return (primary: primary, secondary: secondary);
  }

  ({List<_PrAchievement> prs, List<_ExerciseSummaryItem> exerciseItems})
  _computeAnalysis(AppStrings strings, AppSettings settings) {
    final groupedSets = <int, List<WorkoutSet>>{};
    for (final set in widget.input.workout.sets) {
      if (set.setType == 'warmup') continue;
      groupedSets.putIfAbsent(set.exerciseId, () => <WorkoutSet>[]).add(set);
    }

    final inputById = <int, WorkoutSummaryExerciseInput>{
      for (final item in widget.input.exercises) item.exercise.id: item,
    };

    // Historical bests and most-recent sets from local workout history
    // (excluding the newly saved workout).
    final priorBest1RmByExercise = <int, double>{};
    final priorMostRecentSetsByExercise =
        <int, List<({double weightKg, int reps})>>{};

    for (final pastWorkout in widget.input.previousWorkouts) {
      if (pastWorkout.date.compareTo(widget.input.workout.date) > 0 ||
          (pastWorkout.date == widget.input.workout.date &&
              pastWorkout.id >= widget.input.workout.id)) {
        continue;
      }
      final setsInWorkout = <int, List<({double weightKg, int reps})>>{};
      for (final set in pastWorkout.sets) {
        if (set.setType == 'warmup') continue;
        final est = set.estimated1rmKg > 0
            ? set.estimated1rmKg
            : _estimate1Rm(set.weightKg, set.reps);
        final prevBest = priorBest1RmByExercise[set.exerciseId];
        if (prevBest == null || est > prevBest) {
          priorBest1RmByExercise[set.exerciseId] = est;
        }
        setsInWorkout
            .putIfAbsent(
              set.exerciseId,
              () => <({double weightKg, int reps})>[],
            )
            .add((weightKg: set.weightKg, reps: set.reps));
      }
      for (final entry in setsInWorkout.entries) {
        priorMostRecentSetsByExercise.putIfAbsent(entry.key, () => entry.value);
      }
    }

    final prs = <_PrAchievement>[];
    final items = <_ExerciseSummaryItem>[];
    final unitLabel = settings.preferredUnitLabel(strings);

    for (final entry in groupedSets.entries) {
      final exId = entry.key;
      final todaySets = entry.value;
      final inputItem = inputById[exId];
      final detail = _resolvedDetails[exId];
      final englishName = inputItem?.exercise.name ?? detail?.name;
      final arabicName = inputItem?.exercise.nameAr ?? detail?.nameAr;
      final useArabic =
          strings.isArabic && (arabicName != null || englishName == null);
      final exName =
          (useArabic ? arabicName : englishName) ??
          strings.exerciseFallbackName(exId);
      final muscleGroup =
          inputItem?.exercise.muscleGroup ?? detail?.muscleGroup ?? '';
      final equipment = inputItem?.exercise.equipment ?? detail?.equipment;

      // Determine previous sets: prefer explicit LastSession from logger,
      // fallback to most recent workout in local history.
      final List<({double weightKg, int reps})> previousSets;
      final lastSession = inputItem?.lastSession;
      if (lastSession != null &&
          lastSession.hasHistory &&
          lastSession.date!.compareTo(widget.input.workout.date) <= 0) {
        previousSets = lastSession.sets
            .map((s) => (weightKg: s.weightKg, reps: s.reps))
            .toList(growable: false);
      } else {
        previousSets =
            priorMostRecentSetsByExercise[exId] ??
            const <({double weightKg, int reps})>[];
      }

      // Incorporate lastSession into priorBest1Rm if local history had fewer entries.
      var priorBest1Rm = priorBest1RmByExercise[exId];
      if (previousSets.isNotEmpty) {
        for (final prev in previousSets) {
          final est = _estimate1Rm(prev.weightKg, prev.reps);
          if (priorBest1Rm == null || est > priorBest1Rm) {
            priorBest1Rm = est;
          }
        }
      }

      // Find today's top working set (highest 1RM, tie-break by weight, reps).
      var bestSet = todaySets.first;
      var best1Rm = bestSet.estimated1rmKg > 0
          ? bestSet.estimated1rmKg
          : _estimate1Rm(bestSet.weightKg, bestSet.reps);
      for (final s in todaySets.skip(1)) {
        final est = s.estimated1rmKg > 0
            ? s.estimated1rmKg
            : _estimate1Rm(s.weightKg, s.reps);
        if (est > best1Rm + 0.01 ||
            ((est - best1Rm).abs() <= 0.01 &&
                (s.weightKg > bestSet.weightKg ||
                    (s.weightKg == bestSet.weightKg &&
                        s.reps > bestSet.reps)))) {
          bestSet = s;
          best1Rm = est;
        }
      }

      // Local history can be incomplete. Only the server can confirm a PR.
      final isPr = todaySets.any((s) => s.isPr);
      if (isPr) {
        prs.add(
          _PrAchievement(
            exerciseId: exId,
            exerciseName: exName,
            bestSet: bestSet,
          ),
        );
      }

      final todayVolume = todaySets.fold<double>(
        0.0,
        (sum, s) => sum + s.weightKg * s.reps,
      );
      final prevVolume = previousSets.fold<double>(
        0.0,
        (sum, s) => sum + s.weightKg * s.reps,
      );

      final _SessionComparisonStatus status;
      int? deltaPct;
      if (previousSets.isEmpty) {
        status = _SessionComparisonStatus.firstTime;
      } else {
        if (prevVolume > 0) {
          deltaPct = (((todayVolume - prevVolume) / prevVolume) * 100).round();
        }
        if (isPr) {
          status = _SessionComparisonStatus.newPr;
        } else if (todayVolume > prevVolume + 0.5 ||
            (priorBest1Rm != null && best1Rm > priorBest1Rm + 0.05)) {
          status = _SessionComparisonStatus.improved;
        } else if ((todayVolume - prevVolume).abs() <= 0.5) {
          status = _SessionComparisonStatus.matched;
        } else {
          status = _SessionComparisonStatus.lighter;
        }
      }

      final nextTarget = _buildNextTimeTarget(
        topSet: bestSet,
        equipment: equipment,
        settings: settings,
        strings: strings,
        unitLabel: unitLabel,
      );

      items.add(
        _ExerciseSummaryItem(
          exerciseId: exId,
          exerciseName: exName,
          nameDirection: useArabic ? TextDirection.rtl : TextDirection.ltr,
          muscleGroup: muscleGroup,
          todaySets: todaySets,
          previousSets: previousSets,
          status: status,
          volumeDeltaPercent: deltaPct,
          nextTarget: nextTarget,
        ),
      );
    }

    return (prs: prs, exerciseItems: items);
  }

  _NextTimeTarget _buildNextTimeTarget({
    required WorkoutSet topSet,
    required String? equipment,
    required AppSettings settings,
    required AppStrings strings,
    required String unitLabel,
  }) {
    final isBodyweight = (equipment ?? '').trim().toLowerCase() == 'body only';
    final currentWeightPref = settings.toPreferredWeight(topSet.weightKg);
    final increment = settings.preferredWeightStep();

    // If bodyweight or lower rep range (< 8 reps), progress reps first (+1-2 reps)
    // unless already at max allowed 30 reps.
    if ((isBodyweight || topSet.reps < 8) && topSet.reps < 30) {
      final minNextReps = math.min(30, topSet.reps + 1);
      final maxNextReps = math.min(30, topSet.reps + 2);
      final repsRangeText = minNextReps == maxNextReps
          ? '$minNextReps'
          : '$minNextReps–$maxNextReps';
      final weightText = settings.formatWeight(currentWeightPref);
      return _NextTimeTarget(
        targetDisplay: '$repsRangeText×$weightText $unitLabel',
        deltaBadge: minNextReps == maxNextReps
            ? '${strings.increaseTargetBadge} (+1)'
            : '${strings.increaseTargetBadge} (${strings.repsDeltaShort(1, 2)})',
      );
    }

    // Otherwise recommend progressive weight increase (+2.5 kg / +5 lbs).
    final nextWeightPref = settings.roundWeight(currentWeightPref + increment);
    final nextWeightText = settings.formatWeight(nextWeightPref);
    final targetReps = topSet.reps >= 30 ? 12 : topSet.reps;
    final stepText = settings.formatWeight(increment);
    return _NextTimeTarget(
      targetDisplay: '$targetReps×$nextWeightText $unitLabel',
      deltaBadge: '${strings.increaseTargetBadge} (+$stepText $unitLabel)',
    );
  }

  String _formatSetsCompact(
    List<({double weightKg, int reps})> sets,
    AppSettings settings,
    String unitLabel,
  ) {
    final parts = sets
        .map((s) => '${s.reps}×${settings.formatPreferredWeight(s.weightKg)}')
        .join(' • ');
    return '$parts $unitLabel';
  }

  Future<void> _copyShareSummary({
    required AppStrings strings,
    required AppSettings settings,
    required String durationText,
    required String volumeText,
    required int totalSets,
    required List<_PrAchievement> prs,
    required List<_ExerciseSummaryItem> exerciseItems,
  }) async {
    final unitLabel = settings.preferredUnitLabel(strings);
    final buffer = StringBuffer()
      ..writeln(strings.workoutSummaryShareHeader)
      ..writeln(widget.input.workout.date);
    if (widget.input.workout.notes != null &&
        widget.input.workout.notes!.trim().isNotEmpty) {
      buffer.writeln(
        '${strings.workoutSummaryShareNotesLabel}: ${widget.input.workout.notes!.trim()}',
      );
    }
    buffer
      ..writeln()
      ..writeln('⏱ ${strings.workoutSummaryDurationLabel}: $durationText')
      ..writeln('🏋️ ${strings.workoutSummaryTotalVolumeLabel}: $volumeText')
      ..writeln('📊 ${strings.workoutSummarySetsLabel}: $totalSets')
      ..writeln('🏆 ${strings.workoutSummaryPrsLabel}: ${prs.length}');

    if (prs.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('${strings.workoutSummarySharePrsHeader}:');
      for (final pr in prs) {
        final w = settings.formatPreferredWeight(pr.bestSet.weightKg);
        buffer.writeln(
          '• ${pr.exerciseName} (${pr.bestSet.reps}×$w $unitLabel)',
        );
      }
    }

    if (exerciseItems.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('${strings.workoutSummaryShareExercisesHeader}:');
      for (final item in exerciseItems) {
        final setsStr = _formatSetsCompact(
          item.todaySets
              .map((s) => (weightKg: s.weightKg, reps: s.reps))
              .toList(growable: false),
          settings,
          unitLabel,
        );
        buffer.writeln('• ${item.exerciseName}: $setsStr');
      }
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));
    HapticFeedback.lightImpact();
    SoundService.instance.playSuccess();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(strings.workoutSummaryCopiedMessage),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final settings = ref.watch(settingsProvider);
    final textTheme = Theme.of(context).textTheme;

    final workout = widget.input.workout;
    final unitLabel = settings.preferredUnitLabel(strings);
    final durationText = _formatDuration(widget.input.elapsedDuration);
    final totalSets = workout.sets.length;
    final totalVolumeKg = workout.sets.fold<double>(
      0.0,
      (sum, s) => sum + s.weightKg * s.reps,
    );
    final totalVolumePref = settings.toPreferredWeight(totalVolumeKg);
    final volumeText =
        '${_formatNumberCompact(totalVolumePref, useGrouping: true)} $unitLabel';

    final analysis = _computeAnalysis(strings, settings);
    final prs = analysis.prs;
    if (!_playedSummary) {
      _playedSummary = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        SoundService.instance.play(
          prs.isEmpty ? IronSound.workout : IronSound.record,
        );
      });
    }
    final exerciseItems = analysis.exerciseItems;
    final workedMuscles = _computeWorkedMuscles(
      exerciseItems.map((e) => e.exerciseId).toList(growable: false),
    );

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF10150E),
              AppColors.nearBlack,
              AppColors.nearBlack,
            ],
            stops: <double>[0.0, 0.34, 1.0],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              // 1. Top Bar + Celebration Header
              Row(
                children: [
                  const Spacer(),
                  IconButton(
                    key: const ValueKey<String>('workout_summary_close_btn'),
                    tooltip: strings.workoutSummaryCloseTooltip,
                    onPressed: () => _closeSummary(withFeedback: true),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.charcoal,
                      side: const BorderSide(color: AppColors.subtleBorder),
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.offWhite,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.charcoal,
                    border: Border.all(
                      color: AppColors.kiwiLime.withValues(alpha: 0.7),
                      width: 1.8,
                    ),
                    boxShadow: IronGlow.highlight,
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: AppColors.kiwiLime,
                    size: 36,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                strings.workoutCompletedTitle,
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.offWhite,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      workout.date,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.secondaryGray,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (workout.notes != null &&
                      workout.notes!.trim().isNotEmpty) ...[
                    Text(
                      '  •  ',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.secondaryGray,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        workout.notes!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),

              // 2x2 Stats Grid
              Row(
                children: [
                  Expanded(
                    child: _StatGridCard(
                      icon: Icons.timer_outlined,
                      iconColor: AppColors.kiwiLime,
                      label: strings.workoutSummaryDurationLabel,
                      value: durationText,
                      forceLtrValue: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatGridCard(
                      icon: Icons.fitness_center_rounded,
                      iconColor: AppColors.electricBlue,
                      label: strings.workoutSummaryTotalVolumeLabel,
                      value: volumeText,
                      forceLtrValue: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatGridCard(
                      icon: Icons.layers_rounded,
                      iconColor: AppColors.offWhite,
                      label: strings.workoutSummarySetsLabel,
                      value: '$totalSets',
                      forceLtrValue: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatGridCard(
                      icon: Icons.emoji_events_rounded,
                      iconColor: prs.isNotEmpty
                          ? AppColors.kiwiLime
                          : AppColors.secondaryGray,
                      label: strings.workoutSummaryPrsLabel,
                      value: '${prs.length}',
                      highlight: prs.isNotEmpty,
                      forceLtrValue: true,
                    ),
                  ),
                ],
              ),

              // New PRs List (when achieved)
              if (prs.isNotEmpty) ...[
                const SizedBox(height: 12),
                IronCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: AppColors.kiwiLime.withValues(alpha: 0.45),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < prs.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _PrAchievementRow(
                          pr: prs[i],
                          strings: strings,
                          settings: settings,
                          unitLabel: unitLabel,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // 2. Primary Action Buttons
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: IronButton(
                      key: const ValueKey<String>('workout_summary_share_btn'),
                      label: strings.shareButtonLabel,
                      icon: Icons.share_rounded,
                      variant: IronButtonVariant.secondary,
                      expanded: true,
                      onPressed: () => _copyShareSummary(
                        strings: strings,
                        settings: settings,
                        durationText: durationText,
                        volumeText: volumeText,
                        totalSets: totalSets,
                        prs: prs,
                        exerciseItems: exerciseItems,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: IronButton(
                      key: const ValueKey<String>(
                        'workout_summary_awesome_btn',
                      ),
                      label: strings.workoutSummaryAwesomeButton,
                      icon: Icons.check_rounded,
                      variant: IronButtonVariant.primary,
                      expanded: true,
                      onPressed: _closeSummary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 3. "Muscles Worked" Dual Anatomical Map
              _MusclesWorkedCard(
                primaryMuscles: workedMuscles.primary,
                secondaryMuscles: workedMuscles.secondary,
                strings: strings,
              ),
              const SizedBox(height: 18),

              // 4. "Last Time & Next Time" Progressive Overload Cards
              Text(
                strings.lastTimeNextTimeTitle,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < exerciseItems.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _OverloadExerciseCard(
                  item: exerciseItems[i],
                  strings: strings,
                  settings: settings,
                  unitLabel: unitLabel,
                  formatSets: _formatSetsCompact,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatGridCard extends StatelessWidget {
  const _StatGridCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.highlight = false,
    this.forceLtrValue = false,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final bool highlight;
  final bool forceLtrValue;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final valueWidget = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        value,
        maxLines: 1,
        style: textTheme.titleLarge?.copyWith(
          color: highlight ? AppColors.kiwiLime : AppColors.offWhite,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    return IronCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      borderColor: highlight
          ? AppColors.kiwiLime.withValues(alpha: 0.55)
          : AppColors.subtleBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.secondaryGray,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (forceLtrValue)
            Directionality(textDirection: TextDirection.ltr, child: valueWidget)
          else
            valueWidget,
        ],
      ),
    );
  }
}

class _PrAchievementRow extends StatelessWidget {
  const _PrAchievementRow({
    required this.pr,
    required this.strings,
    required this.settings,
    required this.unitLabel,
  });

  final _PrAchievement pr;
  final AppStrings strings;
  final AppSettings settings;
  final String unitLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final weightStr = settings.formatPreferredWeight(pr.bestSet.weightKg);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.kiwiLime.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.kiwiLime.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            size: 16,
            color: AppColors.kiwiLime,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              strings.newPrItemPrefix(pr.exerciseName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelLarge?.copyWith(
                color: AppColors.offWhite,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '${pr.bestSet.reps}×$weightStr $unitLabel',
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.kiwiLime,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MusclesWorkedCard extends StatelessWidget {
  const _MusclesWorkedCard({
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.strings,
  });

  final Set<BodyMuscleGroup> primaryMuscles;
  final Set<BodyMuscleGroup> secondaryMuscles;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasAnyMuscles =
        primaryMuscles.isNotEmpty || secondaryMuscles.isNotEmpty;

    return IronCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.musclesWorkedTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _LegendDot(
                color: AppColors.kiwiLime,
                label: strings.musclesWorkedPrimaryLegend,
              ),
              const SizedBox(width: 10),
              _LegendDot(
                color: AppColors.kiwiLime.withValues(alpha: 0.42),
                label: strings.musclesWorkedSecondaryLegend,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.nearBlack,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.subtleBorder),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  Expanded(
                    child: _AnatomicalHalfView(
                      label: strings.muscleMapFrontLabel,
                      isBackView: false,
                      primaryMuscles: primaryMuscles,
                      secondaryMuscles: secondaryMuscles,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 170,
                    color: AppColors.subtleBorder.withValues(alpha: 0.7),
                  ),
                  Expanded(
                    child: _AnatomicalHalfView(
                      label: strings.muscleMapBackLabel,
                      isBackView: true,
                      primaryMuscles: primaryMuscles,
                      secondaryMuscles: secondaryMuscles,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!hasAnyMuscles)
            Text(
              strings.noMusclesMappedLabel,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final group in primaryMuscles)
                  IronMetaPill(
                    label: MuscleMapCatalog.info(
                      group,
                    ).name(isArabic: strings.isArabic),
                    accentColor: AppColors.kiwiLime,
                  ),
                for (final group in secondaryMuscles)
                  IronMetaPill(
                    label: MuscleMapCatalog.info(
                      group,
                    ).name(isArabic: strings.isArabic),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppColors.secondaryGray,
            fontSize: 10.5,
          ),
        ),
      ],
    );
  }
}

class _AnatomicalHalfView extends StatelessWidget {
  const _AnatomicalHalfView({
    required this.label,
    required this.isBackView,
    required this.primaryMuscles,
    required this.secondaryMuscles,
  });

  final String label;
  final bool isBackView;
  final Set<BodyMuscleGroup> primaryMuscles;
  final Set<BodyMuscleGroup> secondaryMuscles;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 184,
          child: AspectRatio(
            aspectRatio: kMuscleSvgWidth / kMuscleSvgHeight,
            child: CustomPaint(
              painter: MuscleMapPainter(
                isBackView: isBackView,
                primaryMuscles: primaryMuscles,
                secondaryMuscles: secondaryMuscles,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.charcoal,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.subtleBorder),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.secondaryGray,
              fontWeight: FontWeight.w700,
              fontSize: 10.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _OverloadExerciseCard extends StatelessWidget {
  const _OverloadExerciseCard({
    required this.item,
    required this.strings,
    required this.settings,
    required this.unitLabel,
    required this.formatSets,
  });

  final _ExerciseSummaryItem item;
  final AppStrings strings;
  final AppSettings settings;
  final String unitLabel;
  final String Function(
    List<({double weightKg, int reps})> sets,
    AppSettings settings,
    String unitLabel,
  )
  formatSets;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final todayFormatted = formatSets(
      item.todaySets
          .map((s) => (weightKg: s.weightKg, reps: s.reps))
          .toList(growable: false),
      settings,
      unitLabel,
    );
    final previousFormatted = item.previousSets.isNotEmpty
        ? formatSets(item.previousSets, settings, unitLabel)
        : null;

    return IronCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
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
                    Directionality(
                      textDirection: item.nameDirection,
                      child: Text(
                        item.exerciseName,
                        textAlign: TextAlign.start,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (item.muscleGroup.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        strings.translateMuscle(item.muscleGroup),
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusBadge(
                status: item.status,
                volumeDeltaPercent: item.volumeDeltaPercent,
                strings: strings,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (previousFormatted != null) ...[
            _SetSummaryLine(
              label: strings.lastTimeRowLabel,
              value: previousFormatted,
              labelColor: AppColors.secondaryGray,
              valueColor: AppColors.secondaryGray,
            ),
            const SizedBox(height: 6),
          ],
          _SetSummaryLine(
            label: strings.todayRowLabel,
            value: todayFormatted,
            labelColor: AppColors.offWhite,
            valueColor: AppColors.offWhite,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.kiwiLime.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.kiwiLime.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${strings.nextTimeRowLabel}:',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.kiwiLime,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.kiwiLime.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.trending_up_rounded,
                            size: 12,
                            color: AppColors.kiwiLime,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.nextTarget.deltaBadge,
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.kiwiLime,
                              fontWeight: FontWeight.w700,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    item.nextTarget.targetDisplay,
                    textAlign: TextAlign.start,
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.kiwiLime,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SetSummaryLine extends StatelessWidget {
  const _SetSummaryLine({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label:',
          style: textTheme.labelMedium?.copyWith(
            color: labelColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              value,
              textAlign: TextAlign.start,
              style: textTheme.labelMedium?.copyWith(
                color: valueColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.status,
    required this.volumeDeltaPercent,
    required this.strings,
  });

  final _SessionComparisonStatus status;
  final int? volumeDeltaPercent;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final (String label, Color color, IconData? icon) = switch (status) {
      _SessionComparisonStatus.firstTime => (
        strings.firstTimeBadge,
        AppColors.electricBlue,
        Icons.auto_awesome_rounded,
      ),
      _SessionComparisonStatus.newPr => (
        strings.prBadge,
        AppColors.kiwiLime,
        Icons.emoji_events_rounded,
      ),
      _SessionComparisonStatus.improved => (
        (volumeDeltaPercent != null && volumeDeltaPercent! > 0)
            ? '+$volumeDeltaPercent%'
            : strings.improvedBadge,
        AppColors.kiwiLime,
        Icons.arrow_upward_rounded,
      ),
      _SessionComparisonStatus.matched => (
        strings.matchedBadge,
        AppColors.electricBlue,
        Icons.check_rounded,
      ),
      _SessionComparisonStatus.lighter => (
        (volumeDeltaPercent != null && volumeDeltaPercent! < 0)
            ? '$volumeDeltaPercent%'
            : strings.lighterBadge,
        AppColors.secondaryGray,
        null,
      ),
    };

    return IronMetaPill(label: label, accentColor: color, icon: icon);
  }
}
