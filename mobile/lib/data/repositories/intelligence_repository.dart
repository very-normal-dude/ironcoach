import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/intelligence.dart';

/// Repository for `/intelligence/*` and `/health` endpoints.
class IntelligenceRepository {
  IntelligenceRepository({required ApiClient client}) : _client = client;

  final ApiClient _client;

  /// Evaluates ATES v1.0 progression with explicit user confirmations
  /// (`POST /intelligence/training/{exercise_id}`).
  Future<ProgressionResponse> evaluateProgression({
    required int exerciseId,
    required ProgressionRequest request,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/intelligence/training/$exerciseId',
      data: request.toJson(),
    );
    return ProgressionResponse.fromJson(response.data!);
  }

  /// Evaluates ATES v1.1 Stage 2 recorded progression
  /// (`POST /intelligence/training/{exercise_id}/recorded`).
  Future<ProgressionResponse> evaluateRecordedProgression({
    required int exerciseId,
    required RecordedProgressionRequest request,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/intelligence/training/$exerciseId/recorded',
      data: request.toJson(),
    );
    return ProgressionResponse.fromJson(response.data!);
  }

  /// Calls `GET /health` to verify backend reachability.
  Future<Map<String, dynamic>> healthCheck() async {
    final response = await _client.get<Map<String, dynamic>>('/health');
    return response.data ?? const <String, dynamic>{};
  }
}

final intelligenceRepositoryProvider = Provider<IntelligenceRepository>((ref) {
  return IntelligenceRepository(client: ref.watch(apiClientProvider));
});
