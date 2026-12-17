import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/exercise.dart';
import '../../../data/models/stats.dart';
import '../../../data/models/streak_freeze.dart';
import '../../../data/repositories/exercise_repository.dart';
import '../../../data/repositories/stats_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../settings/application/settings_provider.dart';
import '../../workouts/application/workouts_providers.dart';

export 'body_weight_provider.dart';

/// Formats a [DateTime] into `YYYY-MM-DD`.
String formatStatsIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Supported activity lookback windows (`days` query param on `GET /stats/activity`).
const List<int> kActivityWindowOptions = <int>[30, 90, 365];

/// Supported muscle volume lookback windows (`days` query param on `GET /stats/muscle-volume`).
const List<int> kMuscleVolumeWindowOptions = <int>[7, 30];

/// Supported metrics for the Activity Heatmap color scale.
enum HeatmapMetric { workouts, sets, volumeKg }

/// Selected lookback window in days for the Activity & Consistency view.
final activityWindowDaysProvider = StateProvider<int>((ref) => 30);

/// Selected intensity metric for the Activity Heatmap.
final heatmapMetricProvider = StateProvider<HeatmapMetric>(
  (ref) => HeatmapMetric.workouts,
);

/// Selected lookback window in days for Muscle Volume breakdown.
final muscleVolumeWindowDaysProvider = StateProvider<int>((ref) => 7);

/// Training activity rows (`GET /stats/activity?days=...`).
final activityStatsProvider = FutureProvider<List<ActivityDay>>((ref) async {
  ref.watch(streakTodayProvider);
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) {
    return const <ActivityDay>[];
  }
  final days = ref.watch(activityWindowDaysProvider);
  return ref.read(statsRepositoryProvider).getActivity(days: days);
});

/// Aggregated activity summary + complete timeline treating missing days as zero.
class ActivityTimelineSummary {
  const ActivityTimelineSummary({
    required this.days,
    required this.timeline,
    required this.activeDays,
    required this.totalWorkouts,
    required this.totalSets,
    required this.totalVolumeKg,
  });

  final int days;
  final List<ActivityDay> timeline;
  final int activeDays;
  final int totalWorkouts;
  final int totalSets;
  final double totalVolumeKg;
}

/// Builds a continuous [days]-day timeline ending on [anchorDate] (inclusive),
/// filling missing days (where the user did not train) with zero activity.
ActivityTimelineSummary buildActivityTimelineSummary(
  List<ActivityDay> rawStats,
  int days, {
  DateTime? anchorDate,
}) {
  final today = streakDate(anchorDate ?? DateTime.now());
  final byDate = <String, ActivityDay>{
    for (final row in rawStats) row.date: row,
  };

  var activeDays = 0;
  var totalWorkouts = 0;
  var totalSets = 0;
  var totalVolumeKg = 0.0;

  final timeline = List<ActivityDay>.generate(days, (index) {
    final day = today.subtract(Duration(days: days - 1 - index));
    final iso = formatStatsIsoDate(day);
    final entry =
        byDate[iso] ??
        ActivityDay(date: iso, workouts: 0, sets: 0, volumeKg: 0);
    if (entry.workouts > 0 || entry.sets > 0) {
      activeDays++;
    }
    totalWorkouts += entry.workouts;
    totalSets += entry.sets;
    totalVolumeKg += entry.volumeKg;
    return entry;
  }, growable: false);

  return ActivityTimelineSummary(
    days: days,
    timeline: timeline,
    activeDays: activeDays,
    totalWorkouts: totalWorkouts,
    totalSets: totalSets,
    totalVolumeKg: totalVolumeKg,
  );
}

/// Muscle volume breakdown (`GET /stats/muscle-volume?days=...`).
final muscleVolumeStatsProvider = FutureProvider<List<MuscleVolume>>((
  ref,
) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) {
    return const <MuscleVolume>[];
  }
  final days = ref.watch(muscleVolumeWindowDaysProvider);
  return ref.read(statsRepositoryProvider).getMuscleVolume(days: days);
});

/// Selected exercise in the Progress screen's 1RM inspector.
final selectedProgressExerciseProvider = StateProvider<Exercise?>(
  (ref) => null,
);

/// Quick-pick list of recently logged exercises derived from workout history
/// and the exercise name cache, falling back to popular library exercises.
final progressQuickExercisesProvider = Provider<List<Exercise>>((ref) {
  final historyAsync = ref.watch(workoutHistoryProvider);
  final nameCache = ref.watch(exerciseNameCacheProvider);

  final seen = <int>{};
  final logged = <Exercise>[];

  final workouts = historyAsync.valueOrNull ?? const [];
  for (final workout in workouts) {
    for (final set in workout.sets) {
      if (seen.add(set.exerciseId)) {
        final names = nameCache[set.exerciseId];
        if (names != null && names.name.trim().isNotEmpty) {
          logged.add(
            Exercise(
              id: set.exerciseId,
              name: names.name,
              nameAr: names.nameAr,
              muscleGroup: '',
            ),
          );
        }
      }
    }
  }
  return logged;
});

/// Searches exercises for the Progress 1RM inspector picker (`GET /exercises`).
final progressExerciseSearchProvider =
    FutureProvider.family<List<Exercise>, String>((ref, query) async {
      final results = await ref
          .read(exerciseRepositoryProvider)
          .listExercises(
            q: query.trim().isEmpty ? null : query.trim(),
            limit: 30,
            offset: 0,
          );
      Future<void>.microtask(() {
        ref.read(exerciseNameCacheProvider.notifier).seedExercises(results);
      });
      return results;
    });
