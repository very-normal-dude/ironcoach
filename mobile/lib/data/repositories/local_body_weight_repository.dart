import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/locale_provider.dart';
import '../models/body_weight.dart';

/// Abstract body-weight log persistence contract so `shared_preferences` storage
/// can be swapped to a backend endpoint later without touching UI code.
abstract class BodyWeightStore {
  Future<List<BodyWeightEntry>> listEntries({String? userScope});
  Future<void> saveEntry(BodyWeightEntry entry, {String? userScope});
  Future<void> deleteEntry(String entryId, {String? userScope});
  Future<void> clearAll({String? userScope});
}

/// Local [BodyWeightStore] backed by `shared_preferences`.
class LocalBodyWeightRepository implements BodyWeightStore {
  LocalBodyWeightRepository({SharedPreferences? prefs}) : _prefs = prefs;

  static const String storageKeyPrefix = 'iron_coach_body_weight_v1';
  static const int maxEntries = 180;

  final SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ?? await SharedPreferences.getInstance();
  }

  static String historyScope(
    String bucket,
    String server,
    int id,
    String email,
  ) => 'anes2:$bucket:$server:$id:$email';

  double? legacyTargetWeight(
    String scope,
    String email,
    double? profileWeight,
  ) {
    final stored = _prefs?.getString(_key(scope));
    if (stored != null) {
      final values = jsonDecode(stored) as List<dynamic>;
      return values[0] == profileWeight
          ? (values[1] as num?)?.toDouble()
          : null;
    }
    return loadSync(userScope: email)?.lastOrNull?.weightKg;
  }

  Future<void> preserveLegacyTargetWeight(
    String scope,
    String email,
    double? profileWeight,
  ) async {
    final prefs = await _getPrefs();
    final key = _key(scope);
    if (!prefs.containsKey(key)) {
      final legacy = await listEntries(userScope: email);
      final saved = await prefs.setString(
        key,
        jsonEncode([profileWeight, legacy.lastOrNull?.weightKg]),
      );
      if (!saved) {
        throw StateError("Could not preserve calorie calculator inputs");
      }
    }
  }

  Future<void> clearSyncedHistory(String server, int id, String email) async {
    for (final bucket in ['cache', 'pending', 'target']) {
      await clearAll(userScope: historyScope(bucket, server, id, email));
    }
  }

  static String _key(String? userScope) {
    final clean = userScope?.trim();
    if (clean == null || clean.isEmpty) return storageKeyPrefix;
    return '${storageKeyPrefix}_$clean';
  }

  List<BodyWeightEntry>? loadSync({String? userScope}) {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return const <BodyWeightEntry>[];
    return _decodeAndSort(raw);
  }

  @override
  Future<List<BodyWeightEntry>> listEntries({String? userScope}) async {
    final prefs = await _getPrefs();
    final raw = prefs.getString(_key(userScope));
    if (raw == null || raw.isEmpty) return const <BodyWeightEntry>[];
    return _decodeAndSort(raw);
  }

  @override
  Future<void> saveEntry(BodyWeightEntry entry, {String? userScope}) async {
    final prefs = await _getPrefs();
    final existing = await listEntries(userScope: userScope);
    // Replace any entry on the same date or id so daily trend stays clean.
    final updated = <BodyWeightEntry>[
      entry,
      ...existing.where((e) => e.id != entry.id && e.date != entry.date),
    ]..sort((a, b) => a.date.compareTo(b.date));

    final capped = updated.length <= maxEntries
        ? updated
        : updated.sublist(updated.length - maxEntries);

    await prefs.setString(
      _key(userScope),
      jsonEncode(capped.map((e) => e.toJson()).toList(growable: false)),
    );
  }

  @override
  Future<void> deleteEntry(String entryId, {String? userScope}) async {
    final prefs = await _getPrefs();
    final existing = await listEntries(userScope: userScope);
    final remaining = existing
        .where((e) => e.id != entryId)
        .toList(growable: false);
    if (remaining.isEmpty) {
      await prefs.remove(_key(userScope));
      return;
    }
    await prefs.setString(
      _key(userScope),
      jsonEncode(remaining.map((e) => e.toJson()).toList(growable: false)),
    );
  }

  Future<void> removeMatchingEntries(
    Iterable<BodyWeightEntry> acknowledged, {
    required String userScope,
  }) async {
    final candidates = {
      for (final entry in acknowledged) (entry.id, entry.date, entry.weightKg),
    };
    if (candidates.isEmpty) return;
    final prefs = await _getPrefs();
    final key = _key(userScope);
    final raw = prefs.getString(key);
    if (raw == null) return;
    final original = jsonDecode(raw) as List<dynamic>;
    final remaining = original.where((row) {
      if (row is! Map<String, dynamic>) return true;
      return !candidates.contains((
        row['id'] ?? '',
        row['date'],
        row['weight_kg'],
      ));
    }).toList();
    final success = await prefs.setString(key, jsonEncode(remaining));
    if (!success) throw StateError("Could not save bodyweight history");
  }

  Future<void> replaceEntries(
    List<BodyWeightEntry> entries, {
    required String userScope,
  }) async {
    final prefs = await _getPrefs();
    final success = await prefs.setString(
      _key(userScope),
      jsonEncode(entries.map((entry) => entry.toJson()).toList()),
    );
    if (!success) throw StateError("Could not save bodyweight history");
  }

  @override
  Future<void> clearAll({String? userScope}) async {
    final prefs = await _getPrefs();
    await prefs.remove(_key(userScope));
  }

  static List<BodyWeightEntry> _decodeAndSort(String raw) {
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final items = <BodyWeightEntry>[];
      for (final row in decoded.whereType<Map<String, dynamic>>()) {
        try {
          final entry = BodyWeightEntry.fromJson(row);
          if (entry.date.isNotEmpty &&
              entry.weightKg.isFinite &&
              entry.weightKg > 0) {
            items.add(entry);
          }
        } on TypeError {
          continue;
        }
      }
      return items..sort((a, b) => a.date.compareTo(b.date));
    } catch (_) {
      return const <BodyWeightEntry>[];
    }
  }
}

final localBodyWeightRepositoryProvider = Provider<LocalBodyWeightRepository>((
  ref,
) {
  return LocalBodyWeightRepository(prefs: ref.watch(sharedPreferencesProvider));
});
