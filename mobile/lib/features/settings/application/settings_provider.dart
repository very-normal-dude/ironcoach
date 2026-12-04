import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/locale_provider.dart';
import '../../../core/services/sound_service.dart';
import '../../../data/repositories/local_settings_repository.dart';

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
      SoundService.instance.syncEnabled(syncLoaded.soundEffectsEnabled);
      return syncLoaded;
    }
    Future<void>.microtask(_hydrate);
    return const AppSettings();
  }

  Future<void> _hydrate() async {
    final loaded = await ref
        .read(localSettingsRepositoryProvider)
        .loadSettings();
    SoundService.instance.syncEnabled(loaded.soundEffectsEnabled);
    state = loaded;
  }

  Future<void> _persist(AppSettings next) async {
    state = next;
    await ref.read(localSettingsRepositoryProvider).saveSettings(next);
  }

  Future<void> setExerciseDisplayMode(ExerciseDisplayMode mode) =>
      _persist(state.copyWith(exerciseDisplayMode: mode));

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

  Future<void> setStreakFreezeEnabled(bool enabled) =>
      _persist(state.copyWith(streakFreezeEnabled: enabled));

  Future<void> setStreakFreezeWeeks(int weeks) =>
      _persist(state.copyWith(streakFreezeWeeks: weeks.clamp(1, 4)));
}
