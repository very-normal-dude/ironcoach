import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/nutrition_preview.dart';

class NutritionPreviewRepository {
  const NutritionPreviewRepository(this._client);

  final ApiClient _client;

  Future<NutritionPreview> estimate({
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
      '/intelligence/nutrition/initial-estimate',
      data: {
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
    return NutritionPreview.fromJson(data);
  }
}

final nutritionPreviewRepositoryProvider = Provider<NutritionPreviewRepository>(
  (ref) => NutritionPreviewRepository(ref.watch(apiClientProvider)),
);
