import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/nutrition.dart';

/// Repository for `/meals` endpoints.
class MealRepository {
  MealRepository({required ApiClient client}) : _client = client;

  final ApiClient _client;

  /// Logs a meal entry (`POST /meals`).
  Future<MealLog> logMeal(MealCreate request) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/meals',
      data: request.toJson(),
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty server response');
    }
    return MealLog.fromJson(data);
  }

  /// Fetches all meals and totals for a day (`GET /meals?date=YYYY-MM-DD`).
  ///
  /// When [date] is omitted, the backend defaults to today.
  Future<DayMeals> getMealsForDay({String? date}) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/meals',
      queryParameters: <String, dynamic>{
        if (date != null && date.trim().isNotEmpty) 'date': date.trim(),
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty server response');
    }
    return DayMeals.fromJson(data);
  }

  /// Deletes a meal entry (`DELETE /meals/{meal_id}`).
  Future<void> deleteMeal(int mealId) async {
    await _client.delete<void>('/meals/$mealId');
  }
}

final mealRepositoryProvider = Provider<MealRepository>((ref) {
  return MealRepository(client: ref.watch(apiClientProvider));
});
