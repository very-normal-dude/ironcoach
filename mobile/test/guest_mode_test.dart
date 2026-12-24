import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/config/api_config.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/features/auth/application/auth_provider.dart';
import 'package:iron_coach/main.dart';

import 'support/pump_app.dart';

class _CapturedCall {
  _CapturedCall({
    required this.method,
    required this.path,
    required this.queryParameters,
    required this.data,
  });

  final String method;
  final String path;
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

Future<_FakeAdapter> _pumpApp(
  WidgetTester tester, {
  String locale = 'en',
  bool initialGuest = false,
  bool reusePreferences = false,
  Future<ResponseBody> Function(RequestOptions options)? handler,
  Size viewportSize = const Size(412, 915),
}) async {
  tester.view.physicalSize = viewportSize;
  tester.view.devicePixelRatio = 1.0;

  if (!reusePreferences) {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': locale,
      if (initialGuest) AuthNotifier.isGuestPrefsKey: true,
    });
  }
  final prefs = await SharedPreferences.getInstance();
  final storage = InMemoryTokenStorage();
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
  final adapter = _FakeAdapter(
    handler ??
        (options) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        },
  );
  dio.httpClientAdapter = adapter;
  final client = ApiClient(tokenStorage: storage, dio: dio);

  // Model an app restart by tearing down the previous router first.
  await tester.pumpWidget(const SizedBox.shrink());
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
  await pumpApp(tester);
  return adapter;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    ApiConfig.setBaseUrlOverride(null);
  });

  testWidgets(
    'Welcome -> Continue as Guest enters shell without auth API calls and persists flag',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final adapter = await _pumpApp(tester, locale: 'en');

      expect(find.text('Continue as Guest'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('welcome_continue_guest_btn')),
      );
      await pumpApp(tester);

      // Zero auth or write API calls fired.
      expect(adapter.calls, isEmpty);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AuthNotifier.isGuestPrefsKey), isTrue);

      // Home renders guest greeting & badge without server error.
      expect(find.text('Exploring as Guest'), findsOneWidget);
      expect(find.text('Guest Mode'), findsOneWidget);
      expect(
        find.text(
          'Unable to reach the server. Check your network and server URL.',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Login screen Continue as Guest enters Guest Mode and persists across restart',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final adapter = await _pumpApp(tester, locale: 'en');

      await tester.tap(find.text('I already have an account'));
      await pumpApp(tester);

      expect(find.text('Continue as Guest'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('auth_continue_guest_btn')),
      );
      await pumpApp(tester);

      expect(adapter.calls, isEmpty);
      expect(find.text('Exploring as Guest'), findsOneWidget);

      // Restart with persisted guest flag and no token.
      final restartAdapter = await _pumpApp(
        tester,
        locale: 'en',
        reusePreferences: true,
      );
      expect(restartAdapter.calls, isEmpty);
      expect(find.text('Exploring as Guest'), findsOneWidget);
    },
  );

  testWidgets(
    'Guests can browse Exercises, Foods (EN/AR), and local 1RM/BMI calculators with offline server',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final adapter = await _pumpApp(tester, locale: 'en', initialGuest: true);

      // 1. Workouts -> lands on Exercises catalog, offline fallback works cleanly.
      await tester.tap(findNavTab('Workouts'));
      await pumpApp(tester);
      expect(find.text('Barbell Bench Press - Medium Grip'), findsOneWidget);
      expect(
        find.text(
          'Unable to reach the server. Check your network and server URL.',
        ),
        findsNothing,
      );

      // Open Exercise Detail -> instructions visible, Log button triggers Auth Gate.
      await tester.tap(find.text('Barbell Bench Press - Medium Grip'));
      await pumpApp(tester);
      expect(find.text('Instructions'), findsOneWidget);
      await tester.tap(find.text('Log with this Exercise'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsOneWidget);

      // Dismiss Auth Gate and go back to Workouts.
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);
      await tester.pageBack();
      await pumpApp(tester);

      // 2. Workouts -> 1RM Tool works locally with zero error.
      await tester.tap(find.text('1RM Tool'));
      await pumpApp(tester);
      final oneRmFields = find.byType(TextFormField);
      await tester.enterText(oneRmFields.at(0), '100');
      await tester.enterText(oneRmFields.at(1), '5');
      await tester.tap(find.text('Calculate 1RM'));
      await pumpApp(tester);
      expect(find.text('116.7 kg'), findsOneWidget);

      // 3. Nutrition -> Search Foods Database works without hitting /foods API.
      await tester.tap(findNavTab('Nutrition'));
      await pumpApp(tester);
      await tester.tap(find.text('Search Foods Database'));
      await pumpApp(tester);
      expect(
        find.text('Chicken, broilers or fryers, breast, skinless, cooked'),
        findsOneWidget,
      );
      expect(adapter.calls.where((c) => c.path.startsWith('/foods')), isEmpty);

      // Tapping My Foods triggers Auth Gate Modal.
      await tester.tap(find.text('My Foods'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);

      // Open Food Detail -> Log CTA triggers Auth Gate.
      await tester.tap(
        find.text('Chicken, broilers or fryers, breast, skinless, cooked'),
      );
      await pumpApp(tester);
      expect(find.text('Nutrition per 100 g'), findsOneWidget);
      await tester.tap(find.text('Log Meal with This Food'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);
      await tester.pageBack();
      await pumpApp(tester);
      await tester.pageBack();
      await pumpApp(tester);

      // 4. Progress -> lands on Body calculators (BMI + local 1RM).
      await tester.tap(findNavTab('Progress'));
      await pumpApp(tester);
      expect(find.text('Body Mass Index (BMI)'), findsOneWidget);
      final measurements = find.byType(TextField);
      await tester.enterText(measurements.at(0), '٧٥');
      await tester.enterText(measurements.at(1), '1');
      await pumpApp(tester);
      expect(find.text('750000.0'), findsNothing);
      expect(find.text('Enter a valid height in cm (100–250)'), findsOneWidget);
      await tester.enterText(measurements.at(1), '١٧٥');
      await pumpApp(tester);
      expect(find.text('24.5'), findsOneWidget);
      await tester.tap(find.text('Log Weight'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);
    },
  );

  testWidgets(
    'Restricted tabs/actions trigger Auth Gate Modal and AI Coach never fires requests',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final adapter = await _pumpApp(tester, locale: 'en', initialGuest: true);

      // Workouts -> History tab & Log Workout button
      await tester.tap(findNavTab('Workouts'));
      await pumpApp(tester);
      await tester.tap(find.text('Log Workout'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);

      await tester.tap(find.text('History'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);
      expect(find.text('Workout History Requires an Account'), findsOneWidget);

      // Progress -> Overview & Lifts tabs
      await tester.tap(findNavTab('Progress'));
      await pumpApp(tester);
      await tester.tap(find.text('Overview'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsOneWidget);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);
      expect(find.text('Saved Progress & Activity Logs'), findsOneWidget);

      // AI Coach -> Advice & Chat actions
      await tester.tap(findNavTab('AI Coach'));
      await pumpApp(tester);
      await tester.tap(find.text('Get Advice'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsWidgets);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);

      await tester.tap(find.text('Chat'));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsWidgets);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);

      await tester.tap(find.byIcon(Icons.send_rounded));
      await pumpApp(tester);
      expect(find.text('Sign in to unlock full access'), findsWidgets);
      await tester.tap(find.text('Continue Browsing as Guest'));
      await pumpApp(tester);

      expect(
        adapter.calls.where(
          (c) =>
              c.path == '/advice' ||
              c.path == '/chat' ||
              c.path == '/workouts' ||
              c.path == '/meals',
        ),
        isEmpty,
      );
    },
  );

  testWidgets(
    'Arabic RTL Guest Mode, Profile/Settings badge, language toggle, and clean exit to Login',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Narrow 360px screen to verify zero overflow in Arabic RTL & English LTR.
      final adapter = await _pumpApp(
        tester,
        locale: 'ar',
        viewportSize: const Size(360, 800),
        handler: (options) async {
          if (options.path == '/auth/login' && options.method == 'POST') {
            return _json(<String, dynamic>{
              'access_token': 'real_tok',
              'token_type': 'bearer',
            });
          }
          if (options.path == '/auth/me' && options.method == 'GET') {
            return _json(<String, dynamic>{
              'id': 5,
              'email': 'real@ironcoach.app',
              'weight_kg': 78.0,
              'height_cm': 176.0,
              'age': 27,
              'goal': 'build_muscle',
            });
          }
          if (options.path == '/meals') {
            return _json(<String, dynamic>{
              'date': '2026-12-02',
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
        },
      );

      // Welcome in Arabic
      expect(find.text('المتابعة كزائر'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('welcome_continue_guest_btn')),
      );
      await pumpApp(tester);

      expect(find.text('أهلاً بك في وضع الزائر'), findsOneWidget);
      expect(find.text('وضع الزائر'), findsOneWidget);

      // Open Profile & verify Guest Mode header + Arabic Auth Gate strings
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      await pumpApp(tester);
      expect(find.text('وضع الزائر'), findsWidgets);
      expect(find.text('تسجيل الدخول / إنشاء حساب'), findsWidgets);

      // Tapping guest avatar badge triggers Arabic Auth Gate Modal
      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await pumpApp(tester);
      final modalFinder = find.byKey(
        const ValueKey<String>('guest_auth_gate_modal'),
      );
      expect(modalFinder, findsOneWidget);
      expect(
        find.descendant(
          of: modalFinder,
          matching: find.text('سجّل الدخول لفتح جميع الميزات'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: modalFinder,
          matching: find.text(
            'أنشئ حساباً أو سجّل الدخول لحفظ تمارينك، متابعة تغذيتك، والتحدث مع المدرب الذكي.',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('متابعة التصفح كزائر'), findsOneWidget);
      await tester.tap(find.text('متابعة التصفح كزائر'));
      await pumpApp(tester);

      // Switch language to English in Profile
      final profileScroll = find
          .descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('English'),
        180,
        scrollable: profileScroll,
      );
      await tester.tap(find.text('English'));
      await pumpApp(tester);
      expect(find.text('Profile & Settings'), findsOneWidget);
      expect(find.text('Guest Mode'), findsWidgets);

      // Also check Settings header displays Guest Mode + Sign In CTA
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await pumpApp(tester);
      expect(find.text('Guest Mode'), findsOneWidget);
      expect(find.text('Sign In / Create Account'), findsOneWidget);

      // Tap Sign In / Create Account -> exits Guest Mode & goes to Login
      await tester.tap(find.text('Sign In / Create Account'));
      await pumpApp(tester);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AuthNotifier.isGuestPrefsKey), isNull);
      expect(find.widgetWithText(ElevatedButton, 'Sign In'), findsOneWidget);

      // Sign in with real account -> clears guest state and loads authenticated dashboard
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'real@ironcoach.app');
      await tester.enterText(fields.at(1), 'password123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
      await pumpApp(tester);

      expect(prefs.getBool(AuthNotifier.isGuestPrefsKey), isNull);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Guest Mode'), findsNothing);
      expect(adapter.calls.any((c) => c.path == '/auth/login'), isTrue);
    },
  );
}
