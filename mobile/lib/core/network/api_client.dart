import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/api_base_url_provider.dart';
import '../config/api_config.dart';
import '../l10n/app_strings.dart';
import 'streaming_http_adapter.dart';
import 'token_storage.dart';

/// Structured exception representing IronCoach FastAPI errors and network failures.
///
/// Parses FastAPI `{"detail": ...}` payloads across status codes
/// `401`, `404`, `409`, `422`, `429`, `502`, and `504`.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.rawDetail,
    this.isNetworkError = false,
    this.isTimeout = false,
    this.isEmptyResponse = false,
  });

  final int? statusCode;
  final String message;
  final Object? rawDetail;
  final bool isNetworkError;
  final bool isTimeout;
  final bool isEmptyResponse;

  bool get isUnauthorized => statusCode == 401;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isValidationError => statusCode == 422;
  bool get isRateLimited => statusCode == 429;
  bool get isAiProviderError => statusCode == 502 || statusCode == 504;

  /// Converts a [DioException] into a typed [ApiException].
  factory ApiException.fromDioException(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const ApiException(message: 'Request timed out.', isTimeout: true);
    }

    if (error.type == DioExceptionType.connectionError) {
      return const ApiException(
        message: 'Unable to connect to the server.',
        isNetworkError: true,
      );
    }

    final response = error.response;
    if (response == null) {
      return ApiException(
        message: error.message ?? 'Unexpected network error.',
        isNetworkError: true,
      );
    }

    return ApiException.fromHttpError(response.statusCode, response.data);
  }

  factory ApiException.fromHttpError(int? statusCode, Object? data) {
    final rawDetail = _extractRawDetail(data);
    final parsedMessage = _formatDetail(rawDetail, statusCode);

    return ApiException(
      statusCode: statusCode,
      message: parsedMessage,
      rawDetail: rawDetail,
    );
  }

  /// Returns a user-facing localized error message using [AppStrings].
  String localizedMessage(AppStrings strings) {
    if (isEmptyResponse) return strings.emptyAiResponseError;
    if (isTimeout) return strings.timeoutError;
    if (isNetworkError) return strings.networkError;
    return strings.errorForStatus(statusCode, serverDetail: message);
  }

  static Object? _extractRawDetail(dynamic data) {
    if (data is Map<String, dynamic> && data.containsKey('detail')) {
      return data['detail'];
    }
    if (data is Map && data.containsKey('detail')) {
      return data['detail'];
    }
    return data;
  }

  static String _formatDetail(Object? detail, int? statusCode) {
    if (detail is String && detail.trim().isNotEmpty) {
      return detail.trim();
    }

    if (detail is List && detail.isNotEmpty) {
      final parts = <String>[];
      for (final item in detail) {
        if (item is Map) {
          final msg = item['msg']?.toString();
          final loc = item['loc'];
          String? field;
          if (loc is List && loc.isNotEmpty) {
            final cleanLoc = loc
                .where((segment) => segment != 'body' && segment != 'query')
                .map((segment) => segment.toString())
                .join('.');
            if (cleanLoc.isNotEmpty) {
              field = cleanLoc;
            }
          }
          if (msg != null && msg.isNotEmpty) {
            parts.add(field != null ? '$field: $msg' : msg);
          }
        } else if (item != null) {
          parts.add(item.toString());
        }
      }
      if (parts.isNotEmpty) {
        return parts.join('; ');
      }
    }

    return switch (statusCode) {
      401 => 'Not authenticated',
      404 => 'Not found',
      409 => 'Conflict',
      422 => 'Validation error',
      429 => 'Rate limit reached',
      502 => 'AI provider error',
      504 => 'AI provider timeout',
      _ => 'Request failed${statusCode != null ? ' ($statusCode)' : ''}',
    };
  }

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, message: $message)';
}

/// Configured HTTP client wrapping [Dio] with Bearer token injection and
/// standardized [ApiException] error mapping.
class ApiClient {
  ApiClient({
    required TokenStorage tokenStorage,
    Dio? dio,
    String? baseUrl,
    VoidCallback? onUnauthorized,
  }) : _tokenStorage = tokenStorage,
       _onUnauthorized = onUnauthorized,
       baseUrl = dio?.options.baseUrl ?? baseUrl ?? ApiConfig.baseUrl,
       dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl ?? ApiConfig.baseUrl,
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 45),
               sendTimeout: const Duration(seconds: 15),
               headers: const <String, dynamic>{'Accept': 'application/json'},
             ),
           ) {
    if (kIsWeb && dio == null) {
      this.dio.httpClientAdapter = StreamingHttpAdapter(
        this.dio.httpClientAdapter,
      );
    }
    _attachInterceptors();
  }

  final Dio dio;
  final String baseUrl;
  final TokenStorage _tokenStorage;
  final VoidCallback? _onUnauthorized;

  void _attachInterceptors() {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.baseUrl = baseUrl;
          final expectedServer = options.extra['ironcoachExpectedBaseUrl'];
          final server = Uri.parse(baseUrl);
          final destination = options.uri;
          if ((expectedServer != null && expectedServer != baseUrl) ||
              (destination.hasAuthority &&
                  (destination.scheme != server.scheme ||
                      destination.host != server.host ||
                      destination.port != server.port))) {
            handler.reject(
              DioException(requestOptions: options, message: 'Server changed'),
            );
            return;
          }
          if (!options.headers.containsKey('Authorization')) {
            final token = await _tokenStorage.readToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final path = error.requestOptions.path;
          final isAuthAttempt =
              path.endsWith('/auth/login') || path.endsWith('/auth/register');
          if (error.response?.statusCode == 401 && !isAuthAttempt) {
            _onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      if (e.response?.data case final ResponseBody body) {
        Object? data;
        try {
          data = jsonDecode(await utf8.decoder.bind(body.stream).join());
        } on Exception {
          // Use the HTTP status when the server could not supply details.
        }
        throw ApiException.fromHttpError(e.response?.statusCode, data);
      }
      throw ApiException.fromDioException(e);
    }
  }

  Future<Response<T>> put<T>(
    String path, {
    Object? data,
    Options? options,
  }) async {
    try {
      return await dio.put<T>(path, data: data, options: options);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<Response<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await dio.patch<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<Response<T>> delete<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await dio.delete<T>(
        path,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }
}

/// Incremented whenever an authenticated API request returns HTTP 401.
final authSessionExpiredCounterProvider = StateProvider<int>((ref) => 0);

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  final baseUrl = ref.watch(apiBaseUrlProvider);
  var disposed = false;
  final client = ApiClient(
    tokenStorage: storage,
    baseUrl: baseUrl,
    onUnauthorized: () {
      if (!disposed && ref.read(apiBaseUrlProvider) == baseUrl) {
        ref.read(authSessionExpiredCounterProvider.notifier).state++;
      }
    },
  );
  ref.onDispose(() {
    disposed = true;
    client.dio.close(force: true);
  });
  return client;
});
