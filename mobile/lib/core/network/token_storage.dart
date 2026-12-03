import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abstraction for persisting the user's Bearer access token.
abstract interface class TokenStorage {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();
}

/// Cross-platform token storage:
/// - Uses [SharedPreferences] on Web/Chrome (avoids WebCrypto/localStorage edge
///   cases on plain HTTP `localhost`).
/// - Uses [FlutterSecureStorage] on Android, iOS, and desktop platforms.
class CrossPlatformTokenStorage implements TokenStorage {
  CrossPlatformTokenStorage({
    FlutterSecureStorage? secureStorage,
    bool? isWebOverride,
  }) : _secureStorage =
           secureStorage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(encryptedSharedPreferences: true),
           ),
       _isWeb = isWebOverride ?? kIsWeb;

  static const String tokenKey = 'iron_coach_access_token';

  final FlutterSecureStorage _secureStorage;
  final bool _isWeb;

  @override
  Future<String?> readToken() async {
    if (_isWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(tokenKey);
    }
    return _secureStorage.read(key: tokenKey);
  }

  @override
  Future<void> writeToken(String token) async {
    if (_isWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(tokenKey, token);
      return;
    }
    await _secureStorage.write(key: tokenKey, value: token);
  }

  @override
  Future<void> deleteToken() async {
    if (_isWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(tokenKey);
      return;
    }
    await _secureStorage.delete(key: tokenKey);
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
  (ref) => CrossPlatformTokenStorage(),
);
