import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/nutrition_preview.dart';

class NutritionPreviewRepository {
  const NutritionPreviewRepository(this._client);

  final ApiClient _client;
  static const _history = '/intelligence/nutrition/recommendations';
  Options _account(int id) => Options(headers: {'X-IronCoach-Account': id});

  Future<void> save(int account, String receipt) async {
    await _client.post<Map<String, dynamic>>(
      _history,
      data: {'receipt': receipt},
      options: _account(account),
    );
  }

  Future<List<SavedNutrition>> history(int account, {int? before}) async {
    final response = await _client.get<List<dynamic>>(
      _history,
      options: _account(account),
      queryParameters: {'limit': 20, 'before_id': ?before},
    );
    return (response.data ??
            (throw const ApiException(message: 'Missing history')))
        .map((item) => SavedNutrition.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<SavedNutrition> feedback(int account, int id, String choice) async {
    final response = await _client.put<Map<String, dynamic>>(
      '$_history/$id/feedback',
      options: _account(account),
      data: {'feedback': choice},
    );
    return SavedNutrition.fromJson(
      response.data ?? (throw const ApiException(message: 'Missing feedback')),
    );
  }

  Future<void> deleteSaved(int account, int id) async {
    await _client.delete<void>('$_history/$id', options: _account(account));
  }

  Future<NutritionPreview> estimate({
    int? previewAccount,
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
      options: (previewAccount ?? adaptiveAccount) == null
          ? null
          : Options(
              headers: {
                'X-IronCoach-Account': previewAccount ?? adaptiveAccount,
              },
            ),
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
    final receipt = response.headers.value('X-IronCoach-Nutrition-Preview');
    if (adaptiveAccount != null) {
      final maintenance = includeMacros
          ? data['maintenance'] as Map<String, dynamic>
          : data;
      return NutritionPreview.fromJson(
        maintenance['initial'] as Map<String, dynamic>,
        receipt: receipt,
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
    return NutritionPreview.fromJson(data, receipt: receipt);
  }
}

final nutritionPreviewRepositoryProvider = Provider<NutritionPreviewRepository>(
  (ref) => NutritionPreviewRepository(ref.watch(apiClientProvider)),
);
