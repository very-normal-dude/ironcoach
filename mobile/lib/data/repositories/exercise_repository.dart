import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/exercise.dart';
import '../models/stats.dart';
import '../models/workout.dart';

/// Repository for `/exercises/*` endpoints.
class ExerciseRepository {
  ExerciseRepository({required ApiClient client}) : _client = client;

  final ApiClient _client;

  /// Lists exercises (`GET /exercises`) with optional search & filters.
  Future<List<Exercise>> listExercises({
    String? q,
    String? muscle,
    String? equipment,
    int limit = 50,
    int offset = 0,
  }) async {
    final response = await _client.get<List<dynamic>>(
      '/exercises',
      queryParameters: <String, dynamic>{
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (muscle != null && muscle.trim().isNotEmpty) 'muscle': muscle.trim(),
        if (equipment != null && equipment.trim().isNotEmpty)
          'equipment': equipment.trim(),
        'limit': limit,
        'offset': offset,
      },
    );
    final items = response.data ?? const <dynamic>[];
    return items
        .map((item) => Exercise.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// Fetches full exercise details (`GET /exercises/{exercise_id}`).
  Future<ExerciseDetail> getExercise(int exerciseId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/exercises/$exerciseId',
    );
    return ExerciseDetail.fromJson(response.data!);
  }

  /// Fetches the user's most recent sets for an exercise
  /// (`GET /exercises/{exercise_id}/last-session`).
  Future<LastSession> getLastSession(int exerciseId) async {
    final response = await _client.get<Map<String, dynamic>>(
      '/exercises/$exerciseId/last-session',
    );
    return LastSession.fromJson(response.data!);
  }

  /// Fetches best estimated 1RM per day (`GET /exercises/{exercise_id}/progress`).
  Future<List<OneRMPoint>> getProgress(int exerciseId) async {
    final response = await _client.get<List<dynamic>>(
      '/exercises/$exerciseId/progress',
    );
    final items = response.data ?? const <dynamic>[];
    return items
        .map((item) => OneRMPoint.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }
}

final exerciseRepositoryProvider = Provider<ExerciseRepository>((ref) {
  return ExerciseRepository(client: ref.watch(apiClientProvider));
});
