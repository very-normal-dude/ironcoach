import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Optional pre-initialized [SharedPreferences] instance provided at app start
/// (or overridden in tests).
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// Persisted bilingual locale state (`Locale('ar')` default, switchable to `Locale('en')`).
final localeProvider = NotifierProvider<LocaleNotifier, Locale>(
  LocaleNotifier.new,
);

class LocaleNotifier extends Notifier<Locale> {
  static const String _storageKey = 'iron_coach_locale';
  static const Locale defaultLocale = Locale('ar');

  @override
  Locale build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs != null) {
      return _parseLocale(prefs.getString(_storageKey));
    }
    _hydrateFromDisk();
    return defaultLocale;
  }

  Future<void> _hydrateFromDisk() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCode = prefs.getString(_storageKey);
    final resolved = _parseLocale(savedCode);
    if (resolved != state) {
      state = resolved;
    }
  }

  /// Switches the active locale (`ar` or `en`) and persists it.
  Future<void> setLocale(Locale locale) async {
    final normalized = _parseLocale(locale.languageCode);
    state = normalized;
    final prefs =
        ref.read(sharedPreferencesProvider) ??
        await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, normalized.languageCode);
  }

  /// Toggles between Arabic (`ar`) and English (`en`).
  Future<void> toggleLocale() async {
    final next = state.languageCode == 'ar'
        ? const Locale('en')
        : const Locale('ar');
    await setLocale(next);
  }

  static Locale _parseLocale(String? code) {
    return switch (code) {
      'en' => const Locale('en'),
      'ar' => const Locale('ar'),
      _ => defaultLocale,
    };
  }
}
