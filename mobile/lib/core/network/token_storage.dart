import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_base_url_provider.dart';

/// Abstraction for persisting the user's Bearer access token.
abstract interface class TokenStorage {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();
}

/// Cross-platform token storage for a single API base URL:
/// - Uses [SharedPreferences] on Web/Chrome (avoids WebCrypto/localStorage edge
///   cases on plain HTTP `localhost`).
/// - Uses [FlutterSecureStorage] on Android, iOS, and desktop platforms.
class CrossPlatformTokenStorage implements TokenStorage {
  CrossPlatformTokenStorage({
    required String baseUrl,
    FlutterSecureStorage? secureStorage,
    bool? isWebOverride,
  }) : _key = '${tokenKey}_server_${base64Url.encode(utf8.encode(baseUrl))}',
       _secureStorage =
           secureStorage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(encryptedSharedPreferences: true),
           ),
       _isWeb = isWebOverride ?? kIsWeb;

  static const String tokenKey = 'iron_coach_access_token';

  // Legacy tokens have no recorded server. Only read tokens from scoped keys.
  final String _key;
  final FlutterSecureStorage _secureStorage;
  final bool _isWeb;

  @override
  Future<String?> readToken() async {
    if (_isWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_key);
    }
    return _secureStorage.read(key: _key);
  }

  @override
  Future<void> writeToken(String token) async {
    if (_isWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, token);
      return;
    }
    await _secureStorage.write(key: _key, value: token);
  }

  @override
  Future<void> deleteToken() async {
    if (_isWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
      return;
    }
    await _secureStorage.delete(key: _key);
  }
}

/// Simple in-memory [TokenStorage] useful in unit and widget tests.
class InMemoryTokenStorage implements TokenStorage {
  InMemoryTokenStorage([this._token]);

  String? _token;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async {
    _token = token;
  }

  @override
  Future<void> deleteToken() async {
    _token = null;
  }
}

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => CrossPlatformTokenStorage(baseUrl: ref.watch(apiBaseUrlProvider)),
);
