import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/stats.dart';
import '../../../data/models/training_plan.dart';
import '../../../data/repositories/local_plan_repository.dart';
import '../../../data/repositories/stats_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../settings/application/settings_provider.dart';

final weeklyScheduleProvider =
    NotifierProvider<WeeklyScheduleNotifier, WeeklySchedule>(
      WeeklyScheduleNotifier.new,
    );

/// Reactive Mon–Sun weekly workout schedule backed by [LocalPlanRepository].
class WeeklyScheduleNotifier extends Notifier<WeeklySchedule> {
  String? _loadedScope;

  @override
  WeeklySchedule build() {
    final email = ref.watch(authProvider.select((s) => s.user?.email));
    _loadedScope = email;
    if (email == null) {
      return const WeeklySchedule();
    }

    final repo = ref.watch(localPlanRepositoryProvider);
    final sync = repo.loadSync(userScope: email);
    if (sync != null) {
      return sync;
    }

    Future<void>.microtask(() => _hydrate(email));
    return const WeeklySchedule();
  }

  Future<void> _hydrate(String scope) async {
    final loaded = await ref
        .read(localPlanRepositoryProvider)
        .loadSchedule(userScope: scope);
    if (_loadedScope != scope) return;
    state = loaded;
  }

  /// Assigns a starter [templateId] (or `null` for Rest Day) to [weekday] (`1`..`7`).
  Future<void> assignDay(int weekday, String? templateId) async {
    final updated = state.copyWithDay(weekday, templateId);
    state = updated;
    await ref
        .read(localPlanRepositoryProvider)
        .saveSchedule(updated, userScope: _loadedScope);
  }
}

/// 365-day activity summary used for Home workout streak calculation.
final yearlyActivityProvider = FutureProvider<List<ActivityDay>>((ref) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) {
    return const <ActivityDay>[];
  }
  return ref.read(statsRepositoryProvider).getActivity(days: 365);
});

/// Reactive streak metrics honoring [settingsProvider] Streak Freeze setting.
final workoutStreakProvider = Provider<WorkoutStreakSummary>((ref) {
  final activity =
      ref.watch(yearlyActivityProvider).valueOrNull ?? const <ActivityDay>[];
  final settings = ref.watch(settingsProvider);

  return computeWorkoutStreakSummary(
    activity,
    streakFreezeEnabled: settings.streakFreezeEnabled,
    maxFreezeWeeks: settings.streakFreezeWeeks,
  );
});
