import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/nutrition_preview.dart';

class NutritionPreviewRepository {
  const NutritionPreviewRepository(this._client);

  final ApiClient _client;

  Future<NutritionPreview> estimate({
    int? adaptiveAccount,
    bool? activityStable,
    bool includeMacros = false,
    String? goal,
    bool? resistanceTraining,
    required int? age,
    required double? heightCm,
    required double? weightKg,
    required String? equationSex,
    required String? activityLevel,
    required bool? pregnantOrLactating,
    required bool? eatingDisorderRisk,
    required bool? otherContraindication,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      adaptiveAccount == null
          ? '/intelligence/nutrition/initial-estimate'
          : includeMacros
          ? '/intelligence/nutrition/macronutrients'
          : '/intelligence/nutrition/adaptive-estimate',
      options: adaptiveAccount == null
          ? null
          : Options(headers: {'X-IronCoach-Account': adaptiveAccount}),
      data: {
        if (adaptiveAccount != null) ...{
          'activity_stable': activityStable,
          'today': DateTime.now().toIso8601String().substring(0, 10),
        },
        if (includeMacros) ...{
          'goal': goal,
          'resistance_training': resistanceTraining,
        },
        'age': age,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'equation_sex': equationSex,
        'activity_level': activityLevel,
        'pregnant_or_lactating': pregnantOrLactating,
        'eating_disorder_risk': eatingDisorderRisk,
        'other_contraindication': otherContraindication,
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty nutrition preview response');
    }
    if (adaptiveAccount != null) {
      final maintenance = includeMacros
          ? data['maintenance'] as Map<String, dynamic>
          : data;
      return NutritionPreview.fromJson(
        maintenance['initial'] as Map<String, dynamic>,
        macros: includeMacros ? MacroPreview.fromJson(data) : null,
        period: "${maintenance['window_start']} – ${maintenance['window_end']}",
        adaptiveCode: maintenance['rule_code'] as String,
        adaptiveKcal:
            maintenance['uncertainty'] == 'limited' &&
                maintenance['rule_version'] == '0.3.0'
            ? maintenance['adaptive_maintenance_kcal_per_day'] as int?
            : null,
      );
    }
    return NutritionPreview.fromJson(data);
  }
}

final nutritionPreviewRepositoryProvider = Provider<NutritionPreviewRepository>(
  (ref) => NutritionPreviewRepository(ref.watch(apiClientProvider)),
);
