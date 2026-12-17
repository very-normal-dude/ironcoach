import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/data/models/stats.dart';
import 'package:iron_coach/data/models/streak_freeze.dart';
import 'package:iron_coach/data/models/training_plan.dart';
import 'package:iron_coach/data/models/user.dart';
import 'package:iron_coach/data/repositories/local_settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

ActivityDay workout(String date, [int count = 1]) =>
    ActivityDay(date: date, workouts: count, sets: 2, volumeKg: 20);

void main() {
  final start = DateTime(2026, 12, 21, 23, 45);
  final activity = [workout('2026-12-19'), workout('2026-12-20', 2)];

  for (final days in [1, 13, 27, 30]) {
    test('$days days include today and expire on the next local date', () {
      final freeze = StreakFreeze(days: days).toggle(true, start);
      final last = DateTime(2026, 12, 20 + days, 23, 59);
      final next = DateTime(2026, 12, 21 + days);
      expect(freeze.remaining(start), days);
      expect(freeze.remaining(last), 1);
      expect(freeze.remaining(next), 0);
      expect(freeze.protectedDates.length, days);

      WorkoutStreakSummary summary(DateTime date, {bool resumed = false}) =>
          computeWorkoutStreakSummary(
            [...activity, if (resumed) workout(streakDateKey(date))],
            freeze: freeze,
            anchorDate: date,
          );
      expect(summary(last).freezeActive, isTrue);
      expect(summary(last).consecutiveDays, 2);
      expect(summary(last).totalWorkouts, 3);
      expect(summary(last).workoutsThisWeek, 0);
      expect(summary(next).freezeActive, isFalse);
      expect(summary(next).consecutiveDays, 2);
      expect(summary(next, resumed: true).consecutiveDays, 3);
      expect(summary(next, resumed: true).consecutiveWeeks, 2);
      expect(summary(next.add(const Duration(days: 1))).consecutiveDays, 0);
    });
  }

  test(
    'bounds, resizing, cancellation and another freeze keep completed days',
    () {
      final freeze = const StreakFreeze().resize(90, start).toggle(true, start);
      final day3 = DateTime(2026, 12, 23);
      expect(freeze.days, 30);
      expect(freeze.resize(0, day3).days, 3);
      expect(freeze.resize(13, day3).remaining(day3), 11);
      final ended = freeze.toggle(false, day3);
      expect(ended.protectedDates, {'2026-12-21', '2026-12-22'});
      final second = ended
          .resize(-1, day3)
          .toggle(true, DateTime(2026, 12, 24));
      expect(second.days, 1);
      expect(second.protectedDates, {'2026-12-21', '2026-12-22', '2026-12-24'});
      final summary = computeWorkoutStreakSummary(
        [...activity, workout('2026-12-23'), workout('2026-12-24')],
        freeze: second,
        anchorDate: DateTime(2026, 12, 25),
      );
      expect(summary.consecutiveDays, 4);
      expect(summary.totalWorkouts, 5);
    },
  );

  test('no retroactive protection, no invented workouts or weeks', () {
    final freeze = const StreakFreeze(days: 13).toggle(true, start);
    final summary = computeWorkoutStreakSummary(
      [workout('2026-12-13')],
      freeze: freeze,
      anchorDate: start,
    );
    expect(summary.consecutiveDays, 0);
    expect(summary.consecutiveWeeks, 0);
    final empty = computeWorkoutStreakSummary(
      [],
      freeze: freeze,
      anchorDate: start,
    );
    expect(empty.freezeActive, isTrue);
    expect(empty.totalWorkouts, 0);
    expect(empty.consecutiveDays, 0);
    expect(empty.consecutiveWeeks, 0);
  });

  test(
    'old weeks become a duration, dated protection is account-specific',
    () async {
      SharedPreferences.setMockInitialValues({
        LocalSettingsRepository.storageKey: jsonEncode({
          'streak_freeze_enabled': true,
          'streak_freeze_weeks': 4,
        }),
      });
      final prefs = await SharedPreferences.getInstance();
      final repo = LocalSettingsRepository(prefs: prefs);
      await repo.saveSettings(
        repo.loadSync()!.copyWith(restFlashEnabled: false),
      );
      const user = User(id: 1, email: 'test@example.com');
      final key = LocalSettingsRepository.freezeKey('A', user);
      final legacy = repo.loadFreeze(key);
      expect(legacy.days, 28);
      expect(legacy.remaining(start), 0);
      final freeze = legacy.resize(13, start).toggle(true, start);
      await repo.saveFreeze(key, freeze);
      await repo.saveSettings(const AppSettings());
      expect(repo.loadFreeze(key).remaining(DateTime(2026, 12, 22)), 12);
      expect(
        repo.loadFreeze(LocalSettingsRepository.freezeKey('B', user)).start,
        isNull,
      );
      expect(
        repo.loadFreeze(LocalSettingsRepository.freezeKey('A', null)).start,
        isNull,
      );
      await prefs.setString(key, '{');
      expect(repo.loadFreeze(key).days, 1);
    },
  );
}
