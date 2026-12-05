import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';

class NutritionReadiness {
  const NutritionReadiness({
    required this.weightDays,
    required this.completeDays,
    required this.incompleteDays,
    required this.unknownDays,
    required this.ruleCodes,
  });

  factory NutritionReadiness.fromJson(Map<String, dynamic> json) =>
      NutritionReadiness(
        weightDays: json['weight_days'] as int,
        completeDays: json['complete_intake_days'] as int,
        incompleteDays: json['incomplete_intake_days'] as int,
        unknownDays: json['unknown_intake_days'] as int,
        ruleCodes: (json['rule_codes'] as List).cast<String>(),
      );

  final int weightDays;
  final int completeDays;
  final int incompleteDays;
  final int unknownDays;
  final List<String> ruleCodes;
}

class NutritionHistoryRepository {
  const NutritionHistoryRepository(this._client);

  final ApiClient _client;

  Future<void> setCompleteness({
    required int accountId,
    required String server,
    required String date,
    required String today,
    required String status,
    required String revision,
  }) async {
    await _client.put<Map<String, dynamic>>(
      '/nutrition/days/$date/completeness',
      data: {'today': today, 'status': status, 'meal_revision': revision},
      options: _scope(accountId, server),
    );
  }

  Future<NutritionReadiness> readiness({
    required int accountId,
    required String server,
    required String today,
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/nutrition/readiness',
      queryParameters: {'today': today},
      options: _scope(accountId, server),
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty nutrition readiness response');
    }
    return NutritionReadiness.fromJson(data);
  }

  Options _scope(int accountId, String server) => Options(
    headers: {'X-IronCoach-Account': accountId},
    extra: {'ironcoachExpectedBaseUrl': server},
  );
}

final nutritionHistoryRepositoryProvider = Provider<NutritionHistoryRepository>(
  (ref) => NutritionHistoryRepository(ref.watch(apiClientProvider)),
);
