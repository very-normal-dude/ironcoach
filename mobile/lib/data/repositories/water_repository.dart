import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';

class WaterEntry {
  const WaterEntry({required this.id, required this.amountMl});

  final int id;
  final int amountMl;

  factory WaterEntry.fromJson(Map<String, dynamic> json) =>
      WaterEntry(id: json['id'] as int, amountMl: json['amount_ml'] as int);
}

class WaterDay {
  const WaterDay({
    required this.goalMl,
    required this.totalMl,
    required this.entries,
  });

  final int goalMl;
  final int totalMl;
  final List<WaterEntry> entries;

  factory WaterDay.fromJson(Map<String, dynamic> json) => WaterDay(
    goalMl: json['goal_ml'] as int,
    totalMl: json['total_ml'] as int,
    entries: (json['entries'] as List<dynamic>)
        .map((entry) => WaterEntry.fromJson(entry as Map<String, dynamic>))
        .toList(growable: false),
  );
}

final waterRepositoryProvider = Provider<WaterRepository>(
  (ref) => WaterRepository(ref.watch(apiClientProvider)),
);

class WaterRepository {
  const WaterRepository(this._api);

  static const glassMl = 250;
  static const minGoalMl = 250;
  static const maxGoalMl = 10000;

  final ApiClient _api;

  Future<WaterDay> day(String date) async {
    final response = await _api.get<Map<String, dynamic>>(
      '/water',
      queryParameters: {'date': date},
    );
    return WaterDay.fromJson(response.data!);
  }

  Future<void> addGlass(String date) async {
    await _api.post<void>(
      '/water/entries',
      data: {'date': date, 'amount_ml': glassMl},
    );
  }

  Future<void> remove(int id) async {
    await _api.delete<void>('/water/entries/$id');
  }

  Future<void> setGoal(int goalMl) async {
    await _api.patch<void>('/water/goal', data: {'goal_ml': goalMl});
  }
}
