import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/api_base_url_provider.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/services/sound_service.dart';
import '../../../data/models/streak_freeze.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../auth/application/auth_provider.dart';

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

/// Reactive application settings backed by [LocalSettingsRepository].
class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final repo = ref.watch(localSettingsRepositoryProvider);
    final syncLoaded = repo.loadSync();
    if (syncLoaded != null) {
      SoundService.instance.syncEnabled(
        syncLoaded.soundEffectsEnabled,
        typing: syncLoaded.typingSoundEnabled,
      );
      return syncLoaded;
    }
    Future<void>.microtask(_hydrate);
    return const AppSettings();
  }

  Future<void> _hydrate() async {
    final loaded = await ref
        .read(localSettingsRepositoryProvider)
        .loadSettings();
    SoundService.instance.syncEnabled(
      loaded.soundEffectsEnabled,
      typing: loaded.typingSoundEnabled,
    );
    state = loaded;
  }

  Future<void> _persist(AppSettings next) async {
    state = next;
    await ref.read(localSettingsRepositoryProvider).saveSettings(next);
  }

  Future<void> setExperienceLevel(TrainingExperienceLevel level) =>
      _persist(state.copyWith(experienceLevel: level));

  Future<void> setWeightPrecision(double precisionKg) => _persist(
    state.copyWith(weightPrecisionKg: precisionKg == 0.25 ? 0.25 : 0.5),
  );

  Future<void> setWeightStep(double stepKg) =>
      _persist(state.copyWith(weightStepKg: stepKg));

  Future<void> setRestVibration(bool enabled) =>
      _persist(state.copyWith(restVibrationEnabled: enabled));

  Future<void> setRestFlash(bool enabled) =>
      _persist(state.copyWith(restFlashEnabled: enabled));

  Future<void> setRestSoundCue(bool enabled) =>
      _persist(state.copyWith(restSoundCueEnabled: enabled));

  Future<void> setTypingSoundEnabled(bool enabled) {
    SoundService.instance.typingEnabled = enabled;
    return _persist(state.copyWith(typingSoundEnabled: enabled));
  }

  Future<void> setSoundEffectsEnabled(bool enabled) async {
    final prefs =
        ref.read(sharedPreferencesProvider) ??
        await SharedPreferences.getInstance();
    await SoundService.instance.setEnabled(enabled, prefs: prefs);
    await _persist(state.copyWith(soundEffectsEnabled: enabled));
    if (enabled) {
      SoundService.instance.playTap();
    }
  }
}

/// Recheck local midnight after sleep or a time zone change.
final streakTodayProvider = Provider<DateTime>((ref) {
  final now = DateTime.now();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(midnight.difference(now), ref.invalidateSelf);
  final listener = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  ref.onDispose(listener.dispose);
  return streakDate(now);
});

final streakFreezeProvider =
    NotifierProvider<StreakFreezeNotifier, StreakFreeze>(
      StreakFreezeNotifier.new,
    );

class StreakFreezeNotifier extends Notifier<StreakFreeze> {
  late String _key;

  @override
  StreakFreeze build() {
    final user = ref.watch(authProvider.select((s) => s.user));
    _key = LocalSettingsRepository.freezeKey(
      ref.watch(apiBaseUrlProvider),
      user,
    );
    return ref.watch(localSettingsRepositoryProvider).loadFreeze(_key);
  }

  Future<void> _save(StreakFreeze next) {
    state = next;
    return ref.read(localSettingsRepositoryProvider).saveFreeze(_key, next);
  }

  Future<void> setEnabled(bool enabled) =>
      _save(state.toggle(enabled, ref.read(streakTodayProvider)));

  Future<void> setDays(int days) =>
      _save(state.resize(days, ref.read(streakTodayProvider)));
}
