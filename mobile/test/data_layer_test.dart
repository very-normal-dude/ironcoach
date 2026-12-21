import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/config/api_base_url_provider.dart';
import 'package:iron_coach/core/config/api_config.dart';
import 'package:iron_coach/core/l10n/app_strings.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/data/models/models.dart';
import 'package:iron_coach/data/repositories/repositories.dart';
import 'package:iron_coach/features/auth/application/auth_provider.dart';

class _CapturedRequest {
  _CapturedRequest({
    required this.method,
    required this.path,
    required this.headers,
    required this.queryParameters,
    required this.data,
  });

  final String method;
  final String path;
  final Map<String, dynamic> headers;
  final Map<String, dynamic> queryParameters;
  final dynamic data;
}

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<_CapturedRequest> requests = <_CapturedRequest>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      _CapturedRequest(
        method: options.method,
        path: options.path,
        headers: Map<String, dynamic>.from(options.headers),
        queryParameters: Map<String, dynamic>.from(options.queryParameters),
        data: options.data,
      ),
    );
    return _handler(options);
  }
}

ResponseBody _jsonResponse(Object? body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  group('ApiConfig', () {
    tearDown(() => ApiConfig.setBaseUrlOverride(null));

    test('resolves platform URLs and physical LAN override cleanly', () {
      expect(
        ApiConfig.resolveBaseUrl(
          isWebOverride: true,
          platformOverride: TargetPlatform.android,
        ),
        'http://127.0.0.1:8000',
      );
      expect(
        ApiConfig.resolveBaseUrl(
          isWebOverride: false,
          platformOverride: TargetPlatform.android,
        ),
        'http://127.0.0.1:8000',
      );
      ApiConfig.setBaseUrlOverride(ApiConfig.androidEmulatorBaseUrl);
      expect(ApiConfig.baseUrl, 'http://10.0.2.2:8000');
      ApiConfig.setLanIpOverride('192.168.1.42');
      expect(ApiConfig.baseUrl, 'http://192.168.1.42:8000');
    });
  });

  test(
    'changing and resetting the server isolates requests and auth state',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues({
        CrossPlatformTokenStorage.tokenKey: 'legacy-token',
      });
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);
      addTearDown(() => ApiConfig.setBaseUrlOverride(null));

      final originalStorage = container.read(tokenStorageProvider);
      expect(await originalStorage.readToken(), isNull);
      await originalStorage.writeToken('original-token');
      final originalAdapter = _FakeHttpClientAdapter((options) async {
        if (options.path != '/auth/me') return _jsonResponse([]);
        return _jsonResponse({
          'id': 1,
          'email': 'athlete@example.test',
          'weight_kg': 75,
          'height_cm': 175,
          'age': 24,
          'goal': 'build_muscle',
        });
      });
      const secondUrl = 'https://second.example.test';
      final secondAdapter = _FakeHttpClientAdapter(
        (_) async => _jsonResponse([]),
      );
      container.listen(apiClientProvider, (_, client) {
        client.dio.httpClientAdapter = client.baseUrl == secondUrl
            ? secondAdapter
            : originalAdapter;
      }, fireImmediately: true);
      final authenticated = Completer<void>();
      final unauthenticated = Completer<void>();
      container.listen(authProvider, (_, next) {
        if (next.isAuthenticated && !authenticated.isCompleted) {
          authenticated.complete();
        }
        if (next.status == AuthStatus.unauthenticated &&
            !unauthenticated.isCompleted) {
          unauthenticated.complete();
        }
      });
      await authenticated.future.timeout(const Duration(seconds: 3));
      expect(
        originalAdapter.requests.single.headers['Authorization'],
        'Bearer original-token',
      );

      final url = container.read(apiBaseUrlProvider.notifier);
      await url.setBaseUrl('$secondUrl/');
      final secondStorage = container.read(tokenStorageProvider);
      final secondClient = container.read(apiClientProvider);
      await unauthenticated.future.timeout(const Duration(seconds: 3));

      // An earlier login can only write to its original server's storage.
      await originalStorage.writeToken('late-original-token');
      await secondClient.get<List<dynamic>>('/exercises');
      expect(secondAdapter.requests.single.headers['Authorization'], isNull);
      await secondStorage.writeToken('second-token');
      await secondClient.get<List<dynamic>>('/exercises');
      expect(
        secondAdapter.requests.last.headers['Authorization'],
        'Bearer second-token',
      );

      await expectLater(
        secondClient.get<List<dynamic>>('https://other.example.test/exercises'),
        throwsA(isA<ApiException>()),
      );
      expect(secondAdapter.requests, hasLength(2));

      await url.resetBaseUrl();
      final resetClient = container.read(apiClientProvider);
      await resetClient.get<List<dynamic>>('/exercises');
      final request = originalAdapter.requests.singleWhere(
        (r) => r.path == '/exercises',
      );
      expect(request.headers['Authorization'], 'Bearer late-original-token');
    },
  );

  group('AppStrings', () {
    test('translates muscles, equipment, levels, and meal types in AR/EN', () {
      const ar = AppStrings(Locale('ar'));
      const en = AppStrings(Locale('en'));

      expect(ar.translateMuscle('chest'), 'الصدر');
      expect(en.translateMuscle('chest'), 'Chest');
      expect(ar.translateEquipment('barbell'), 'بار حديد');
      expect(en.translateEquipment('e-z curl bar'), 'E-Z Curl Bar');
      expect(ar.translateLevel('beginner'), 'مبتدئ');
      expect(en.translateLevel('expert'), 'Expert');
      expect(ar.translateMealType('lunch'), 'الغداء');
      expect(en.translateMealType('snack'), 'Snack');
    });
  });

  group('ApiException', () {
    test('parses FastAPI detail strings and 422 validation lists', () {
      final request = RequestOptions(path: '/workouts');

      final err401 = ApiException.fromDioException(
        DioException(
          requestOptions: request,
          response: Response<dynamic>(
            requestOptions: request,
            statusCode: 401,
            data: <String, dynamic>{'detail': 'Incorrect email or password'},
          ),
          type: DioExceptionType.badResponse,
        ),
      );
      expect(err401.isUnauthorized, isTrue);
      expect(err401.message, 'Incorrect email or password');

      final err422 = ApiException.fromDioException(
        DioException(
          requestOptions: request,
          response: Response<dynamic>(
            requestOptions: request,
            statusCode: 422,
            data: <String, dynamic>{
              'detail': <Map<String, dynamic>>[
                <String, dynamic>{
                  'loc': <dynamic>['body', 'sets', 0, 'reps'],
                  'msg': 'Input should be less than or equal to 30',
                },
              ],
            },
          ),
          type: DioExceptionType.badResponse,
        ),
      );
      expect(err422.isValidationError, isTrue);
      expect(
        err422.message,
        'sets.0.reps: Input should be less than or equal to 30',
      );

      for (final code in <int>[404, 409, 429, 502, 504]) {
        final err = ApiException.fromDioException(
          DioException(
            requestOptions: request,
            response: Response<dynamic>(
              requestOptions: request,
              statusCode: code,
              data: <String, dynamic>{'detail': 'Server detail $code'},
            ),
            type: DioExceptionType.badResponse,
          ),
        );
        expect(err.statusCode, code);
        expect(err.message, 'Server detail $code');
      }
    });
  });

  group('Models & Repositories', () {
    test('login uses form-urlencoded with username and injects Bearer token',
        () async {
      final storage = InMemoryTokenStorage();
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      final adapter = _FakeHttpClientAdapter((options) async {
        if (options.path == '/auth/login') {
          return _jsonResponse(<String, dynamic>{
            'access_token': 'jwt_token_123',
            'token_type': 'bearer',
          });
        }
        if (options.path == '/auth/me') {
          return _jsonResponse(<String, dynamic>{
            'id': 1,
            'email': 'nour@example.com',
            'weight_kg': 82.5,
            'height_cm': 180.0,
            'age': 24,
            'goal': 'build_muscle',
          });
        }
        return _jsonResponse(<String, dynamic>{}, statusCode: 404);
      });
      dio.httpClientAdapter = adapter;

      final client = ApiClient(tokenStorage: storage, dio: dio);
      final authRepo = AuthRepository(client: client, tokenStorage: storage);

      final token = await authRepo.login(
        email: 'nour@example.com',
        password: 'password123',
      );
      expect(token.accessToken, 'jwt_token_123');
      expect(await storage.readToken(), 'jwt_token_123');

      final loginReq = adapter.requests.first;
      expect(loginReq.method, 'POST');
      expect(loginReq.path, '/auth/login');
      expect(
        loginReq.headers['content-type'],
        Headers.formUrlEncodedContentType,
      );
      expect(loginReq.data, <String, dynamic>{
        'username': 'nour@example.com',
        'password': 'password123',
      });

      final me = await authRepo.getMe();
      expect(me.email, 'nour@example.com');
      expect(me.weightKg, 82.5);
      expect(
        adapter.requests.last.headers['Authorization'],
        'Bearer jwt_token_123',
      );
    });

    test('Food displayName and MealLog nutrition mapping match backend contract',
        () {
      final foodWithAr = Food.fromJson(<String, dynamic>{
        'id': 1,
        'name': 'Chicken breast, cooked',
        'name_ar': 'صدر دجاج مطبوخ',
        'calories': 165.0,
        'protein_g': 31.0,
        'carbs_g': 0.0,
        'fat_g': 3.6,
        'source': 'user',
      });
      final foodWithoutAr = Food.fromJson(<String, dynamic>{
        'id': 2,
        'name': 'Rice, cooked',
        'name_ar': null,
        'calories': 130.0,
        'protein_g': 2.7,
        'carbs_g': 28.0,
        'fat_g': 0.3,
        'source': 'usda_foundation',
      });

      expect(foodWithAr.displayName(isArabic: true), 'صدر دجاج مطبوخ');
      expect(foodWithAr.displayName(isArabic: false), 'Chicken breast, cooked');
      expect(foodWithoutAr.displayName(isArabic: true), 'Rice, cooked');

      final dayMeals = DayMeals.fromJson(<String, dynamic>{
        'date': '2026-11-28',
        'totals': <String, dynamic>{
          'calories': 330.0,
          'protein_g': 62.0,
          'carbs_g': 0.0,
          'fat_g': 7.2,
        },
        'entries': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 10,
            'date': '2026-11-28',
            'meal_type': 'lunch',
            'quantity_g': 200.0,
            'food': foodWithAr.toJson(),
            'nutrition': <String, dynamic>{
              'calories': 330.0,
              'protein_g': 62.0,
              'carbs_g': 0.0,
              'fat_g': 7.2,
            },
          },
        ],
      });

      expect(dayMeals.entries.single.mealTypeEnum, MealType.lunch);
      expect(dayMeals.entries.single.nutrition.calories, 330.0);
    });

    test('AiCoachRepository clamps history to 20 turns & persists locally',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      final adapter = _FakeHttpClientAdapter((options) async {
        if (options.path == '/advice') {
          return _jsonResponse(<String, dynamic>{
            'summary': <String, dynamic>{'workouts_completed': 2},
            'advice': 'MOCK ADVICE',
            'is_mock': true,
          });
        }
        return _jsonResponse(<String, dynamic>{
          'reply': 'MOCK REPLY',
          'is_mock': true,
        });
      });
      dio.httpClientAdapter = adapter;

      final repo = AiCoachRepository(
        client: ApiClient(tokenStorage: InMemoryTokenStorage('tok'), dio: dio),
        prefs: prefs,
      );

      final advice = await repo.getAdvice(lang: 'ar');
      expect(advice.isMock, isTrue);
      expect(adapter.requests.first.queryParameters['lang'], 'ar');

      final longHistory = List<ChatTurn>.generate(
        25,
        (i) => ChatTurn(
          role: i.isEven ? 'user' : 'assistant',
          content: 'Turn $i ${'x' * 1050}',
        ),
      );

      final reply = await repo.sendChat(
        message: 'How many sets?',
        history: longHistory,
        lang: 'ar',
      );
      expect(reply.isMock, isTrue);

      final chatBody = adapter.requests.last.data as Map<String, dynamic>;
      final sentHistory = chatBody['history'] as List<dynamic>;
      expect(sentHistory.length, 20);
      expect((sentHistory.first as Map<String, dynamic>)['content'], startsWith('Turn 5'));
      expect(((sentHistory.first as Map<String, dynamic>)['content'] as String).length, 1000);
      expect(chatBody.containsKey('share_personal_context'), isFalse);

      await repo.sendChat(
        message: 'What is my maintenance?',
        conversationId: 7,
        sharePersonalContext: true,
        experienceLevel: 'advanced',
        nutritionReceipt: 'signed-preview',
      );
      final personalBody = adapter.requests.last.data as Map<String, dynamic>;
      expect(personalBody['conversation_id'], 7);
      expect(personalBody['share_personal_context'], isTrue);
      expect(personalBody['experience_level'], 'advanced');
      expect(personalBody['nutrition_receipt'], 'signed-preview');

      await repo.sendChat(message: 'General question', conversationId: 7);
      expect((adapter.requests.last.data as Map<String, dynamic>)
          .containsKey('share_personal_context'), isFalse);

      await repo.saveLocalHistory(longHistory);
      final restored = await repo.loadLocalHistory();
      expect(restored.length, 20);
    });

    test('Workout and Stats models map snake_case fields accurately', () {
      final workout = Workout.fromJson(<String, dynamic>{
        'id': 2,
        'date': '2026-11-28',
        'notes': null,
        'sets': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 3,
            'exercise_id': 44,
            'weight_kg': 85.0,
            'reps': 8,
            'estimated_1rm_kg': 107.7,
            'is_pr': true,
            'rir': 2,
            'set_type': 'working',
            'technique_ok': true,
            'pain_reported': false,
          },
        ],
      });
      expect(workout.sets.single.estimated1rmKg, 107.7);
      expect(workout.sets.single.isPr, isTrue);
      expect(workout.sets.single.rir, 2);
      expect(workout.sets.single.setType, 'working');

      final setCreate = const WorkoutSetCreate(
        exerciseId: 44,
        weightKg: 85,
        reps: 8,
      ).toJson();
      expect(setCreate.containsKey('rir'), isFalse);

      final oneRm = OneRMResult.fromJson(<String, dynamic>{
        'weight_kg': 100.0,
        'reps': 10,
        'formula': 'epley',
        'estimated_1rm_kg': 133.3,
      });
      expect(oneRm.estimated1rmKg, 133.3);

      final point = OneRMPoint.fromJson(<String, dynamic>{
        'date': '2026-11-28',
        'best_estimated_1rm_kg': 107.7,
      });
      expect(point.bestEstimated1rmKg, 107.7);

      final activity = ActivityDay.fromJson(<String, dynamic>{
        'date': '2026-11-28',
        'workouts': 2,
        'sets': 3,
        'volume_kg': 1800.0,
      });
      expect(activity.volumeKg, 1800.0);

      final muscleVolume = MuscleVolume.fromJson(<String, dynamic>{
        'muscle_group': 'chest',
        'sets': 3,
        'volume_kg': 1800.0,
      });
      expect(muscleVolume.muscleGroup, 'chest');

      final nutritionDay = NutritionDay.fromJson(<String, dynamic>{
        'date': '2026-11-28',
        'calories': 525.0,
        'protein_g': 66.1,
        'carbs_g': 42.0,
        'fat_g': 7.6,
        'meals': 2,
      });
      expect(nutritionDay.meals, 2);
    });
  });
}
