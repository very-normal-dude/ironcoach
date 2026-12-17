import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/network/token_storage.dart';
import '../models/user.dart';

/// Repository for `/auth/*` endpoints.
class AuthRepository {
  /// Verified OpenAPI (`docs/openapi.json`) capability flags.
  static const bool supportsRemoteAccountDeletion = false;

  AuthRepository({
    required ApiClient client,
    required TokenStorage tokenStorage,
  }) : _client = client,
       _tokenStorage = tokenStorage;

  final ApiClient _client;
  final TokenStorage _tokenStorage;

  /// Registers a new account (`POST /auth/register`).
  Future<User> register({
    required int age,
    required bool acceptedTerms,
    required String email,
    required String password,
    String? displayName,
  }) async {
    final trimmedName = displayName?.trim();
    final response = await _client.post<Map<String, dynamic>>(
      '/auth/register',
      data: <String, dynamic>{
        'email': email.trim(),
        'password': password,
        'age': age,
        'accepted_terms': acceptedTerms,
        if (trimmedName != null && trimmedName.isNotEmpty)
          'display_name': trimmedName,
      },
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty server response');
    }
    return User.fromJson(data);
  }

  /// Signs in with OAuth2 password form-encoded body (`POST /auth/login`).
  ///
  /// CRITICAL: Backend expects `application/x-www-form-urlencoded` with
  /// `username` (the email) and `password`, NOT JSON.
  Future<AuthToken> login({
    required String email,
    required String password,
  }) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/auth/login',
      data: <String, dynamic>{'username': email.trim(), 'password': password},
      options: Options(contentType: Headers.formUrlEncodedContentType),
    );
    return _saveToken(response.data);
  }

  Future<void> changePassword(String current, String password) async {
    final response = await _client.post<Map<String, dynamic>>(
      '/auth/change-password',
      data: {'current_password': current, 'new_password': password},
    );
    await _saveToken(response.data);
  }

  Future<AuthToken> _saveToken(Map<String, dynamic>? data) async {
    if (data == null) {
      throw const ApiException(message: 'Empty server response');
    }
    final token = AuthToken.fromJson(data);
    await _tokenStorage.writeToken(token.accessToken);
    return token;
  }

  Future<void> requestPasswordReset(String email) async {
    await _client.post<void>(
      '/auth/password-reset/request',
      data: {'email': email.trim()},
    );
  }

  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _client.post<void>(
      '/auth/password-reset/confirm',
      data: {'email': email.trim(), 'code': code, 'new_password': newPassword},
    );
  }

  /// Fetches the currently authenticated user's profile (`GET /auth/me`).
  Future<User> getMe() async {
    final response = await _client.get<Map<String, dynamic>>('/auth/me');
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty server response');
    }
    return User.fromJson(data);
  }

  /// Updates the current user's profile (`PATCH /auth/me`).
  Future<User> updateMe(UserProfileUpdate update) async {
    final response = await _client.patch<Map<String, dynamic>>(
      '/auth/me',
      data: update.toJson(),
    );
    final data = response.data;
    if (data == null) {
      throw const ApiException(message: 'Empty server response');
    }
    return User.fromJson(data);
  }

  /// Clears the locally stored access token.
  Future<void> logout() => _tokenStorage.deleteToken();

  /// Checks whether an access token is currently persisted.
  Future<bool> hasToken() async {
    final token = await _tokenStorage.readToken();
    return token != null && token.isNotEmpty;
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    client: ref.watch(apiClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});
