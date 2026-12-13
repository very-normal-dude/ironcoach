import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/locale_provider.dart';
import 'api_config.dart';

/// Persists and exposes the active API base URL override.
///
/// Reads any saved override from `SharedPreferences` on startup so switching
/// between Chrome, Android Emulator, and physical devices requires no code edits.
final apiBaseUrlProvider = NotifierProvider<ApiBaseUrlNotifier, String>(
  ApiBaseUrlNotifier.new,
);

class ApiBaseUrlNotifier extends Notifier<String> {
  static const String storageKey = 'iron_coach_api_base_url';

  @override
  String build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs != null) {
      final saved = prefs.getString(storageKey);
      ApiConfig.setBaseUrlOverride(saved);
      return ApiConfig.baseUrl;
    }
    return ApiConfig.baseUrl;
  }

  /// Validates, normalizes, and persists a custom server base URL.
  Future<void> setBaseUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      await resetBaseUrl();
      return;
    }
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.setString(
        storageKey,
        ApiConfig.resolveBaseUrl(overrideUrl: trimmed),
      );
    }
    ApiConfig.setBaseUrlOverride(trimmed);
    state = ApiConfig.baseUrl;
  }

  /// Clears any persisted override and reverts to [ApiConfig]'s platform default.
  Future<void> resetBaseUrl() async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      await prefs.remove(storageKey);
    }
    ApiConfig.setBaseUrlOverride(null);
    state = ApiConfig.baseUrl;
  }
}
