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
import 'package:iron_coach/data/repositories/local_body_weight_repository.dart';
import 'package:iron_coach/data/repositories/local_chat_history_repository.dart';
import 'package:iron_coach/data/repositories/local_plan_repository.dart';
import 'package:iron_coach/data/repositories/local_settings_repository.dart';
import 'package:iron_coach/features/home/application/home_tour_provider.dart';
import 'package:iron_coach/main.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<String> paths = <String>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    paths.add('${options.method} ${options.path}');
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
    'Startup expired token (401 on /auth/me) clears token and routes to Login with session-expired notice',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
        'iron_coach_display_name': 'Nour',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = InMemoryTokenStorage('expired_tok');
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      final adapter = _FakeAdapter((options) async {
        return _json(<String, dynamic>{
          'detail': 'Invalid token',
        }, statusCode: 401);
      });
      dio.httpClientAdapter = adapter;
      final client = ApiClient(tokenStorage: storage, dio: dio);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            tokenStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(client),
          ],
          child: const IronCoachApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(adapter.paths, contains('GET /auth/me'));
      expect(await storage.readToken(), isNull);
      expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);
      expect(
        find.text('Your session has expired. Please sign in again.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Mid-session 401 expires session gracefully and routes to Login with notice',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
        'iron_coach_display_name': 'Nour',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = InMemoryTokenStorage('valid_tok');
      var expireOnMeals = false;

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        if (options.path == '/auth/me') {
          return _json(<String, dynamic>{
            'id': 1,
            'email': 'nour@ironcoach.app',
            'weight_kg': 80.0,
            'height_cm': 178.0,
            'age': 26,
            'goal': 'build_muscle',
          });
        }
        if (options.path == '/workouts' && expireOnMeals) {
          return _json(<String, dynamic>{'detail': 'Expired'}, statusCode: 401);
        }
        if (options.path == '/meals') {
          return _json(<String, dynamic>{
            'date': '2026-12-03',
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

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            tokenStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWith((ref) {
              return ApiClient(
                tokenStorage: storage,
                dio: dio,
                onUnauthorized: () {
                  ref.read(authSessionExpiredCounterProvider.notifier).state++;
                },
              );
            }),
          ],
          child: const IronCoachApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, Nour'), findsOneWidget);

      // Next protected request gets 401 -> redirects to Login with notice.
      expireOnMeals = true;
      await tester.tap(find.text('Workouts').last);
      await tester.pumpAndSettle();

      expect(await storage.readToken(), isNull);
      expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);
      expect(
        find.text('Your session has expired. Please sign in again.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Forgot Password sends a code, handles rejection and returns to sign-in',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = InMemoryTokenStorage();
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      final adapter = _FakeAdapter((options) async {
        if (options.path == '/auth/password-reset/request') {
          expect(options.data, {'email': 'user@ironcoach.app'});
          return _json({'message': 'Accepted'}, statusCode: 202);
        }
        expect(options.path, '/auth/password-reset/confirm');
        final data = options.data as Map<String, dynamic>;
        expect(data['email'], 'user@ironcoach.app');
        expect(data['new_password'], 'new-password');
        if (data['code'] == '012345') return ResponseBody.fromString('', 204);
        return _json({'detail': 'Invalid or expired reset code'}, statusCode: 400);
      });
      dio.httpClientAdapter = adapter;
      final client = ApiClient(tokenStorage: storage, dio: dio);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            tokenStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(client),
          ],
          child: const IronCoachApp(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('I already have an account'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('forgot_password_btn')),
      );
      await tester.pumpAndSettle();

      // Empty email -> validation error
      await tester.tap(
        find.byKey(const ValueKey<String>('forgot_password_submit_btn')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Please enter your email'), findsOneWidget);

      final sheetEmailField = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(sheetEmailField, 'user@ironcoach.app');
      await tester.tap(
        find.byKey(const ValueKey<String>('forgot_password_submit_btn')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Resend in 60s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 60));
      await tester.tap(find.text('Resend code'));
      await tester.pumpAndSettle();

      final fields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(fields.at(0), '999999');
      await tester.enterText(fields.at(1), 'new-password');
      await tester.enterText(fields.at(2), 'new-password');
      final resetButton = find.widgetWithText(ElevatedButton, 'Reset Password');
      await tester.ensureVisible(resetButton);
      await tester.tap(resetButton);
      await tester.pumpAndSettle();
      expect(
        find.text('The code is invalid or expired. Check it or request a new one.'),
        findsOneWidget,
      );
      await tester.enterText(fields.at(0), '٠١٢٣٤٥');
      await tester.ensureVisible(resetButton);
      await tester.tap(resetButton);
      await tester.pumpAndSettle();
      expect(find.text('Password changed. Sign in with your new password.'), findsOneWidget);
      expect(adapter.paths, [
        'POST /auth/password-reset/request',
        'POST /auth/password-reset/request',
        'POST /auth/password-reset/confirm',
        'POST /auth/password-reset/confirm',
      ]);
      await tester.tap(find.descendant(
        of: find.byType(BottomSheet),
        matching: find.widgetWithText(ElevatedButton, 'Sign In'),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.translate_rounded));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('forgot_password_btn')),
      );
      await tester.pumpAndSettle();
      expect(find.text('نسيت كلمة المرور'), findsOneWidget);
    },
  );

  testWidgets(
    'Settings shows placeholder Privacy Policy & Terms of Service, and Delete Account clears local account data while preserving unrelated settings',
    (WidgetTester tester) async {
      const userEmail = 'athlete@ironcoach.app';
      const userId = 42;
      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
        'iron_coach_display_name': 'Nour',
        'iron_coach_display_name_$userEmail': 'Nour',
        'iron_coach_display_name_id_$userId': 'Nour',
        'iron_coach_avatar_b64': 'YWJj',
        'iron_coach_avatar_b64_$userEmail': 'YWJj',
        '${LocalBodyWeightRepository.storageKeyPrefix}_$userEmail': jsonEncode(
          <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'bw_1',
              'date': '2026-12-01',
              'weight_kg': 80.0,
            },
          ],
        ),
        '${LocalPlanRepository.storageKeyPrefix}_$userEmail': jsonEncode(
          <String, dynamic>{'1': 'push_a'},
        ),
        '${LocalChatHistoryRepository.sessionsStorageKeyPrefix}_$userId':
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'chat_1',
                'title': 'Split advice',
                'updated_at': '2026-12-01T10:00:00Z',
                'turns': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'role': 'user',
                    'content': 'Hi',
                    'is_mock': false,
                  },
                ],
              },
            ]),
        LocalSettingsRepository.storageKey: jsonEncode(<String, dynamic>{
          'weight_precision_kg': 0.25,
          'weight_step_kg': 1.25,
        }),
        ApiBaseUrlNotifier.storageKey: 'http://127.0.0.1:8000',
        HomeTourNotifier.tourCompletedKey: true,
      });

      final prefs = await SharedPreferences.getInstance();
      final storage = InMemoryTokenStorage('tok_active');
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        if (options.path == '/auth/me') {
          return _json(<String, dynamic>{
            'id': userId,
            'email': userEmail,
            'weight_kg': 80.0,
            'height_cm': 178.0,
            'age': 26,
            'goal': 'build_muscle',
          });
        }
        if (options.path == '/meals') {
          return _json(<String, dynamic>{
            'date': '2026-12-03',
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
          key: UniqueKey(),
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            tokenStorageProvider.overrideWithValue(storage),
            apiClientProvider.overrideWithValue(client),
          ],
          child: const IronCoachApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Settings
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();

      final settingsScroll = find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first;

      // 1. Privacy Policy placeholder view
      await tester.scrollUntilVisible(
        find.text('Privacy Policy'),
        220,
        scrollable: settingsScroll,
      );
      await tester.tap(find.text('Privacy Policy'));
      await tester.pumpAndSettle();
      expect(find.text('Placeholder Draft'), findsOneWidget);
      expect(
        find.text('1. Data Collection Disclosure [Placeholder]'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 2. Terms of Service placeholder view
      await tester.scrollUntilVisible(
        find.text('Terms of Service'),
        220,
        scrollable: settingsScroll,
      );
      await tester.tap(find.text('Terms of Service'));
      await tester.pumpAndSettle();
      expect(find.text('Placeholder Draft'), findsOneWidget);
      expect(
        find.text('1. Account & Service Use [Placeholder]'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 3. Delete Account & Data with confirmation
      final deleteBtn = find.byKey(
        const ValueKey<String>('settings_delete_account_btn'),
      );
      await tester.scrollUntilVisible(
        deleteBtn,
        220,
        scrollable: settingsScroll,
      );
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      expect(find.text('Delete Account & Data'), findsWidgets);
      expect(
        find.textContaining(
          'Remote server account deletion is currently unavailable',
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('confirm_delete_account_btn')),
      );
      await tester.pumpAndSettle();

      // Returned to Login screen cleanly
      expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);
      expect(await storage.readToken(), isNull);

      // Account-scoped local data cleared
      expect(prefs.getString('iron_coach_display_name'), isNull);
      expect(prefs.getString('iron_coach_display_name_$userEmail'), isNull);
      expect(prefs.getString('iron_coach_display_name_id_$userId'), isNull);
      expect(prefs.getString('iron_coach_avatar_b64'), isNull);
      expect(prefs.getString('iron_coach_avatar_b64_$userEmail'), isNull);
      expect(
        prefs.getString(
          '${LocalBodyWeightRepository.storageKeyPrefix}_$userEmail',
        ),
        isNull,
      );
      expect(
        prefs.getString('${LocalPlanRepository.storageKeyPrefix}_$userEmail'),
        isNull,
      );
      expect(
        prefs.getString(
          '${LocalChatHistoryRepository.sessionsStorageKeyPrefix}_$userId',
        ),
        isNull,
      );

      // Unrelated settings & preferences preserved
      expect(prefs.getString('iron_coach_locale'), 'en');
      expect(prefs.getString(LocalSettingsRepository.storageKey), isNotNull);
      expect(
        prefs.getString(ApiBaseUrlNotifier.storageKey),
        'http://127.0.0.1:8000',
      );
      expect(prefs.getBool(HomeTourNotifier.tourCompletedKey), isTrue);
    },
  );
}
