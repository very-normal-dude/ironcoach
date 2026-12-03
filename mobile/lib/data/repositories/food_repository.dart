import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/nutrition.dart';

/// Repository for `/foods` endpoints.
class FoodRepository {
  FoodRepository({required ApiClient client}) : _client = client;

  final ApiClient _client;

  /// Searches foods or lists frequent foods when [q] is omitted (`GET /foods`).
  Future<List<Food>> listFoods({
    String? q,
    bool mine = false,
    int limit = 30,
    int offset = 0,
  }) async {
    final response = await _client.get<List<dynamic>>(
      '/foods',
      queryParameters: <String, dynamic>{
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        'mine': mine,
        'limit': limit,
        'offset': offset,
      },
    );
    final items = response.data ?? const <dynamic>[];
    return items
        .map((item) => Food.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Fetches a single food by ID (`GET /foods/{food_id}`).
  Future<Food> getFood(int foodId) async {
    final response = await _client.get<Map<String, dynamic>>('/foods/$foodId');
    return Food.fromJson(response.data!);
  }

  /// Creates a private user food (`POST /foods`). Values are per 100 g.
  Future<Food> createFood(FoodCreate request) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/foods',
      data: request.toJson(),
    );
    return Food.fromJson(response.data!);
  }
}

final foodRepositoryProvider = Provider<FoodRepository>((ref) {
  return FoodRepository(client: ref.watch(apiClientProvider));
});
