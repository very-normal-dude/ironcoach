import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/nutrition_targets.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/models/stats.dart';
import '../../../data/models/training_plan.dart';
import '../../../data/models/workout.dart';
import '../../../data/repositories/meal_repository.dart';
import '../../../data/repositories/stats_repository.dart';
import '../../../data/repositories/workout_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../progress/application/progress_providers.dart';
import 'home_plan_provider.dart';

/// Aggregated real-time summary data for the Home Dashboard.
class HomeDashboardData {
  const HomeDashboardData({
    required this.todayMeals,
    required this.weeklyActivity,
    required this.recentWorkouts,
  });

  final DayMeals todayMeals;
  final List<ActivityDay> weeklyActivity;
  final List<Workout> recentWorkouts;

  int get weeklyWorkoutCount =>
      weeklyActivity.fold(0, (sum, day) => sum + day.workouts);

  int get weeklyActiveDays =>
      weeklyActivity.where((day) => day.workouts > 0 || day.sets > 0).length;

  int get weeklyTotalSets =>
      weeklyActivity.fold(0, (sum, day) => sum + day.sets);

  double get weeklyTotalVolumeKg =>
      weeklyActivity.fold(0.0, (sum, day) => sum + day.volumeKg);
}

/// Upcoming scheduled workout from the user's Mon–Sun weekly plan.
class NextScheduledWorkout {
  const NextScheduledWorkout({
    required this.weekday,
    required this.daysUntil,
    required this.template,
  });

  final int weekday;
  final int daysUntil;
  final WorkoutTemplate template;
}

/// Synchronized derived view-model combining API summaries, user profile/goals,
/// latest body weight, weekly plan, and streak progress.
class HomeDashboardSummary {
  const HomeDashboardSummary({
    required this.data,
    required this.targets,
    required this.consumedCalories,
    required this.remainingCalories,
    required this.calorieProgress,
    required this.proteinProgress,
    required this.carbsProgress,
    required this.fatProgress,
    required this.todayTemplate,
    required this.completedToday,
    required this.todayWorkoutsCount,
    required this.nextWorkout,
    required this.plannedWeeklyWorkouts,
    required this.completedWeeklyWorkouts,
    required this.weeklyWorkoutProgress,
    required this.goalProgressScore,
    required this.goal,
    required this.currentWeightKg,
    required this.streak,
  });

  final HomeDashboardData data;
  final DailyNutritionTargets? targets;
  final double consumedCalories;
  final int? remainingCalories;
  final double calorieProgress;
  final double proteinProgress;
  final double carbsProgress;
  final double fatProgress;
  final WorkoutTemplate? todayTemplate;
  final bool completedToday;
  final int todayWorkoutsCount;
  final NextScheduledWorkout? nextWorkout;
  final int plannedWeeklyWorkouts;
  final int completedWeeklyWorkouts;
  final double weeklyWorkoutProgress;
  final double goalProgressScore;
  final String? goal;
  final double? currentWeightKg;
  final WorkoutStreakSummary streak;

  bool get isOverCalorieTarget =>
      remainingCalories != null && remainingCalories! < 0;
}

String _isoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

double _safeRatio(double numerator, num? denominator) {
  if (denominator == null || denominator <= 0 || !numerator.isFinite) {
    return 0.0;
  }
  return (numerator / denominator).clamp(0.0, 1.0);
}

final homeDashboardProvider = FutureProvider<HomeDashboardData>((ref) async {
  // Refetch whenever the signed-in user changes.
  final userId = ref.watch(authProvider.select((state) => state.user?.id));
  if (userId == null) {
    return const HomeDashboardData(
      todayMeals: DayMeals(
        date: '',
        totals: Macros(calories: 0, proteinG: 0, carbsG: 0, fatG: 0),
        entries: <MealLog>[],
      ),
      weeklyActivity: <ActivityDay>[],
      recentWorkouts: <Workout>[],
    );
  }

  final mealRepo = ref.watch(mealRepositoryProvider);
  final statsRepo = ref.watch(statsRepositoryProvider);
  final workoutRepo = ref.watch(workoutRepositoryProvider);

  final results = await Future.wait<dynamic>([
    mealRepo.getMealsForDay(),
    statsRepo.getActivity(days: 7),
    workoutRepo.listWorkouts(limit: 3),
  ]);

  return HomeDashboardData(
    todayMeals: results[0] as DayMeals,
    weeklyActivity: results[1] as List<ActivityDay>,
    recentWorkouts: results[2] as List<Workout>,
  );
});

/// Pure derived provider that synchronously recalculates targets, remaining
/// calories/macros, today's/next workout status, and goal progress whenever
/// meals, workouts, profile metrics, body weight, schedule, or goals change.
final homeDashboardSummaryProvider = Provider<AsyncValue<HomeDashboardSummary>>(
  (ref) {
    final dashboardAsync = ref.watch(homeDashboardProvider);
    final user = ref.watch(authProvider.select((s) => s.user));
    final bodyWeights = ref.watch(bodyWeightProvider);
    final calculatorWeight = ref.watch(calorieCalculatorWeightProvider);
    final schedule = ref.watch(weeklyScheduleProvider);
    final streak = ref.watch(workoutStreakProvider);

    return dashboardAsync.whenData((data) {
      final now = DateTime.now();
      final todayIso = _isoDate(now);
      final latestBodyWeight = bodyWeights.isNotEmpty
          ? bodyWeights.last.weightKg
          : null;
      final currentWeightKg = latestBodyWeight ?? user?.weightKg;

      final targets = NutritionTargetsCalculator.calculate(
        user: user,
        latestBodyWeightKg: calculatorWeight,
      );

      final totals = data.todayMeals.totals;
      final consumedCalories = totals.calories.isFinite && totals.calories >= 0
          ? totals.calories
          : 0.0;
      final remainingCalories =
          targets == null || data.todayMeals.entries.isEmpty
          ? null
          : targets.calorieTarget - consumedCalories.round();

      final calorieProgress = _safeRatio(
        consumedCalories,
        targets?.calorieTarget,
      );
      final proteinProgress = _safeRatio(
        totals.proteinG,
        targets?.proteinTargetG,
      );
      final carbsProgress = _safeRatio(totals.carbsG, targets?.carbsTargetG);
      final fatProgress = _safeRatio(totals.fatG, targets?.fatTargetG);

      final todayTemplate = schedule.templateForWeekday(now.weekday);

      var activityTodayCount = 0;
      for (final day in data.weeklyActivity) {
        if (day.date == todayIso && day.workouts > 0) {
          activityTodayCount += day.workouts;
        }
      }
      final recentTodayCount = data.recentWorkouts
          .where((w) => w.date == todayIso)
          .length;
      final todayWorkoutsCount = math.max(activityTodayCount, recentTodayCount);
      final completedToday = todayWorkoutsCount > 0;

      NextScheduledWorkout? nextWorkout;
      for (var offset = 1; offset <= 7; offset++) {
        final weekday = ((now.weekday - 1 + offset) % 7) + 1;
        final template = schedule.templateForWeekday(weekday);
        if (template != null) {
          nextWorkout = NextScheduledWorkout(
            weekday: weekday,
            daysUntil: offset,
            template: template,
          );
          break;
        }
      }

      var plannedDaysCount = 0;
      for (var weekday = 1; weekday <= 7; weekday++) {
        if (schedule.templateForWeekday(weekday) != null) {
          plannedDaysCount++;
        }
      }
      final plannedWeeklyWorkouts = plannedDaysCount > 0 ? plannedDaysCount : 3;
      final completedWeeklyWorkouts = math.max(
        streak.workoutsThisWeek,
        data.weeklyWorkoutCount,
      );
      final weeklyWorkoutProgress = _safeRatio(
        completedWeeklyWorkouts.toDouble(),
        plannedWeeklyWorkouts,
      );

      double goalProgressScore = weeklyWorkoutProgress;
      if (targets != null && remainingCalories != null) {
        final nutritionAlignment = remainingCalories >= 0
            ? calorieProgress
            : (1.0 -
                      ((consumedCalories - targets.calorieTarget) /
                          targets.calorieTarget))
                  .clamp(0.0, 1.0);
        goalProgressScore =
            ((weeklyWorkoutProgress * 0.5) +
                    (proteinProgress * 0.25) +
                    (nutritionAlignment * 0.25))
                .clamp(0.0, 1.0);
      }

      return HomeDashboardSummary(
        data: data,
        targets: targets,
        consumedCalories: consumedCalories,
        remainingCalories: remainingCalories,
        calorieProgress: calorieProgress,
        proteinProgress: proteinProgress,
        carbsProgress: carbsProgress,
        fatProgress: fatProgress,
        todayTemplate: todayTemplate,
        completedToday: completedToday,
        todayWorkoutsCount: todayWorkoutsCount,
        nextWorkout: nextWorkout,
        plannedWeeklyWorkouts: plannedWeeklyWorkouts,
        completedWeeklyWorkouts: completedWeeklyWorkouts,
        weeklyWorkoutProgress: weeklyWorkoutProgress,
        goalProgressScore: goalProgressScore,
        goal: user?.goal,
        currentWeightKg: currentWeightKg,
        streak: streak,
      );
    });
  },
);
