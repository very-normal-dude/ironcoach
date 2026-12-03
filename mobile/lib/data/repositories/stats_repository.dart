import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/nutrition.dart';
import '../models/stats.dart';

/// Repository for `/stats/*` endpoints.
class StatsRepository {
  StatsRepository({required ApiClient client}) : _client = client;

  final ApiClient _client;

  /// Fetches training activity rows (`GET /stats/activity?days=365`).
  Future<List<ActivityDay>> getActivity({int days = 365}) async {
    final response = await _client.get<List<dynamic>>(
      '/stats/activity',
      queryParameters: <String, dynamic>{'days': days},
    );
    final items = response.data ?? const <dynamic>[];
    return items
        .map((item) => ActivityDay.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Fetches sets and volume per muscle group (`GET /stats/muscle-volume?days=7`).
  Future<List<MuscleVolume>> getMuscleVolume({int days = 7}) async {
    final response = await _client.get<List<dynamic>>(
      '/stats/muscle-volume',
      queryParameters: <String, dynamic>{'days': days},
    );
    final items = response.data ?? const <dynamic>[];
    return items
        .map((item) => MuscleVolume.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Fetches daily calorie and macro aggregates (`GET /stats/nutrition?days=7`).
  Future<List<NutritionDay>> getNutritionStats({int days = 7}) async {
    final response = await _client.get<List<dynamic>>(
      '/stats/nutrition',
      queryParameters: <String, dynamic>{'days': days},
    );
    final items = response.data ?? const <dynamic>[];
    return items
        .map((item) => NutritionDay.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }
}

final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  return StatsRepository(client: ref.watch(apiClientProvider));
});
