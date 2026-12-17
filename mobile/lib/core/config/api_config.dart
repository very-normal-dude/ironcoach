import 'package:flutter/foundation.dart';

/// Environment-aware API base URL configuration for IRON COACH.
///
/// Automatically targets:
/// - `http://127.0.0.1:8000` when running on Web / Chrome (`kIsWeb`).
/// - Android uses adb reverse by default. Select the emulator from sign-in.
/// - `http://127.0.0.1:8000` on desktop / iOS simulator fallbacks.
///
/// Supports overriding at build time via `--dart-define=API_BASE_URL=...`
/// or at runtime via [setLanIpOverride] / [setBaseUrlOverride] for physical
/// devices on the same Wi-Fi network.
abstract final class ApiConfig {
  static const String webBaseUrl = 'http://127.0.0.1:8000';
  static const String androidUsbBaseUrl = 'http://127.0.0.1:8000';
  static const String androidEmulatorBaseUrl = 'http://10.0.2.2:8000';
  static const String defaultPort = '8000';

  static const String _dartDefineBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static String? _runtimeOverride;

  /// Optional runtime override (e.g., `http://192.168.1.42:8000`).
  static String? get runtimeOverride => _runtimeOverride;

  /// Sets or clears a full base URL override at runtime.
  static void setBaseUrlOverride(String? url) {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _runtimeOverride = null;
      return;
    }
    _runtimeOverride = _normalizeUrl(trimmed);
  }

  /// Convenience setter for a physical phone connected to a computer on LAN.
  ///
  /// Example: `ApiConfig.setLanIpOverride('192.168.1.25')` resolves to
  /// `http://192.168.1.25:8000`.
  static void setLanIpOverride(String? hostOrIp, {int port = 8000}) {
    final trimmed = hostOrIp?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _runtimeOverride = null;
      return;
    }
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      _runtimeOverride = _normalizeUrl(trimmed);
      return;
    }
    _runtimeOverride = 'http://$trimmed:$port';
  }

  /// Active base URL resolved for the current platform and overrides.
  static String get baseUrl => resolveBaseUrl();

  /// Resolves the API base URL deterministically for the current environment
  /// or supplied test overrides.
  static String resolveBaseUrl({
    String? overrideUrl,
    bool? isWebOverride,
    TargetPlatform? platformOverride,
  }) {
    final runtime = overrideUrl ?? _runtimeOverride;
    if (runtime != null && runtime.trim().isNotEmpty) {
      return _normalizeUrl(runtime.trim());
    }

    if (_dartDefineBaseUrl.trim().isNotEmpty) {
      return _normalizeUrl(_dartDefineBaseUrl.trim());
    }

    final isWeb = isWebOverride ?? kIsWeb;
    if (isWeb) {
      return webBaseUrl;
    }

    final platform = platformOverride ?? defaultTargetPlatform;
    if (platform == TargetPlatform.android) {
      return androidUsbBaseUrl;
    }

    return webBaseUrl;
  }

  static String _normalizeUrl(String url) {
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }
}
