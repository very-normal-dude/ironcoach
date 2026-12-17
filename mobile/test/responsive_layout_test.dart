import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iron_coach/core/config/api_base_url_provider.dart';
import 'package:iron_coach/core/l10n/app_strings.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/core/router/app_router.dart';
import 'package:iron_coach/core/theme/app_colors.dart';
import 'package:iron_coach/data/models/stats.dart';
import 'package:iron_coach/data/models/streak_freeze.dart';
import 'package:iron_coach/data/models/training_plan.dart';
import 'package:iron_coach/data/models/user.dart';
import 'package:iron_coach/data/repositories/local_plan_repository.dart';
import 'package:iron_coach/data/repositories/local_settings_repository.dart';
import 'package:iron_coach/features/auth/application/auth_provider.dart';
import 'package:iron_coach/features/auth/presentation/loading_screen.dart';
import 'package:iron_coach/features/auth/presentation/login_screen.dart';
import 'package:iron_coach/features/auth/presentation/register_screen.dart';
import 'package:iron_coach/features/auth/presentation/welcome_screen.dart';
import 'package:iron_coach/features/coach/presentation/coach_screen.dart';
import 'package:iron_coach/features/home/application/home_plan_provider.dart';
import 'package:iron_coach/features/home/presentation/home_screen.dart';
import 'package:iron_coach/features/nutrition/presentation/food_detail_screen.dart';
import 'package:iron_coach/features/nutrition/presentation/foods_browser_sheet.dart';
import 'package:iron_coach/features/nutrition/presentation/log_meal_screen.dart';
import 'package:iron_coach/features/nutrition/presentation/nutrition_screen.dart';
import 'package:iron_coach/features/onboarding/presentation/onboarding_screen.dart';
import 'package:iron_coach/features/profile/presentation/avatar_crop_dialog.dart';
import 'package:iron_coach/features/profile/presentation/profile_screen.dart';
import 'package:iron_coach/features/progress/application/progress_providers.dart';
import 'package:iron_coach/features/progress/presentation/progress_screen.dart';
import 'package:iron_coach/features/settings/application/settings_provider.dart';
import 'package:iron_coach/features/settings/presentation/settings_screen.dart';
import 'package:iron_coach/features/workouts/presentation/exercise_detail_screen.dart';
import 'package:iron_coach/features/workouts/presentation/log_workout_screen.dart';
import 'package:iron_coach/features/workouts/presentation/weekly_plan_tab.dart';
import 'package:iron_coach/features/workouts/presentation/workouts_screen.dart';
import 'package:iron_coach/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_app.dart';

class _LayoutAuth extends AuthNotifier {
  _LayoutAuth(this.initial);

  final AuthState initial;

  @override
  AuthState build() => initial;
}

class _LayoutAdapter implements HttpClientAdapter {
  static const _exercise = {
    'id': 42,
    'name': 'Supported single-arm dumbbell row with a controlled tempo',
    'name_ar': 'تمرين سحب الدمبل بذراع واحدة مع تحكم بسرعة الحركة',
    'muscle_group': 'lats',
    'equipment': 'dumbbell',
    'level': 'intermediate',
    'category': 'strength',
    'instructions': ['Move slowly and control the dumbbell.'],
    'instructions_ar': ['تحكم بحركة الدمبل وحافظ على سرعة ثابتة.'],
  };

  static const _food = {
    'id': 7,
    'name': 'Oven-roasted chicken breast with grains and vegetables',
    'name_ar': 'صدر دجاج مشوي بالفرن مع الحبوب والخضروات الطازجة',
    'calories': 165,
    'protein_g': 31,
    'carbs_g': 3,
    'fat_g': 4,
    'source': 'user',
  };

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final Object? body = switch (options.path) {
      '/exercises' => [_exercise],
      '/exercises/42' => _exercise,
      '/exercises/42/last-session' => {'sets': []},
      '/foods' => [_food],
      '/foods/7' => _food,
      '/meals' => {
        'date': options.queryParameters['date'],
        'totals': {'calories': 0, 'protein_g': 0, 'carbs_g': 0, 'fat_g': 0},
        'entries': [],
      },
      '/workouts' ||
      '/stats/activity' ||
      '/stats/muscle-volume' ||
      '/stats/nutrition' ||
      '/exercises/42/progress' ||
      '/body-weight' => [],
      _ => null,
    };
    return ResponseBody.fromString(
      jsonEncode(body ?? {'detail': 'Unavailable in layout fixture'}),
      body == null ? 404 : 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

Future<ProviderContainer> _pumpLayoutApp(
  WidgetTester tester, {
  required String language,
  required AuthState auth,
  List<ActivityDay>? activity,
}) async {
  SharedPreferences.setMockInitialValues({'iron_coach_locale': language});
  final prefs = await SharedPreferences.getInstance();
  final tokens = InMemoryTokenStorage();
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'))
    ..httpClientAdapter = _LayoutAdapter();
  addTearDown(dio.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(() => _LayoutAuth(auth)),
        if (activity != null)
          activityStatsProvider.overrideWith((ref) async => activity),
        apiClientProvider.overrideWithValue(
          ApiClient(tokenStorage: tokens, dio: dio),
        ),
      ],
      child: const IronCoachApp(),
    ),
  );
  await tester.pump();
  return ProviderScope.containerOf(tester.element(find.byType(IronCoachApp)));
}

void _setViewport(WidgetTester tester, Size size, double scale) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
  tester.view.viewPadding = tester.view.padding;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _waitForImageWork(
  WidgetTester tester,
  bool Function() ready,
) async {
  final elapsed = Stopwatch()..start();
  while (!ready() && elapsed.elapsed < const Duration(seconds: 3)) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(ready(), isTrue);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  for (final language in ['ar', 'en']) {
    testWidgets('Settings limits the freeze to 1–30 days in $language', (
      tester,
    ) async {
      _setViewport(tester, const Size(320, 540), language == 'ar' ? 2 : 1);
      final strings = AppStrings.forLocale(Locale(language));
      final container = await _pumpLayoutApp(
        tester,
        language: language,
        auth: const AuthState.guest(),
      );
      container.read(routerProvider).go(AppRoutes.settings);
      await pumpApp(tester);
      expect(find.textContaining('JSON'), findsNothing);
      expect(find.text('نسخ الخطة واستعادتها'), findsNothing);
      expect(find.text('Plan Backup & Restore'), findsNothing);
      final plus = find.byTooltip(strings.streakFreezeAddDay);
      final minus = find.byTooltip(strings.streakFreezeRemoveDay);
      await tester.ensureVisible(plus);
      await pumpApp(tester);
      await tester.tap(minus);
      await tester.pump();
      expect(container.read(streakFreezeProvider).days, 1);
      for (var days = 2; days <= 30; days++) {
        await tester.tap(plus);
        await tester.pump();
        expect(container.read(streakFreezeProvider).days, days);
      }
      await tester.tap(plus);
      await tester.pump();
      expect(container.read(streakFreezeProvider).days, 30);
      for (var i = 0; i < 3; i++) {
        await tester.tap(minus);
        await tester.pump();
      }
      expect(find.text('27'), findsOneWidget);
      final toggle = find.descendant(
        of: find.byKey(const ValueKey('streak_freeze_toggle')),
        matching: find.byType(Switch),
      );
      await tester.ensureVisible(toggle);
      await pumpApp(tester);
      await tester.tap(toggle);
      await pumpApp(tester);
      expect(container.read(workoutStreakProvider).freezeActive, isTrue);
      container.invalidate(streakFreezeProvider);
      await pumpApp(tester);
      expect(
        container
            .read(streakFreezeProvider)
            .remaining(container.read(streakTodayProvider)),
        27,
      );
      await tester.tap(toggle);
      await pumpApp(tester);
      expect(container.read(workoutStreakProvider).freezeActive, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  for (final language in ['ar', 'en']) {
    testWidgets('Activity heatmap shows protected dates in $language', (
      tester,
    ) async {
      _setViewport(tester, const Size(360, 800), 1);
      const user = User(id: 5, email: 'athlete@example.test');
      final today = streakDate(DateTime.now());
      String date(int offset) =>
          streakDateKey(today.add(Duration(days: offset)));
      final strings = AppStrings.forLocale(Locale(language));
      final container = await _pumpLayoutApp(
        tester,
        language: language,
        auth: const AuthState(status: AuthStatus.authenticated, user: user),
        activity: [
          ActivityDay(date: date(-1), workouts: 1, sets: 4, volumeKg: 0),
          ActivityDay(date: date(-7), workouts: 2, sets: 8, volumeKg: 400),
        ],
      );
      final repo = container.read(localSettingsRepositoryProvider);
      await repo.saveFreeze(
        LocalSettingsRepository.freezeKey(
          container.read(apiBaseUrlProvider),
          user,
        ),
        StreakFreeze(days: 6, start: today.subtract(const Duration(days: 3))),
      );
      container.invalidate(streakFreezeProvider);
      container.read(routerProvider).go(AppRoutes.progress);
      await pumpApp(tester);

      Finder cell(int offset) =>
          find.byKey(ValueKey('activity_day_${date(offset)}'));
      BoxDecoration style(int offset) =>
          tester.widget<Container>(cell(offset)).decoration! as BoxDecoration;
      Color border(int offset) => (style(offset).border! as Border).top.color;

      for (final days in kActivityWindowOptions) {
        container.read(activityWindowDaysProvider.notifier).state = days;
        await pumpApp(tester);
        expect(find.text('2/$days'), findsOneWidget);
        expect(find.text(strings.frozenDayLabel), findsOneWidget);
        expect(find.text(strings.frozenWorkoutLabel), findsOneWidget);
        expect(cell(1), findsNothing);
        for (final metric in HeatmapMetric.values) {
          container.read(heatmapMetricProvider.notifier).state = metric;
          await pumpApp(tester);
          expect(style(0).color, AppColors.electricBlue);
          expect(style(-3).color, AppColors.electricBlue);
          expect(style(-4).color, AppColors.nearBlack);
          expect(style(-7).color, AppColors.kiwiLime);
          expect(border(-7), isNot(AppColors.electricBlue));
          expect(border(-1), AppColors.electricBlue);
          expect(
            style(-1).color,
            AppColors.kiwiLime.withValues(
              alpha: metric == HeatmapMetric.volumeKg ? 0.26 : 0.72,
            ),
          );
        }
        await tester.ensureVisible(cell(-1));
        await tester.tap(cell(-1));
        await pumpApp(tester);
        expect(border(-1), AppColors.electricBlue);
        expect(
          find.textContaining('${strings.frozenWorkoutLabel} · 0'),
          findsOneWidget,
        );
        await tester.ensureVisible(cell(0));
        await tester.tap(cell(0));
        await pumpApp(tester);
        expect(find.text(strings.frozenDayLabel), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      }

      await container.read(streakFreezeProvider.notifier).setEnabled(false);
      await pumpApp(tester);
      expect(style(0).color, AppColors.nearBlack);
      expect(style(-2).color, AppColors.electricBlue);
      expect(border(-1), AppColors.electricBlue);
    });
  }

  const cases = [
    (size: Size(400, 689), language: 'ar', scale: 1.0),
    (size: Size(320, 480), language: 'ar', scale: 2.0),
    (size: Size(360, 640), language: 'en', scale: 1.3),
    (size: Size(450, 932), language: 'en', scale: 1.0),
  ];

  for (final config in cases) {
    testWidgets('Swap picker remains usable at $config', (tester) async {
      _setViewport(tester, config.size, config.scale);
      final locale = Locale(config.language);
      final strings = AppStrings.forLocale(locale);
      const currentDay = DateTime.tuesday;
      final template = StarterWorkoutTemplates.all.first;
      const custom = WorkoutTemplate(
        id: 'custom:long',
        titleEn: 'Upper body training with endurance and accessory exercises',
        titleAr:
            'تمرين الجزء العلوي من الجسم مع تمارين التحمل والتمارين المساعدة',
        subtitleEn: '',
        subtitleAr: '',
        exercises: [],
        isCustom: true,
      );
      final original = WeeklySchedule(
        days: {currentDay: template.id, DateTime.sunday: custom.id},
        customTemplates: const [custom],
      );
      final container = await _pumpLayoutApp(
        tester,
        language: config.language,
        auth: const AuthState.guest(),
      );
      final repo = container.read(localPlanRepositoryProvider);
      container.read(routerProvider).go(AppRoutes.workouts);
      await pumpApp(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(strings.workoutsTabPlan).hitTestable());
      await pumpApp(tester);

      final plan = find.byType(WeeklyPlanTab);
      final planScroll = find.descendant(
        of: plan,
        matching: find.byType(Scrollable),
      );
      final currentCard = find.byKey(
        const ValueKey('plan_day_card_$currentDay'),
      );
      final swapButton = find.byKey(const ValueKey('day_sheet_swap_btn'));
      final pickerTitle = find.text(strings.swapDayPickerTitle);

      for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
        if (day == currentDay) continue;
        await container
            .read(weeklyScheduleProvider.notifier)
            .replaceSchedule(original);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          currentCard,
          64,
          scrollable: planScroll,
        );
        await Scrollable.ensureVisible(
          tester.element(currentCard),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        await tester.tap(currentCard.hitTestable());
        await tester.pumpAndSettle();
        final daySheet = find.ancestor(
          of: swapButton,
          matching: find.byType(BottomSheet),
        );
        await tester.scrollUntilVisible(
          swapButton.hitTestable(),
          64,
          scrollable: find.descendant(
            of: daySheet,
            matching: find.byType(Scrollable),
          ),
        );
        await tester.tap(swapButton);
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Opening picker for $day',
        );
        expect(pickerTitle, findsOneWidget);

        final picker = find.ancestor(
          of: pickerTitle,
          matching: find.byType(BottomSheet),
        );
        final pickerScroll = find.descendant(
          of: picker,
          matching: find.byType(Scrollable),
        );
        final nav = find.byKey(const ValueKey('floating_nav_capsule'));
        expect(
          tester.getBottomLeft(pickerScroll).dy,
          lessThanOrEqualTo(tester.getTopLeft(nav).dy),
        );
        Finder pickerDay(int value) => find.descendant(
          of: picker,
          matching: find.text(strings.weekdayFull(value)),
        );
        expect(pickerDay(currentDay), findsNothing);
        final target = pickerDay(day);
        if (config.size.height == 480 && day == DateTime.sunday) {
          expect(target.hitTestable(), findsNothing);
        }
        await tester.scrollUntilVisible(
          target.hitTestable(),
          80,
          scrollable: pickerScroll,
        );
        expect(target.hitTestable(), findsOneWidget);
        if (config.size.height == 480 && day == DateTime.sunday) {
          expect(
            tester.state<ScrollableState>(pickerScroll).position.pixels,
            greaterThan(0),
          );
          expect(
            find
                .descendant(
                  of: picker,
                  matching: find.text(custom.title(isArabic: strings.isArabic)),
                )
                .hitTestable(),
            findsOneWidget,
          );
        }
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(pickerTitle, findsNothing);
        expect(swapButton, findsNothing);
        final expected = {
          day: template.id,
          if (day == DateTime.sunday)
            currentDay: custom.id
          else
            DateTime.sunday: custom.id,
        };
        expect(container.read(weeklyScheduleProvider).days, expected);
        expect((await repo.loadSchedule(userScope: '_guest')).days, expected);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Completing swap for $day',
        );
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }
    });
  }

  for (final config in [
    (size: const Size(320, 568), language: 'ar', scale: 1.6),
    (size: const Size(430, 844), language: 'en', scale: 1.0),
  ]) {
    testWidgets('Bottom navigation expands the selected tab at $config', (
      tester,
    ) async {
      _setViewport(tester, config.size, config.scale);
      final strings = AppStrings.forLocale(Locale(config.language));
      final container = await _pumpLayoutApp(
        tester,
        language: config.language,
        auth: const AuthState.guest(),
      );
      container.read(routerProvider).go(AppRoutes.home);
      await pumpApp(tester);

      final bar = find.byKey(const ValueKey('floating_nav_capsule'));
      final home = findNavTab(strings.navHome);
      final coach = findNavTab(strings.navAiCoach);
      final homeLabel = find.descendant(
        of: bar,
        matching: find.text(strings.navHome),
      );
      final coachLabel = find.descendant(
        of: bar,
        matching: find.text(strings.navAiCoach),
      );
      final collapsed = tester.getSize(coach).width;
      final expanded = tester.getSize(home).width;
      expect(collapsed, greaterThanOrEqualTo(48));
      expect(expanded, greaterThan(collapsed));
      expect(homeLabel, findsOneWidget);
      expect(coachLabel, findsNothing);
      expect(
        tester.getCenter(home).dx,
        strings.isArabic
            ? greaterThan(tester.getCenter(coach).dx)
            : lessThan(tester.getCenter(coach).dx),
      );

      await tester.tap(coach);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        tester.getSize(coach).width,
        inExclusiveRange(collapsed, expanded),
      );
      await pumpApp(tester);

      expect(find.byType(CoachScreen), findsOneWidget);
      expect(tester.getSize(coach).width, closeTo(expanded, 0.1));
      expect(tester.getSize(home).width, closeTo(collapsed, 0.1));
      expect(homeLabel, findsNothing);
      expect(coachLabel, findsOneWidget);
      final coachSemantics = tester.getSemantics(coach).getSemanticsData();
      expect(coachSemantics.label, strings.navAiCoach);
      expect(coachSemantics.flagsCollection.isSelected, ui.Tristate.isTrue);
      expect(coachSemantics.hasAction(ui.SemanticsAction.tap), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Signed-in routes lay out at $config', (tester) async {
      _setViewport(tester, config.size, config.scale);
      final container = await _pumpLayoutApp(
        tester,
        language: config.language,
        auth: const AuthState(
          status: AuthStatus.authenticated,
          user: User(
            id: 1,
            email: 'responsive-layout-test@example.test',
            displayName: 'An athlete with a long display name',
            weightKg: 80,
            heightCm: 178,
            age: 26,
            goal: 'build_muscle',
          ),
        ),
      );
      final router = container.read(routerProvider);
      final strings = AppStrings.forLocale(Locale(config.language));
      final routes = <(String, Type)>[
        (AppRoutes.home, HomeScreen),
        (AppRoutes.workouts, WorkoutsScreen),
        (AppRoutes.exerciseDetailPath(42), ExerciseDetailScreen),
        ('${AppRoutes.logWorkout}?exerciseId=42', LogWorkoutScreen),
        (AppRoutes.nutrition, NutritionScreen),
        (AppRoutes.foodsBrowser, FoodsBrowserScreen),
        (AppRoutes.foodDetailPath(7), FoodDetailScreen),
        (AppRoutes.logMeal, LogMealScreen),
        (AppRoutes.progress, ProgressScreen),
        (AppRoutes.coach, CoachScreen),
        (AppRoutes.profile, ProfileScreen),
        (AppRoutes.settings, SettingsScreen),
      ];
      final failures = <String>[];
      void recordLayoutError(String target) {
        final exception = tester.takeException();
        if (exception != null) failures.add('$target: $exception');
      }

      void recordClippedLabel(String label) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        final painter = TextPainter(
          text: paragraph.text,
          textDirection: paragraph.textDirection,
          textScaler: paragraph.textScaler,
        )..layout();
        if (painter.height > paragraph.size.height + 0.1) {
          failures.add(
            'Filter "$label" needs ${painter.height} px, '
            'has ${paragraph.size.height} px.',
          );
        }
        painter.dispose();
      }

      for (final (location, screen) in routes) {
        router.go(location);
        await pumpApp(tester);
        expect(find.byType(screen).hitTestable(), findsOneWidget);
        recordLayoutError(location);
        if (screen == WorkoutsScreen) {
          for (final label in [
            strings.workoutsTabPlan,
            strings.workoutsTabMuscleMap,
            strings.workoutsTabOneRm,
            strings.workoutsTabExercises,
          ]) {
            await tester.tap(find.text(label).hitTestable());
            await pumpApp(tester);
            recordLayoutError('$location $label');
            if (label == strings.workoutsTabExercises) {
              recordClippedLabel(strings.allMusclesFilter);
            }
            if (label == strings.workoutsTabPlan) {
              await tester.tap(find.byKey(const ValueKey('plan_options_btn')));
              await pumpApp(tester);
              final sheet = find.byType(BottomSheet);
              expect(find.textContaining('JSON'), findsNothing);
              expect(
                find.byKey(const ValueKey('plan_opt_print_pdf')),
                findsOneWidget,
              );
              final lastOption = find.byKey(
                const ValueKey('plan_opt_from_history'),
              );
              await tester.ensureVisible(lastOption);
              await pumpApp(tester);
              recordLayoutError('Weekly plan options');
              if (lastOption.hitTestable().evaluate().isEmpty) {
                failures.add('Last weekly plan option is inaccessible.');
              }
              Navigator.of(tester.element(sheet)).pop();
              await pumpApp(tester);
            }
          }
        }
        if (screen == FoodsBrowserScreen) {
          recordClippedLabel(strings.foodCategoryAll);
          final search = find.byType(TextField).hitTestable();
          await tester.enterText(search, 'chicken');
          tester.view.viewInsets = const FakeViewPadding(bottom: 330);
          await pumpApp(tester);
          recordLayoutError('Food browser keyboard');
          expect(search, findsOneWidget);
          tester.view.resetViewInsets();
          await pumpApp(tester);
        }
        if (screen == LogMealScreen) {
          final chooseFood = find.text(strings.chooseFoodPlaceholder);
          await tester.ensureVisible(chooseFood);
          await tester.tap(chooseFood.hitTestable());
          await pumpApp(tester);
          final picker = find.byType(FoodPickerSheet);
          final search = find.descendant(
            of: picker,
            matching: find.byType(TextField),
          );
          await tester.enterText(search, 'chicken');
          tester.view.viewInsets = const FakeViewPadding(bottom: 330);
          await tester.pump(const Duration(milliseconds: 350));
          await pumpApp(tester);
          recordLayoutError('Food picker keyboard');
          final list = find.descendant(
            of: picker,
            matching: find.byType(CustomScrollView),
          );
          final keyboardTop = config.size.height - 330;
          if (tester.getBottomLeft(list).dy > keyboardTop) {
            failures.add('Food picker results are covered by the keyboard.');
          }
          final foodName =
              _LayoutAdapter._food[strings.isArabic ? 'name_ar' : 'name']
                  as String;
          final choice = find.descendant(
            of: picker,
            matching: find.text(foodName),
          );
          await tester.scrollUntilVisible(
            choice.hitTestable(),
            65,
            scrollable: find
                .descendant(of: list, matching: find.byType(Scrollable))
                .first,
          );
          expect(tester.getCenter(choice).dy, lessThan(keyboardTop));
          await tester.tap(choice.hitTestable());
          tester.view.resetViewInsets();
          await pumpApp(tester);
          expect(picker, findsNothing);
          expect(find.text(foodName), findsOneWidget);
          recordLayoutError('Selected food in meal form');
        }
        if (screen == CoachScreen) {
          final chatTab = find.text(strings.coachTabChat);
          await tester.ensureVisible(chatTab);
          await tester.tap(chatTab.hitTestable());
          await pumpApp(tester);
          recordLayoutError('Chat tab');
          await tester.enterText(
            find.byType(TextField).hitTestable(),
            'Explain how to plan the next exercise.\nHere is a second line.\n'
            'This is a third line of context.',
          );
          tester.view.viewInsets = const FakeViewPadding(bottom: 270);
          await pumpApp(tester);
          recordLayoutError('Chat keyboard');
          if (find
              .byTooltip(strings.sendMessageTooltip)
              .hitTestable()
              .evaluate()
              .isEmpty) {
            failures.add('Chat send is inaccessible with the keyboard open.');
          }
          tester.view.resetViewInsets();
          await pumpApp(tester);
        }
        if (screen == ProgressScreen) {
          await tester.tap(find.text(strings.progressTabBody).hitTestable());
          await pumpApp(tester);
          recordLayoutError('Progress body');
          final logWeight = find.text(strings.logWeightButton);
          await tester.ensureVisible(logWeight);
          await tester.tap(logWeight);
          await pumpApp(tester);
          final dialog = find.byType(AlertDialog);
          expect(dialog, findsOneWidget);
          tester.view.viewInsets = const FakeViewPadding(bottom: 270);
          await pumpApp(tester);
          recordLayoutError('Weight dialog keyboard');
          tester.view.resetViewInsets();
          Navigator.of(tester.element(dialog)).pop();
          await pumpApp(tester);
          await tester.tap(find.text(strings.progressTabLifts).hitTestable());
          await pumpApp(tester);
          recordLayoutError('Progress lifts');
        }
      }
      expect(failures, isEmpty);
    });
  }

  testWidgets('Auth forms and password reset fit above a keyboard', (
    tester,
  ) async {
    _setViewport(tester, const Size(320, 568), 1.6);
    final container = await _pumpLayoutApp(
      tester,
      language: 'ar',
      auth: const AuthState.unauthenticated(),
    );
    final router = container.read(routerProvider);
    await pumpApp(tester);
    expect(find.byType(WelcomeScreen).hitTestable(), findsOneWidget);
    router.go(AppRoutes.register);
    await pumpApp(tester);
    expect(find.byType(RegisterScreen).hitTestable(), findsOneWidget);
    router.go(AppRoutes.login);
    await pumpApp(tester);
    expect(find.byType(LoginScreen).hitTestable(), findsOneWidget);
    final strings = AppStrings.forLocale(const Locale('ar'));
    final usb = find.text(strings.usbPhone);
    await tester.ensureVisible(usb);
    await tester.tap(usb);
    await tester.pumpAndSettle();
    await tester.tap(find.text(strings.androidEmulator));
    await tester.pumpAndSettle();
    expect(container.read(apiBaseUrlProvider), 'http://10.0.2.2:8000');
    await tester.tap(find.text(strings.androidEmulator));
    await tester.pumpAndSettle();
    await tester.tap(usb);
    await tester.pumpAndSettle();
    expect(container.read(apiBaseUrlProvider), 'http://127.0.0.1:8000');
    final forgot = find.text(strings.forgotPasswordButton);
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await pumpApp(tester);
    final sheet = find.byType(BottomSheet);
    final field = find.descendant(of: sheet, matching: find.byType(TextField));
    await tester.enterText(field, 'layout@example.test');
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    await pumpApp(tester);
    final button = find.descendant(
      of: sheet,
      matching: find.text(strings.forgotPasswordSubmit),
    );
    await tester.ensureVisible(button);
    expect(button.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Onboarding renders in a narrow RTL viewport', (tester) async {
    _setViewport(tester, const Size(320, 568), 1.6);
    await _pumpLayoutApp(
      tester,
      language: 'ar',
      auth: const AuthState(status: AuthStatus.needsOnboarding),
    );
    await pumpApp(tester);
    expect(find.byType(OnboardingScreen).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Startup recovery actions fit on a short screen', (tester) async {
    _setViewport(tester, const Size(320, 480), 2);
    await _pumpLayoutApp(
      tester,
      language: 'ar',
      auth: const AuthState.loading(
        startupError: ApiException(message: 'Connection failed.'),
      ),
    );
    await pumpApp(tester);
    expect(find.byType(LoadingScreen).hitTestable(), findsOneWidget);
    final strings = AppStrings.forLocale(const Locale('ar'));
    final switchAccount = find.text(strings.signOutAndSwitch);
    await tester.ensureVisible(switchAccount);
    expect(switchAccount.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Avatar crop stays square with reachable controls', (
    tester,
  ) async {
    _setViewport(tester, const Size(320, 480), 2);
    final strings = AppStrings.forLocale(const Locale('en'));
    final image = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNoaGgAAAME'
      'AYFL09IQAAAAAElFTkSuQmCC',
    );
    Uint8List? cropped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                cropped = await showAvatarCropDialog(
                  context,
                  imageBytes: image,
                  strings: strings,
                );
              },
              child: const Text('Open crop'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open crop'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final viewer = find.byType(InteractiveViewer);
    final preview = find.descendant(
      of: viewer,
      matching: find.byWidgetPredicate(
        (widget) => widget is RawImage && widget.image != null,
      ),
    );
    await _waitForImageWork(tester, () => preview.evaluate().isNotEmpty);
    final bounds = tester.getRect(viewer);
    expect(bounds.height, closeTo(bounds.width, 0.1));
    expect(find.text(strings.cancel).hitTestable(), findsOneWidget);
    await tester.tap(find.text(strings.confirmAction).hitTestable());
    await _waitForImageWork(tester, () => cropped != null);
    final size = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(cropped!);
      final frame = await codec.getNextFrame();
      final size = Size(
        frame.image.width.toDouble(),
        frame.image.height.toDouble(),
      );
      frame.image.dispose();
      codec.dispose();
      return size;
    });
    expect(size, const Size(330, 330));
    expect(tester.takeException(), isNull);
  });
}
