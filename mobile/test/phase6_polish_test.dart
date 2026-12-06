import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/config/api_config.dart';
import 'package:iron_coach/core/l10n/app_strings.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/core/theme/app_colors.dart';
import 'package:iron_coach/core/widgets/iron_button.dart';
import 'package:iron_coach/core/widgets/iron_card.dart';
import 'package:iron_coach/features/home/application/home_tour_provider.dart';
import 'package:iron_coach/features/workouts/presentation/rest_timer_card.dart';
import 'package:iron_coach/main.dart';

import 'support/pump_app.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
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

Map<String, dynamic> _authUserJson({bool onboarded = true}) => <String, dynamic>{
      'id': 1,
      'email': 'athlete@ironcoach.app',
      'weight_kg': onboarded ? 80.0 : null,
      'height_cm': onboarded ? 178.0 : null,
      'age': onboarded ? 26 : null,
      'goal': onboarded ? 'build_muscle' : null,
    };

Map<String, dynamic> _emptyDayMealsJson() => <String, dynamic>{
      'date': '2026-12-02',
      'totals': <String, dynamic>{
        'calories': 0.0,
        'protein_g': 0.0,
        'carbs_g': 0.0,
        'fat_g': 0.0,
      },
      'entries': <dynamic>[],
    };

List<Map<String, dynamic>> _sampleExercises() => <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 10,
        'name': 'Barbell Bench Press - Medium Grip',
        'muscle_group': 'chest',
        'equipment': 'barbell',
        'level': 'intermediate',
        'category': 'strength',
        'thumbnail_url': null,
      },
    ];

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    ApiConfig.setBaseUrlOverride(null);
  });

  testWidgets('IronButton and IronCard apply tactile press scale and high contrast', (
    WidgetTester tester,
  ) async {
    var buttonTapped = false;
    var cardTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.nearBlack,
          body: Column(
            children: [
              IronButton(
                label: 'Primary CTA',
                icon: Icons.bolt_rounded,
                onPressed: () => buttonTapped = true,
              ),
              const SizedBox(height: 16),
              IronCard(
                onTap: () => cardTapped = true,
                child: const Text('Interactive Card'),
              ),
            ],
          ),
        ),
      ),
    );

    // Kiwi Lime button text and icon must be high-contrast nearBlack (#080A07).
    final buttonText = tester.widget<Text>(find.text('Primary CTA'));
    final buttonIcon = tester.widget<Icon>(find.byIcon(Icons.bolt_rounded));
    expect(buttonText.style?.color, AppColors.nearBlack);
    expect(buttonIcon.color, AppColors.nearBlack);

    // Press & hold IronButton -> AnimatedScale scales down to 0.965, then returns to 1.0.
    final buttonCenter = tester.getCenter(find.text('Primary CTA'));
    final buttonGesture = await tester.startGesture(buttonCenter);
    await tester.pump(const Duration(milliseconds: 140));
    final buttonScalePressed = tester.widget<AnimatedScale>(
      find.ancestor(
        of: find.text('Primary CTA'),
        matching: find.byType(AnimatedScale),
      ).first,
    );
    expect(buttonScalePressed.scale, closeTo(0.965, 0.001));

    await buttonGesture.up();
    await pumpApp(tester);
    final buttonScaleReleased = tester.widget<AnimatedScale>(
      find.ancestor(
        of: find.text('Primary CTA'),
        matching: find.byType(AnimatedScale),
      ).first,
    );
    expect(buttonScaleReleased.scale, 1.0);
    expect(buttonTapped, isTrue);

    // Press & hold IronCard -> AnimatedScale scales down to 0.975, then returns to 1.0.
    final cardCenter = tester.getCenter(find.text('Interactive Card'));
    final cardGesture = await tester.startGesture(cardCenter);
    await tester.pump(const Duration(milliseconds: 140));
    final cardScalePressed = tester.widget<AnimatedScale>(
      find.ancestor(
        of: find.text('Interactive Card'),
        matching: find.byType(AnimatedScale),
      ).first,
    );
    expect(cardScalePressed.scale, closeTo(0.975, 0.001));

    await cardGesture.up();
    await pumpApp(tester);
    final cardScaleReleased = tester.widget<AnimatedScale>(
      find.ancestor(
        of: find.text('Interactive Card'),
        matching: find.byType(AnimatedScale),
      ).first,
    );
    expect(cardScaleReleased.scale, 1.0);
    expect(cardTapped, isTrue);
  });

  testWidgets('RestTimerCard supports presets, +/-15s, countdown, pause, skip, and completion cue', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.nearBlack,
          body: SingleChildScrollView(
            child: RestTimerCard(
              strings: AppStrings.forLocale(const Locale('en')),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Rest Timer'), findsOneWidget);
    expect(find.text('01:30'), findsOneWidget);

    // Select 60s preset
    await tester.tap(find.text('60s'));
    await pumpApp(tester);
    expect(find.text('01:00'), findsOneWidget);

    // Adjust +15s -> 01:15, then -15s -> 01:00
    await tester.tap(find.text('+15s'));
    await pumpApp(tester);
    expect(find.text('01:15'), findsOneWidget);

    await tester.tap(find.text('-15s'));
    await pumpApp(tester);
    expect(find.text('01:00'), findsOneWidget);

    // Start countdown -> ticks down
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.text('Resting...'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(find.text('00:58'), findsOneWidget);

    // Pause -> stays at 00:58
    await tester.tap(find.text('Pause'));
    await pumpApp(tester);
    expect(find.text('Paused'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('00:58'), findsOneWidget);

    // Skip -> resets to preset 01:00 ready state
    await tester.tap(find.text('Skip'));
    await pumpApp(tester);
    expect(find.text('01:00'), findsOneWidget);
    expect(find.text('Ready between sets'), findsOneWidget);

    // Adjust down to 15s, start, and let countdown complete
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('-15s'));
      await tester.pump();
    }
    expect(find.text('00:15'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    await pumpApp(tester);

    expect(find.text('00:00'), findsOneWidget);
    expect(
      find.text('Rest complete — ready for your next set!'),
      findsOneWidget,
    );
  });

  testWidgets('RestTimerCard renders localized Arabic UI cleanly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: AppColors.nearBlack,
            body: SingleChildScrollView(
              child: RestTimerCard(
                strings: AppStrings.forLocale(const Locale('ar')),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('مؤقت الراحة'), findsOneWidget);
    expect(find.text('60 ث'), findsOneWidget);
    expect(find.text('90 ث'), findsOneWidget);
    expect(find.text('120 ث'), findsOneWidget);
    expect(find.text('ابدأ'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);
  });

  testWidgets('LogWorkoutScreen keeps Weight before Reps visually in both EN (LTR) and AR (RTL)', (
    WidgetTester tester,
  ) async {
    Future<void> verifyOrderForLocale(String localeCode) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': localeCode,
        'iron_coach_display_name': 'Nour',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = InMemoryTokenStorage('tok_rtl_check');
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        if (options.path == '/auth/me') return _json(_authUserJson());
        if (options.path == '/meals') return _json(_emptyDayMealsJson());
        if (options.path == '/stats/activity') return _json(<dynamic>[]);
        if (options.path == '/workouts') return _json(<dynamic>[]);
        if (options.path == '/exercises') return _json(_sampleExercises());
        if (options.path == '/exercises/10/last-session') {
          return _json(<String, dynamic>{'date': null, 'sets': <dynamic>[]});
        }
        return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
      });
      final client = ApiClient(tokenStorage: storage, dio: dio);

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

      final strings = AppStrings.forLocale(Locale(localeCode));
      await tester.tap(find.text(strings.navWorkouts).last);
      await pumpApp(tester);
      await tester.tap(find.text(strings.logWorkoutCta).first);
      await pumpApp(tester);

      // Rest timer is present and non-blocking in LogWorkoutScreen
      expect(find.text(strings.restTimerTitle), findsOneWidget);

      await tester.ensureVisible(find.text(strings.addExerciseButton));
      await tester.tap(find.text(strings.addExerciseButton));
      await pumpApp(tester);
      await tester.tap(find.text('Barbell Bench Press - Medium Grip'));
      await pumpApp(tester);

      final weightField = find.byKey(const ValueKey<String>('weight_10_0'));
      final repsField = find.byKey(const ValueKey<String>('reps_10_0'));
      expect(weightField, findsOneWidget);
      expect(repsField, findsOneWidget);

      final weightX = tester.getTopLeft(weightField).dx;
      final repsX = tester.getTopLeft(repsField).dx;
      expect(
        weightX,
        lessThan(repsX),
        reason: 'Weight input should stay left of Reps input in $localeCode',
      );
    }

    await verifyOrderForLocale('en');
    await verifyOrderForLocale('ar');
  });

  testWidgets(
    'Guided walkthrough shows once after onboarding, steps through all 5 sections, and replays from Profile',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = InMemoryTokenStorage('tok_tour');

      var userJson = _authUserJson(onboarded: false);

      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        if (options.path == '/auth/me' && options.method == 'GET') {
          return _json(userJson);
        }
        if (options.path == '/auth/me' && options.method == 'PATCH') {
          final body = options.data as Map<String, dynamic>;
          userJson = <String, dynamic>{
            ...userJson,
            'weight_kg': body['weight_kg'],
            'height_cm': body['height_cm'],
            'age': body['age'],
            'goal': body['goal'],
          };
          return _json(userJson);
        }
        if (options.path == '/meals') return _json(_emptyDayMealsJson());
        if (options.path == '/stats/activity') return _json(<dynamic>[]);
        if (options.path == '/workouts') return _json(<dynamic>[]);
        return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
      });
      final client = ApiClient(tokenStorage: storage, dio: dio);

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

      // Complete 4-step onboarding
      await tester.enterText(find.byType(TextFormField).first, 'Nour');
      await tester.tap(find.text('Next'));
      await pumpApp(tester);
      await tester.tap(find.text('Build Muscle'));
      await pumpApp(tester);
      await tester.tap(find.text('Next'));
      await pumpApp(tester);
      expect(find.text('Step 3 of 4'), findsOneWidget);
      await tester.tap(find.text('Beginner').hitTestable());
      await tester.tap(find.text('Next'));
      await pumpApp(tester);
      expect(find.text('Step 4 of 4'), findsOneWidget);
      await tester.tap(find.text('Start Training'));
      await pumpApp(tester);

      // The welcome card precedes the five feature steps.
      expect(find.text('Welcome to IRON COACH'), findsOneWidget);
      await tester.tap(find.text('Next').hitTestable());
      await pumpApp(tester);
      expect(find.text('1 / 5'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await pumpApp(tester);
      expect(find.text('2 / 5'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await pumpApp(tester);
      expect(find.text('3 / 5'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await pumpApp(tester);
      expect(find.text('4 / 5'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await pumpApp(tester);
      expect(find.text('5 / 5'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);

      await tester.tap(find.text('Done'));
      await pumpApp(tester);

      // Persisted as completed and overlay is gone
      expect(prefs.getBool(HomeTourNotifier.tourCompletedKey), isTrue);
      expect(find.text('Done'), findsNothing);
      expect(find.text('Skip All'), findsNothing);

      // Restart with the same prefs and verify the completed tour stays closed.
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
      expect(find.text('1 / 5'), findsNothing);
      expect(find.text('Skip All'), findsNothing);

      // Open Profile -> Server URL is hidden by default -> tap Replay App Tour
      await tester.tap(find.byIcon(Icons.person_outline_rounded));
      await pumpApp(tester);
      expect(find.text('Server Base URL'), findsNothing);

      final profileScrollable = find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Scrollable),
      ).first;
      await tester.scrollUntilVisible(
        find.text('Replay App Tour'),
        200,
        scrollable: profileScrollable,
      );
      await tester.tap(find.text('Replay App Tour'));
      await pumpApp(tester);

      // Replay starts at the welcome card, then enters the first feature.
      expect(find.text('Welcome to IRON COACH'), findsOneWidget);
      await tester.tap(find.text('Next').hitTestable());
      await pumpApp(tester);
      expect(find.text('1 / 5'), findsOneWidget);
      expect(find.text('Skip All'), findsOneWidget);
    },
  );

  testWidgets('Profile hides Server Base URL until unlocked by 5 taps in EN and AR', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': 'ar',
      'iron_coach_display_name': 'نور',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = InMemoryTokenStorage('tok_profile');
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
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

    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await pumpApp(tester);

    expect(find.text('إعادة الجولة التعريفية'), findsOneWidget);
    expect(find.text('عنوان الخادم (Base URL)'), findsNothing);
    expect(find.text('خيارات المطوّر'), findsNothing);

    final profileScrollable = find.descendant(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(Scrollable),
    ).first;
    final versionTile = find.byKey(const ValueKey<String>('profile_version_tile'));
    await tester.scrollUntilVisible(
      versionTile,
      200,
      scrollable: profileScrollable,
    );

    // 4 taps keep it hidden
    for (var i = 0; i < 4; i++) {
      await tester.tap(versionTile);
      await tester.pump();
    }
    await pumpApp(tester);
    expect(find.text('خيارات المطوّر'), findsNothing);

    // 5th tap unlocks Server Base URL override card
    await tester.tap(versionTile);
    await pumpApp(tester);
    expect(find.text('خيارات المطوّر'), findsOneWidget);
    expect(find.text('عنوان الخادم (Base URL)'), findsOneWidget);

    // Tapping Hide locks it again
    await tester.scrollUntilVisible(
      find.text('إخفاء'),
      -200,
      scrollable: profileScrollable,
    );
    await tester.tap(find.text('إخفاء'));
    await pumpApp(tester);
    expect(find.text('خيارات المطوّر'), findsNothing);
  });
}
