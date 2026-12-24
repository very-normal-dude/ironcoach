import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/config/api_base_url_provider.dart';
import 'package:iron_coach/core/config/api_config.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/main.dart';

import 'support/pump_app.dart';

class _CapturedCall {
  _CapturedCall({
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

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<_CapturedCall> calls = <_CapturedCall>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(
      _CapturedCall(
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

ResponseBody _json(Object? body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    ApiConfig.setBaseUrlOverride(null);
  });

  testWidgets(
    'Register -> 4-step onboarding -> Home Dashboard -> Profile -> Logout',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = InMemoryTokenStorage();

      Map<String, dynamic> userJson = <String, dynamic>{
        'id': 7,
        'email': 'athlete@ironcoach.app',
        'weight_kg': null,
        'height_cm': null,
        'age': null,
        'goal': null,
      };

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      final adapter = _FakeAdapter((options) async {
        if (options.path == '/auth/register' && options.method == 'POST') {
          final registration = options.data as Map<String, dynamic>;
          expect(registration['age'], 25);
          expect(registration['accepted_terms'], isTrue);
          return _json(userJson, statusCode: 201);
        }
        if (options.path == '/auth/login' && options.method == 'POST') {
          return _json(<String, dynamic>{
            'access_token': 'tok_phase2',
            'token_type': 'bearer',
          });
        }
        if (options.path == '/auth/me' && options.method == 'GET') {
          return _json(userJson);
        }
        if (options.path == '/auth/me' && options.method == 'PATCH') {
          final body = options.data as Map<String, dynamic>;
          userJson = <String, dynamic>{
            ...userJson,
            if (body.containsKey('display_name'))
              'display_name': body['display_name'],
            if (body.containsKey('weight_kg')) 'weight_kg': body['weight_kg'],
            if (body.containsKey('height_cm')) 'height_cm': body['height_cm'],
            if (body.containsKey('age')) 'age': body['age'],
            if (body.containsKey('goal')) 'goal': body['goal'],
          };
          return _json(userJson);
        }
        if (options.path == '/meals' && options.method == 'GET') {
          return _json(<String, dynamic>{
            'date': '2026-12-01',
            'totals': <String, dynamic>{
              'calories': 1420.0,
              'protein_g': 115.0,
              'carbs_g': 130.0,
              'fat_g': 42.0,
            },
            'entries': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 1,
                'date': '2026-12-01',
                'meal_type': 'lunch',
                'quantity_g': 200.0,
                'food': <String, dynamic>{
                  'id': 5,
                  'name': 'Chicken breast',
                  'name_ar': 'صدر دجاج',
                  'calories': 165.0,
                  'protein_g': 31.0,
                  'carbs_g': 0.0,
                  'fat_g': 3.6,
                  'source': 'user',
                },
                'nutrition': <String, dynamic>{
                  'calories': 330.0,
                  'protein_g': 62.0,
                  'carbs_g': 0.0,
                  'fat_g': 7.2,
                },
              },
            ],
          });
        }
        if (options.path == '/stats/activity' && options.method == 'GET') {
          return _json(<Map<String, dynamic>>[
            <String, dynamic>{
              'date': '2026-11-30',
              'workouts': 1,
              'sets': 12,
              'volume_kg': 4200.0,
            },
            <String, dynamic>{
              'date': '2026-12-01',
              'workouts': 2,
              'sets': 18,
              'volume_kg': 5800.0,
            },
          ]);
        }
        if (options.path == '/workouts' && options.method == 'GET') {
          return _json(<Map<String, dynamic>>[
            <String, dynamic>{
              'id': 9,
              'date': '2026-12-01',
              'notes': 'Heavy Upper Day',
              'sets': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 101,
                  'exercise_id': 4,
                  'weight_kg': 100.0,
                  'reps': 5,
                  'estimated_1rm_kg': 116.7,
                  'is_pr': true,
                },
              ],
            },
          ]);
        }
        return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
      });
      dio.httpClientAdapter = adapter;

      final client = ApiClient(tokenStorage: storage, dio: dio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            tokenStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(client),
          ],
          child: const IronCoachApp(),
        ),
      );
      await pumpApp(tester);

      // Welcome -> Register
      expect(find.text('Get Started'), findsOneWidget);
      await tester.tap(find.text('Get Started'));
      await pumpApp(tester);

      expect(find.text('Create Account'), findsNWidgets(2));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'athlete@ironcoach.app');
      await tester.enterText(fields.at(1), 'strongpass123');
      await tester.enterText(fields.at(2), '17');
      final submit = find.widgetWithText(ElevatedButton, 'Create Account');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await pumpApp(tester);
      expect(find.text('Age must be between 18 and 100'), findsOneWidget);
      expect(
        find.text('Accept both documents to create an account.'),
        findsOneWidget,
      );
      for (final title in ['Privacy Policy', 'Terms of Service']) {
        await tester.ensureVisible(find.text(title));
        await tester.tap(find.text(title));
        await pumpApp(tester);
        expect(find.text('17 December 2026'), findsOneWidget);
        await tester.pageBack();
        await pumpApp(tester);
      }
      await tester.enterText(fields.at(2), '٢٥');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await pumpApp(tester);
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create Account'),
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
      await pumpApp(tester);

      // Should land on Onboarding Step 1 (Display Name)
      expect(find.text('Step 1 of 4'), findsOneWidget);
      expect(find.text('What should we call you?'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Nour');
      await tester.tap(find.text('Next'));
      await pumpApp(tester);

      // Step 2: Goal Selection
      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.text('Gain Strength'), findsOneWidget);
      await tester.tap(find.text('Gain Strength'));
      await pumpApp(tester);
      await tester.tap(find.text('Next'));
      await pumpApp(tester);

      // Step 3: Training experience
      expect(find.text('Step 3 of 4'), findsOneWidget);
      await tester.tap(find.text('Intermediate').hitTestable());
      await tester.tap(find.text('Next'));
      await pumpApp(tester);

      // Step 4: Body Metrics
      expect(find.text('Step 4 of 4'), findsOneWidget);
      await tester.tap(find.text('Start Training'));
      await pumpApp(tester);

      // Verify PATCH /auth/me was sent with expected onboarding values
      final patchCall = adapter.calls.firstWhere(
        (c) => c.path == '/auth/me' && c.method == 'PATCH',
      );
      expect(patchCall.data, <String, dynamic>{
        'display_name': 'Nour',
        'weight_kg': 75.0,
        'height_cm': 175.0,
        'age': 25,
        'goal': 'gain_strength',
      });
      expect(prefs.getString('iron_coach_display_name'), 'Nour');

      // Guided walkthrough auto-shows once after onboarding; dismiss it
      expect(find.text('Skip All'), findsOneWidget);
      await tester.tap(find.text('Skip All'));
      await pumpApp(tester);

      // Home Dashboard rendered with real API summaries
      expect(find.text('Welcome back, Nour'), findsOneWidget);
      expect(find.text('Gain Strength'), findsOneWidget);
      await scrollHomeTo(tester, find.text("Today's Nutrition"));
      expect(find.text('1420 kcal'), findsOneWidget);
      expect(find.text('115 g'), findsOneWidget);
      await scrollHomeTo(tester, find.text('2/7'));
      expect(find.text('2/7'), findsOneWidget);
      expect(find.text('Heavy Upper Day'), findsOneWidget);
      expect(find.text('PR'), findsOneWidget);

      // Navigate across bottom tabs
      await tester.tap(findNavTab('Workouts'));
      await pumpApp(tester);
      expect(find.text('Log Workout'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);

      await tester.tap(findNavTab('Home'));
      await pumpApp(tester);

      // Open Profile & Settings
      await scrollHomeTo(tester, find.byTooltip('Profile'), delta: -220);
      await tester.tap(find.byTooltip('Profile'));
      await pumpApp(tester);
      expect(find.text('Profile & Settings'), findsOneWidget);

      // Update display name and save
      await tester.enterText(find.byType(TextFormField).first, 'Nour Pro');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await pumpApp(tester);
      expect(prefs.getString('iron_coach_display_name'), 'Nour Pro');

      // Dismiss SnackBar timer before scrolling & unlocking Developer Options
      await tester.pump(const Duration(seconds: 5));
      await pumpApp(tester);

      // Server Base URL is hidden behind 5-tap Developer Options unlock
      expect(find.text('Apply URL'), findsNothing);
      final profileScrollable = find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      final versionTile = find.byKey(
        const ValueKey<String>('profile_version_tile'),
      );
      await tester.scrollUntilVisible(
        versionTile,
        200,
        scrollable: profileScrollable,
      );
      for (var i = 0; i < 5; i++) {
        await tester.tap(versionTile);
        await tester.pump();
      }
      await pumpApp(tester);

      // Dismiss unlock SnackBar
      await tester.pump(const Duration(seconds: 5));
      await pumpApp(tester);

      // Apply custom Server Base URL and verify persistence
      await tester.scrollUntilVisible(
        find.text('Apply URL'),
        200,
        scrollable: profileScrollable,
      );
      final serverUrlField = find.byType(TextFormField).last;
      await tester.enterText(serverUrlField, 'http://192.168.1.55:8000/');
      await tester.tap(find.text('Apply URL'));
      await pumpApp(tester);
      expect(
        prefs.getString(ApiBaseUrlNotifier.storageKey),
        'http://192.168.1.55:8000',
      );

      // Reset Server Base URL
      await tester.tap(find.text('Reset Default'));
      await pumpApp(tester);
      expect(prefs.getString(ApiBaseUrlNotifier.storageKey), isNull);

      // Dismiss SnackBar timer before tapping Log Out at the bottom
      await tester.pump(const Duration(seconds: 5));
      await pumpApp(tester);

      // Switch language to Arabic and verify instant RTL update
      await tester.scrollUntilVisible(
        find.text('العربية'),
        -200,
        scrollable: profileScrollable,
      );
      await tester.tap(find.text('العربية'));
      await pumpApp(tester);
      expect(find.text('الملف الشخصي والإعدادات'), findsOneWidget);

      // Confirm sign-out and verify that the Arabic Welcome screen returns.
      final signOut = find.byKey(
        const ValueKey<String>('profile_sign_out_btn'),
      );
      await tester.scrollUntilVisible(
        signOut,
        200,
        scrollable: profileScrollable,
      );
      expect(
        find.descendant(of: signOut, matching: find.text('تسجيل خروج')),
        findsOneWidget,
      );
      await tester.tap(signOut);
      await pumpApp(tester);
      final confirmation = find.byType(AlertDialog);
      expect(find.text('تأكيد تسجيل الخروج'), findsOneWidget);
      await tester.tap(
        find.descendant(of: confirmation, matching: find.text('تسجيل خروج')),
      );
      await pumpApp(tester);
      expect(find.text('ابدأ الآن'), findsOneWidget);
      expect(await storage.readToken(), isNull);
    },
  );

  testWidgets('Register surfaces localized 409 conflict error', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': 'en',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = InMemoryTokenStorage();
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      return _json(<String, dynamic>{
        'detail': 'Email already registered',
      }, statusCode: 409);
    });
    final client = ApiClient(tokenStorage: storage, dio: dio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          tokenStorageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(client),
        ],
        child: const IronCoachApp(),
      ),
    );
    await pumpApp(tester);

    await tester.tap(find.text('Get Started'));
    await pumpApp(tester);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'dup@ironcoach.app');
    await tester.enterText(fields.at(1), 'password123');
    await tester.enterText(fields.at(2), '٢٥');
    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await pumpApp(tester);
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Create Account'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await pumpApp(tester);

    expect(
      find.text('This email is already registered. Please sign in.'),
      findsOneWidget,
    );
  });

  testWidgets('Login validates fields and surfaces localized 401 error', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': 'en',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = InMemoryTokenStorage();
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      return _json(<String, dynamic>{
        'detail': 'Incorrect email or password',
      }, statusCode: 401);
    });
    final client = ApiClient(tokenStorage: storage, dio: dio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          tokenStorageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(client),
        ],
        child: const IronCoachApp(),
      ),
    );
    await pumpApp(tester);

    await tester.tap(find.text('I already have an account'));
    await pumpApp(tester);

    // Submit empty -> validation errors
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await pumpApp(tester);
    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);

    // Invalid short password -> 8-64 error
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'user@example.com');
    await tester.enterText(fields.at(1), 'short');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await pumpApp(tester);
    expect(find.text('Password must be 8 to 64 characters'), findsOneWidget);

    // Valid length -> server 401 localized error
    await tester.enterText(fields.at(1), 'wrongpass123');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await pumpApp(tester);
    expect(find.text('Incorrect email or password.'), findsOneWidget);
  });

  testWidgets('Home Dashboard shows retry state when server is unreachable', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': 'en',
      'iron_coach_display_name': 'Nour',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = InMemoryTokenStorage('valid_tok');
    var shouldFailDashboard = true;

    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') {
        return _json(<String, dynamic>{
          'id': 1,
          'email': 'nour@example.com',
          'weight_kg': 80.0,
          'height_cm': 180.0,
          'age': 26,
          'goal': 'build_muscle',
        });
      }
      if (shouldFailDashboard) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      }
      if (options.path == '/meals') {
        return _json(<String, dynamic>{
          'date': '2026-12-01',
          'totals': <String, dynamic>{
            'calories': 0.0,
            'protein_g': 0.0,
            'carbs_g': 0.0,
            'fat_g': 0.0,
          },
          'entries': <dynamic>[],
        });
      }
      return _json(<dynamic>[]);
    });
    final client = ApiClient(tokenStorage: storage, dio: dio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          tokenStorageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(client),
        ],
        child: const IronCoachApp(),
      ),
    );
    await pumpApp(tester);

    expect(find.text('Welcome back, Nour'), findsOneWidget);
    await scrollHomeTo(
      tester,
      find.byKey(const ValueKey<String>('home_error')),
    );
    expect(
      find.text(
        'Unable to reach the server. Check your network and server URL.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);

    shouldFailDashboard = false;
    await tester.tap(find.text('Retry'));
    await pumpApp(tester);

    expect(find.text('No meals logged today yet'), findsOneWidget);
    await scrollHomeTo(tester, find.text('No workouts logged yet'));
    expect(find.text('No workouts logged yet'), findsOneWidget);
  });
}
