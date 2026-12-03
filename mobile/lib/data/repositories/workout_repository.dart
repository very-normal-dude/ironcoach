import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/stats.dart';
import '../models/workout.dart';

/// Repository for `/workouts` and `/tools/1rm` endpoints.
class WorkoutRepository {
  WorkoutRepository({required ApiClient client}) : _client = client;

  final ApiClient _client;

  /// Logs a new workout session (`POST /workouts`).
  Future<Workout> createWorkout(WorkoutCreate request) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/workouts',
      data: request.toJson(),
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty server response');
    }
    return Workout.fromJson(data);
  }

  /// Lists logged workouts newest first (`GET /workouts`).
  Future<List<Workout>> listWorkouts({int limit = 30}) async {
    final response = await _client.get<List<dynamic>>(
      '/workouts',
      queryParameters: <String, dynamic>{'limit': limit},
    );
    final items = response.data ?? const <dynamic>[];
    return items
        .whereType<Map<String, dynamic>>()
        .map(Workout.fromJson)
        .toList(growable: false);
  }

  /// Deletes a logged workout session (`DELETE /workouts/{workout_id}`).
  Future<void> deleteWorkout(int workoutId) async {
    await _client.delete<void>('/workouts/$workoutId');
  }

  /// Calculates estimated 1RM (`GET /tools/1rm`, no auth required).
  ///
  /// [formula] must be `'epley'` or `'brzycki'`.
  Future<OneRMResult> calculateOneRm({
    required double weightKg,
    required int reps,
    String formula = 'epley',
  }) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/tools/1rm',
      queryParameters: <String, dynamic>{
        'weight_kg': weightKg,
        'reps': reps,
        'formula': formula,
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty server response');
    }
    return OneRMResult.fromJson(data);
  }
}

final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  return WorkoutRepository(client: ref.watch(apiClientProvider));
});
