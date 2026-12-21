import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/user.dart';
import '../../../data/repositories/bodyweight_repository.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../../data/repositories/nutrition_preview_repository.dart';
import '../../auth/application/auth_provider.dart';

/// Only created after a successful, eligible ANES preview and consent to
/// include future estimates in weekly advice.
class WeeklyNutritionSetup {
  const WeeklyNutritionSetup({
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.sex,
    required this.activity,
    required this.adaptive,
    required this.macros,
    this.goal,
    this.training,
    this.stable,
  });

  final int age;
  final double heightCm, weightKg;
  final String sex, activity;
  final bool adaptive, macros;
  final String? goal;
  final bool? training, stable;

  factory WeeklyNutritionSetup.fromJson(Map<String, dynamic> json) =>
      WeeklyNutritionSetup(
        age: json['age'] as int,
        heightCm: (json['height_cm'] as num).toDouble(),
        weightKg: (json['weight_kg'] as num).toDouble(),
        sex: json['equation_sex'] as String,
        activity: json['activity_level'] as String,
        adaptive: json['adaptive'] as bool,
        macros: json['macros'] as bool,
        goal: json['goal'] as String?,
        training: json['resistance_training'] as bool?,
        stable: json['activity_stable'] as bool?,
      );

  Map<String, dynamic> toJson() => {
    'age': age,
    'height_cm': heightCm,
    'weight_kg': weightKg,
    'equation_sex': sex,
    'activity_level': activity,
    'adaptive': adaptive,
    'macros': macros,
    'goal': goal,
    'resistance_training': training,
    'activity_stable': stable,
  };

  Future<String?> calculate(
    User user,
    String server,
    BodyweightRepository weights,
    NutritionPreviewRepository nutrition,
  ) async {
    double? weight;
    try {
      weight = await latestCoachWeight(weights, user.id, server);
    } on ApiException catch (error) {
      if (!error.isNotFound) rethrow;
    }
    final result = await nutrition.estimate(
      previewAccount: user.id,
      adaptiveAccount: adaptive || macros ? user.id : null,
      includeMacros: macros,
      goal: user.goal ?? goal,
      resistanceTraining: training,
      activityStable: stable,
      age: user.age ?? age,
      heightCm: user.heightCm ?? heightCm,
      weightKg: weight ?? user.weightKg ?? weightKg,
      equationSex: sex,
      activityLevel: activity,
      pregnantOrLactating: false,
      eatingDisorderRisk: false,
      otherContraindication: false,
    );
    return result.receipt;
  }
}

Future<double?> latestCoachWeight(
  BodyweightRepository repository,
  int userId,
  String server,
) async {
  final entries = await repository.list(userId, server);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final recent = entries.where((entry) {
    final date = DateTime.tryParse(entry.date);
    return date != null && !date.isAfter(today);
  }).toList()..sort((a, b) => b.date.compareTo(a.date));
  if (recent.isEmpty) return null;
  final sameDay = recent.where((entry) => entry.date == recent.first.date);
  return sameDay.fold<double>(0, (total, entry) => total + entry.weightKg) /
      sameDay.length;
}

class CoachPreferences {
  const CoachPreferences({
    this.personalize = false,
    this.nutrition,
    this.trainingOnly = false,
  });

  final bool personalize;
  final WeeklyNutritionSetup? nutrition;
  final bool trainingOnly;
}

final coachPreferencesProvider =
    AsyncNotifierProvider<CoachPreferencesNotifier, CoachPreferences>(
      CoachPreferencesNotifier.new,
    );

class CoachPreferencesNotifier extends AsyncNotifier<CoachPreferences> {
  String? _key;

  Future<SharedPreferences> _prefs() async =>
      ref.read(sharedPreferencesProvider) ??
      await SharedPreferences.getInstance();

  @override
  Future<CoachPreferences> build() async {
    final user = ref.watch(authProvider.select((auth) => auth.user));
    final server = ref.watch(apiClientProvider).baseUrl;
    final key = _key = user == null
        ? null
        : LocalSettingsRepository.coachKey(server, user);
    if (key == null) return const CoachPreferences();
    final prefs = await _prefs();
    WeeklyNutritionSetup? nutrition;
    final raw = prefs.getString('$key:nutrition');
    try {
      if (raw != null && raw != 'null') {
        nutrition = WeeklyNutritionSetup.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      }
    } on FormatException {
      // An invalid local setup must be completed again.
    } on TypeError {
      // An invalid local setup must be completed again.
    }
    return CoachPreferences(
      personalize: prefs.getBool('$key:personalize') ?? false,
      nutrition: nutrition,
      trainingOnly: raw == 'null',
    );
  }

  Future<void> setPersonalize(bool enabled) async {
    final key = _key;
    final current = state.asData?.value;
    if (key == null || current == null) return;
    state = AsyncData(
      CoachPreferences(
        personalize: enabled,
        nutrition: current.nutrition,
        trainingOnly: current.trainingOnly,
      ),
    );
    final prefs = await _prefs();
    await prefs.setBool('$key:personalize', enabled);
  }

  Future<void> setNutrition(WeeklyNutritionSetup? setup) async {
    final key = _key;
    final current = state.asData?.value;
    if (key == null || current == null) return;
    state = AsyncData(
      CoachPreferences(
        personalize: current.personalize,
        nutrition: setup,
        trainingOnly: setup == null,
      ),
    );
    final prefs = await _prefs();
    await prefs.setString('$key:nutrition', jsonEncode(setup?.toJson()));
  }
}
