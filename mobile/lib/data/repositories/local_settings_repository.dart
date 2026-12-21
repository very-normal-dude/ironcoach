import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/l10n/locale_provider.dart';
import '../models/streak_freeze.dart';
import '../models/user.dart';

/// Preferred display weight unit for workout summaries and targets.
enum PreferredWeightUnit {
  kg('kg'),
  lbs('lbs');

  const PreferredWeightUnit(this.apiValue);
  final String apiValue;

  static PreferredWeightUnit fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return normalized == 'lbs'
        ? PreferredWeightUnit.lbs
        : PreferredWeightUnit.kg;
  }
}

/// User's training experience level selected during onboarding or in profile/settings.
enum TrainingExperienceLevel {
  beginner('beginner'),
  intermediate('intermediate'),
  advanced('advanced');

  const TrainingExperienceLevel(this.apiValue);
  final String apiValue;

  static TrainingExperienceLevel fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final level in TrainingExperienceLevel.values) {
      if (level.apiValue == normalized || level.name == normalized) {
        return level;
      }
    }
    return TrainingExperienceLevel.beginner;
  }
}

/// Immutable user preferences stored locally and swappable with a backend API.
class AppSettings {
  const AppSettings({
    this.experienceLevel = TrainingExperienceLevel.beginner,
    this.preferredWeightUnit = PreferredWeightUnit.kg,
    this.weightPrecisionKg = 0.5,
    this.weightStepKg = 2.5,
    this.restVibrationEnabled = true,
    this.restFlashEnabled = true,
    this.restSoundCueEnabled = true,
    this.typingSoundEnabled = true,
    this.soundEffectsEnabled = true,
    this.defaultFreezeDays = 1,
  });

  final TrainingExperienceLevel experienceLevel;
  final PreferredWeightUnit preferredWeightUnit;
  final double weightPrecisionKg;
  final double weightStepKg;
  final bool restVibrationEnabled;
  final bool restFlashEnabled;
  final bool restSoundCueEnabled;
  final bool typingSoundEnabled;
  final bool soundEffectsEnabled;
  // Carry over the old device-wide duration until each account picks its own.
  final int defaultFreezeDays;

  static const double _kgToLbsFactor = 2.20462262185;

  AppSettings copyWith({
    TrainingExperienceLevel? experienceLevel,
    PreferredWeightUnit? preferredWeightUnit,
    double? weightPrecisionKg,
    double? weightStepKg,
    bool? restVibrationEnabled,
    bool? restFlashEnabled,
    bool? restSoundCueEnabled,
    bool? typingSoundEnabled,
    bool? soundEffectsEnabled,
  }) {
    return AppSettings(
      experienceLevel: experienceLevel ?? this.experienceLevel,
      preferredWeightUnit: preferredWeightUnit ?? this.preferredWeightUnit,
      weightPrecisionKg: weightPrecisionKg ?? this.weightPrecisionKg,
      weightStepKg: weightStepKg ?? this.weightStepKg,
      restVibrationEnabled: restVibrationEnabled ?? this.restVibrationEnabled,
      restFlashEnabled: restFlashEnabled ?? this.restFlashEnabled,
      restSoundCueEnabled: restSoundCueEnabled ?? this.restSoundCueEnabled,
      typingSoundEnabled: typingSoundEnabled ?? this.typingSoundEnabled,
      soundEffectsEnabled: soundEffectsEnabled ?? this.soundEffectsEnabled,
      defaultFreezeDays: defaultFreezeDays,
    );
  }

  /// Converts a weight in kilograms to [preferredWeightUnit].
  double toPreferredWeight(double weightKg) {
    if (preferredWeightUnit == PreferredWeightUnit.lbs) {
      return weightKg * _kgToLbsFactor;
    }
    return weightKg;
  }

  /// Returns a clean plate increment in [preferredWeightUnit] (`+2.5 kg` / `+5 lbs`).
  double preferredWeightStep() {
    if (preferredWeightUnit == PreferredWeightUnit.lbs) {
      if (weightStepKg <= 1.25) return 2.5;
      if (weightStepKg >= 5.0) return 10.0;
      return 5.0;
    }
    return weightStepKg;
  }

  /// Localized unit label (`kg`/`كغ` or `lbs`/`رطل`).
  String preferredUnitLabel(AppStrings strings) {
    return preferredWeightUnit == PreferredWeightUnit.lbs
        ? strings.unitLbs
        : strings.unitKg;
  }

  /// Converts [weightKg] into [preferredWeightUnit] and formats cleanly.
  String formatPreferredWeight(double weightKg) =>
      formatWeight(toPreferredWeight(weightKg));

  /// Rounds a raw weight to the configured [weightPrecisionKg] (`0.5` or `0.25`).
  double roundWeight(double value) {
    final step = weightPrecisionKg <= 0 ? 0.5 : weightPrecisionKg;
    final rounded = (value / step).round() * step;
    return double.parse(rounded.toStringAsFixed(2));
  }

  /// Formats a weight cleanly according to [weightPrecisionKg] without trailing zeros.
  String formatWeight(double value) {
    final rounded = roundWeight(value);
    if (rounded % 1 == 0) {
      return rounded.toStringAsFixed(0);
    }
    if ((rounded * 10) % 1 == 0) {
      return rounded.toStringAsFixed(1);
    }
    return rounded.toStringAsFixed(2);
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawPrecision = (json['weight_precision_kg'] as num?)?.toDouble();
    final precision = rawPrecision == 0.25 ? 0.25 : 0.5;

    final rawStep = (json['weight_step_kg'] as num?)?.toDouble() ?? 2.5;
    final days = json['default_freeze_days'];
    final weeks = json['streak_freeze_weeks'];
    final step = (rawStep == 1.25 || rawStep == 2.5 || rawStep == 5.0)
        ? rawStep
        : 2.5;

    return AppSettings(
      experienceLevel: TrainingExperienceLevel.fromString(
        json['experience_level'] as String?,
      ),
      preferredWeightUnit: PreferredWeightUnit.fromString(
        json['preferred_weight_unit'] as String?,
      ),
      weightPrecisionKg: precision,
      weightStepKg: step,
      restVibrationEnabled: (json['rest_vibration_enabled'] as bool?) ?? true,
      restFlashEnabled: (json['rest_flash_enabled'] as bool?) ?? true,
      restSoundCueEnabled: (json['rest_sound_cue_enabled'] as bool?) ?? true,
      typingSoundEnabled: (json['typing_sound_enabled'] as bool?) ?? true,
      soundEffectsEnabled: (json['sound_effects_enabled'] as bool?) ?? true,
      defaultFreezeDays: days is int
          ? days.clamp(1, StreakFreeze.maxDays)
          : weeks is int
          ? weeks.clamp(1, 4) * 7
          : 1,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'experience_level': experienceLevel.apiValue,
      'preferred_weight_unit': preferredWeightUnit.apiValue,
      'weight_precision_kg': weightPrecisionKg,
      'weight_step_kg': weightStepKg,
      'rest_vibration_enabled': restVibrationEnabled,
      'rest_flash_enabled': restFlashEnabled,
      'rest_sound_cue_enabled': restSoundCueEnabled,
      'typing_sound_enabled': typingSoundEnabled,
      'sound_effects_enabled': soundEffectsEnabled,
      'default_freeze_days': defaultFreezeDays,
    };
  }
}

/// Abstract settings persistence contract so local `shared_preferences` storage
/// can be swapped to a backend settings endpoint later without touching UI.
abstract class SettingsStore {
  Future<AppSettings> loadSettings();
  Future<void> saveSettings(AppSettings settings);
  Future<void> clearSettings();
}

/// Local [SettingsStore] backed by `shared_preferences`.
class LocalSettingsRepository implements SettingsStore {
  LocalSettingsRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const String storageKey = 'iron_coach_app_settings_v1';

  static String freezeKey(String server, User? user) =>
      'iron_coach_freeze_v1:$server:${user?.id}:${user?.email ?? "_guest"}';

  static String coachKey(String server, User user) =>
      'iron_coach_coach_v1:$server:${user.id}:${user.email}';

  StreakFreeze loadFreeze(String key) {
    final raw = _prefs?.getString(key);
    try {
      if (raw != null) {
        return StreakFreeze.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
      // Old device-wide allowances had no start date. Keep the chosen
      // duration without starting a new freeze on every account.
      return StreakFreeze(days: loadSync()?.defaultFreezeDays ?? 1);
    } catch (_) {
      // Corrupt local data must not prevent opening Settings.
    }
    return const StreakFreeze();
  }

  Future<void> saveFreeze(String key, StreakFreeze freeze) async {
    final prefs = await _getPrefs();
    await prefs.setString(key, jsonEncode(freeze.toJson()));
  }

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  AppSettings? loadSync() {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  @override
  Future<AppSettings> loadSettings() async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await _getPrefs();
    await prefs.setString(storageKey, jsonEncode(settings.toJson()));
  }

  @override
  Future<void> clearSettings() async {
    final prefs = await _getPrefs();
    await prefs.remove(storageKey);
  }
}

final localSettingsRepositoryProvider = Provider<LocalSettingsRepository>((
  ref,
) {
  return LocalSettingsRepository(prefs: ref.watch(sharedPreferencesProvider));
});
