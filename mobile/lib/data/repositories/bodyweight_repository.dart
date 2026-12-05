import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../models/body_weight.dart';

class BodyweightRepository {
  const BodyweightRepository(this._client);

  final ApiClient _client;

  Options _scope(int accountId, String server) => Options(
    headers: {'X-IronCoach-Account': accountId},
    extra: {'ironcoachExpectedBaseUrl': server},
  );

  Future<List<BodyWeightEntry>> list(int accountId, String server) async {
    final response = await _client.get<List<dynamic>>(
      '/bodyweights',
      options: _scope(accountId, server),
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty bodyweight history');
    }
    return [for (final item in data) _fromServer(item as Map<String, dynamic>)];
  }

  Future<Set<String>> importEntries(
    int accountId,
    String server,
    Map<String, BodyWeightEntry> entries,
  ) async {
    if (entries.isEmpty) return {};
    final response = await _client.post<Map<String, dynamic>>(
      '/bodyweights/import',
      options: _scope(accountId, server),
      data: [
        for (final item in entries.entries)
          {
            'source_id': item.key,
            'date': item.value.date,
            'weight_kg': item.value.weightKg,
          },
      ],
    );
    final acknowledgment = response.data?['acknowledged'];
    if (acknowledgment is! List || acknowledgment.any((id) => id is! String)) {
      throw const ApiException(message: 'Invalid bodyweight acknowledgment');
    }
    return acknowledgment.cast<String>().toSet();
  }

  Future<void> update(
    int accountId,
    String server,
    BodyWeightEntry entry,
  ) async {
    await _client.put<Map<String, dynamic>>(
      '/bodyweights/${entry.id.substring('server:'.length)}',
      options: _scope(accountId, server),
      data: {'date': entry.date, 'weight_kg': entry.weightKg},
    );
  }

  Future<void> delete(int accountId, String server, String id) async {
    await _client.delete<void>(
      '/bodyweights/${id.substring('server:'.length)}',
      options: _scope(accountId, server),
    );
  }

  BodyWeightEntry _fromServer(Map<String, dynamic> json) => BodyWeightEntry(
    id: 'server:${json['id'] as int}',
    date: json['date'] as String,
    weightKg: (json['weight_kg'] as num).toDouble(),
  );
}

final bodyweightRepositoryProvider = Provider<BodyweightRepository>(
  (ref) => BodyweightRepository(ref.watch(apiClientProvider)),
);
