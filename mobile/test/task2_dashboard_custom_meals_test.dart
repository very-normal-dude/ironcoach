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
import 'package:iron_coach/core/utils/nutrition_targets.dart';
import 'package:iron_coach/data/models/custom_meal.dart';
import 'package:iron_coach/data/models/user.dart';
import 'package:iron_coach/data/repositories/local_custom_meal_repository.dart';
import 'package:iron_coach/features/home/presentation/home_screen.dart';
import 'package:iron_coach/features/nutrition/application/nutrition_providers.dart';
import 'package:iron_coach/features/nutrition/presentation/nutrition_screen.dart';
import 'package:iron_coach/main.dart';

import 'support/pump_app.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<({String method, String path, dynamic data})> calls =
      <({String method, String path, dynamic data})>[];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((method: options.method, path: options.path, data: options.data));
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

class _MutableFakeServer {
  _MutableFakeServer({String? initialGoal, double? initialWeightKg}) {
    user = <String, dynamic>{
      'id': 1,
      'email': 'athlete@ironcoach.app',
      'weight_kg': initialWeightKg ?? 80.0,
      'height_cm': 178.0,
      'age': 26,
      'goal': initialGoal ?? 'build_muscle',
    };
  }

  late Map<String, dynamic> user;
  final List<Map<String, dynamic>> foods = <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 1,
      'name': 'Chicken breast, cooked',
      'name_ar': 'صدر دجاج مطبوخ',
      'calories': 165.0,
      'protein_g': 31.0,
      'carbs_g': 0.0,
      'fat_g': 3.6,
      'source': 'usda_foundation',
    },
  ];
  final List<Map<String, dynamic>> mealLogs = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> workouts = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> exercises = <Map<String, dynamic>>[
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
  int _nextFoodId = 100;
  int _nextMealId = 200;
  int _nextWorkoutId = 300;
  int _nextSetId = 400;

  Future<ResponseBody> handle(RequestOptions options) async {
    final todayIso = formatIsoDate(DateTime.now());

    if (options.path == '/auth/me' && options.method == 'GET') {
      return _json(user);
    }
    if (options.path == '/auth/me' && options.method == 'PATCH') {
      final body = options.data as Map<String, dynamic>;
      user = <String, dynamic>{
        ...user,
        if (body.containsKey('weight_kg')) 'weight_kg': body['weight_kg'],
        if (body.containsKey('height_cm')) 'height_cm': body['height_cm'],
        if (body.containsKey('age')) 'age': body['age'],
        if (body.containsKey('goal')) 'goal': body['goal'],
      };
      return _json(user);
    }

    if (options.path == '/foods' && options.method == 'GET') {
      return _json(foods);
    }
    if (options.path == '/foods' && options.method == 'POST') {
      final body = options.data as Map<String, dynamic>;
      final created = <String, dynamic>{
        'id': _nextFoodId++,
        'name': body['name'],
        'name_ar': body['name_ar'],
        'calories': (body['calories'] as num).toDouble(),
        'protein_g': (body['protein_g'] as num).toDouble(),
        'carbs_g': (body['carbs_g'] as num).toDouble(),
        'fat_g': (body['fat_g'] as num).toDouble(),
        'source': 'user',
      };
      foods.add(created);
      return _json(created, statusCode: 201);
    }

    if (options.path == '/meals' && options.method == 'GET') {
      final reqDate = (options.queryParameters['date'] as String?) ?? todayIso;
      final entries = mealLogs
          .where((m) => m['date'] == reqDate)
          .toList(growable: false);
      double cal = 0, p = 0, c = 0, f = 0;
      for (final e in entries) {
        final n = e['nutrition'] as Map<String, dynamic>;
        cal += (n['calories'] as num).toDouble();
        p += (n['protein_g'] as num).toDouble();
        c += (n['carbs_g'] as num).toDouble();
        f += (n['fat_g'] as num).toDouble();
      }
      return _json(<String, dynamic>{
        'date': reqDate,
        'totals': <String, dynamic>{
          'calories': cal,
          'protein_g': p,
          'carbs_g': c,
          'fat_g': f,
        },
        'entries': entries,
      });
    }

    if (options.path == '/meals' && options.method == 'POST') {
      final body = options.data as Map<String, dynamic>;
      final foodId = (body['food_id'] as num).toInt();
      final qty = (body['quantity_g'] as num).toDouble();
      final date = (body['date'] as String?) ?? todayIso;
      final mealType = body['meal_type'] as String?;
      final food = foods.cast<Map<String, dynamic>?>().firstWhere(
        (f) => f?['id'] == foodId,
        orElse: () => null,
      );
      if (food == null) {
        return _json(<String, dynamic>{
          'detail': 'Food not found',
        }, statusCode: 404);
      }
      final factor = qty / 100.0;
      final created = <String, dynamic>{
        'id': _nextMealId++,
        'date': date,
        'meal_type': mealType,
        'quantity_g': qty,
        'food': Map<String, dynamic>.from(food),
        'nutrition': <String, dynamic>{
          'calories': double.parse(
            (((food['calories'] as num).toDouble()) * factor).toStringAsFixed(
              2,
            ),
          ),
          'protein_g': double.parse(
            (((food['protein_g'] as num).toDouble()) * factor).toStringAsFixed(
              2,
            ),
          ),
          'carbs_g': double.parse(
            (((food['carbs_g'] as num).toDouble()) * factor).toStringAsFixed(2),
          ),
          'fat_g': double.parse(
            (((food['fat_g'] as num).toDouble()) * factor).toStringAsFixed(2),
          ),
        },
      };
      mealLogs.add(created);
      return _json(created, statusCode: 201);
    }

    if (options.path.startsWith('/meals/') && options.method == 'DELETE') {
      final id = int.tryParse(options.path.split('/').last);
      mealLogs.removeWhere((m) => m['id'] == id);
      return ResponseBody.fromString('', 204);
    }

    if (options.path == '/stats/nutrition' && options.method == 'GET') {
      final byDate = <String, List<Map<String, dynamic>>>{};
      for (final m in mealLogs) {
        byDate
            .putIfAbsent(m['date'] as String, () => <Map<String, dynamic>>[])
            .add(m);
      }
      final out = byDate.entries.map((entry) {
        double cal = 0, p = 0, c = 0, f = 0;
        for (final m in entry.value) {
          final n = m['nutrition'] as Map<String, dynamic>;
          cal += (n['calories'] as num).toDouble();
          p += (n['protein_g'] as num).toDouble();
          c += (n['carbs_g'] as num).toDouble();
          f += (n['fat_g'] as num).toDouble();
        }
        return <String, dynamic>{
          'date': entry.key,
          'calories': cal,
          'protein_g': p,
          'carbs_g': c,
          'fat_g': f,
          'meals': entry.value.length,
        };
      }).toList();
      return _json(out);
    }

    if (options.path == '/exercises' && options.method == 'GET') {
      return _json(exercises);
    }
    if (options.path.startsWith('/exercises/') &&
        options.path.endsWith('/last-session')) {
      return _json(<String, dynamic>{'date': null, 'sets': <dynamic>[]});
    }
    if (options.path == '/exercises/10' && options.method == 'GET') {
      return _json(<String, dynamic>{
        ...exercises.first,
        'source_id': 'Bench',
        'primary_muscles': <String>['chest'],
        'secondary_muscles': <String>['triceps'],
        'instructions': <String>['Press bar.'],
        'image_urls': <String>[],
      });
    }

    if (options.path == '/workouts' && options.method == 'GET') {
      return _json(workouts.reversed.toList());
    }
    if (options.path == '/workouts' && options.method == 'POST') {
      final body = options.data as Map<String, dynamic>;
      final rawSets = body['sets'] as List<dynamic>;
      final createdSets = rawSets.map((s) {
        final m = s as Map<String, dynamic>;
        final w = (m['weight_kg'] as num).toDouble();
        final r = (m['reps'] as num).toInt();
        return <String, dynamic>{
          'id': _nextSetId++,
          'exercise_id': m['exercise_id'],
          'weight_kg': w,
          'reps': r,
          'estimated_1rm_kg': double.parse(
            (w * (1 + r / 30.0)).toStringAsFixed(1),
          ),
          'is_pr': false,
        };
      }).toList();
      final created = <String, dynamic>{
        'id': _nextWorkoutId++,
        'date': body['date'],
        'notes': body['notes'],
        'sets': createdSets,
      };
      workouts.add(created);
      return _json(created, statusCode: 201);
    }
    if (options.path.startsWith('/workouts/') && options.method == 'DELETE') {
      final id = int.tryParse(options.path.split('/').last);
      workouts.removeWhere((w) => w['id'] == id);
      return ResponseBody.fromString('', 204);
    }

    if (options.path == '/stats/activity' && options.method == 'GET') {
      final byDate = <String, List<Map<String, dynamic>>>{};
      for (final w in workouts) {
        byDate
            .putIfAbsent(w['date'] as String, () => <Map<String, dynamic>>[])
            .add(w);
      }
      final out = byDate.entries.map((entry) {
        int setsCount = 0;
        double vol = 0;
        for (final w in entry.value) {
          final sets = w['sets'] as List<dynamic>;
          setsCount += sets.length;
          for (final s in sets) {
            final sm = s as Map<String, dynamic>;
            vol +=
                ((sm['weight_kg'] as num).toDouble()) *
                ((sm['reps'] as num).toInt());
          }
        }
        return <String, dynamic>{
          'date': entry.key,
          'workouts': entry.value.length,
          'sets': setsCount,
          'volume_kg': vol,
        };
      }).toList();
      return _json(out);
    }

    if (options.path == '/stats/muscle-volume' && options.method == 'GET') {
      return _json(<dynamic>[]);
    }

    return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
  }
}

Future<_FakeAdapter> _pumpApp(
  WidgetTester tester, {
  required _MutableFakeServer server,
  required SharedPreferences prefs,
}) async {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1.0;

  final storage = InMemoryTokenStorage('tok_task2');
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
  final adapter = _FakeAdapter(server.handle);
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

Future<void> _scrollHomeTo(
  WidgetTester tester,
  Finder target, {
  double delta = 240,
}) async {
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: find
        .descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await pumpApp(tester);
}

Future<void> _scrollNutritionTo(
  WidgetTester tester,
  Finder target, {
  double delta = 240,
}) async {
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: find
        .descendant(
          of: find.byType(NutritionScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await pumpApp(tester);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    ApiConfig.setBaseUrlOverride(null);
  });

  group('Unit: NutritionTargetsCalculator & CustomMeal', () {
    test(
      'calculates targets per goal and handles incomplete metrics safely',
      () {
        const baseUser = User(
          id: 1,
          email: 'a@b.com',
          weightKg: 80,
          heightCm: 178,
          age: 26,
          goal: 'build_muscle',
        );
        final muscle = NutritionTargetsCalculator.calculate(user: baseUser);
        expect(muscle, isNotNull);
        // BMR = 800 + 1112.5 - 130 = 1782.5 -> 1783; Maint = 2764; +250 = 3014
        expect(muscle!.calorieTarget, 3014);
        expect(muscle.proteinTargetG, 144); // 1.8 * 80

        final loseFat = NutritionTargetsCalculator.calculate(
          user: baseUser.copyWith(goal: 'lose_fat'),
        );
        expect(loseFat!.calorieTarget, 2364); // 2764 - 400
        expect(loseFat.proteinTargetG, 160); // 2.0 * 80

        // Latest body weight overrides static profile weight
        final reweighed = NutritionTargetsCalculator.calculate(
          user: baseUser,
          latestBodyWeightKg: 90,
        );
        expect(reweighed!.calorieTarget, greaterThan(muscle.calorieTarget));

        // Missing / invalid metrics degrade safely to null
        expect(
          NutritionTargetsCalculator.calculate(
            user: const User(id: 2, email: 'x@y.com'),
          ),
          isNull,
        );
        expect(
          NutritionTargetsCalculator.calculate(
            user: baseUser.copyWith(weightKg: 0),
          ),
          isNull,
        );
      },
    );

    test(
      'CustomMeal.toBackendFoodSpec stays within OpenAPI limits and scales accurately',
      () {
        final now = DateTime.utc(2026, 12, 3);
        final normalMeal = CustomMeal(
          id: 'cm_1',
          name: 'Chicken Bowl',
          calories: 550,
          proteinG: 48,
          carbsG: 56,
          fatG: 14,
          createdAt: now,
          updatedAt: now,
        );
        final normalSpec = normalMeal.toBackendFoodSpec();
        expect(normalSpec.baseQuantityG, greaterThanOrEqualTo(118.0));
        final factor = normalSpec.baseQuantityG / 100;
        expect(normalSpec.food.calories * factor, closeTo(550, 0.001));
        expect(normalSpec.food.proteinG * factor, closeTo(48, 0.001));

        final bigMeal = CustomMeal(
          id: 'cm_2',
          name: 'Bulking Mass Meal',
          calories: 1350,
          proteinG: 80,
          carbsG: 150,
          fatG: 45,
          createdAt: now,
          updatedAt: now,
        );
        final bigSpec = bigMeal.toBackendFoodSpec();
        expect(bigSpec.food.calories, lessThanOrEqualTo(900.0));
        expect(bigSpec.food.proteinG, lessThanOrEqualTo(100.0));
        expect(bigSpec.food.carbsG, lessThanOrEqualTo(100.0));
        expect(bigSpec.food.fatG, lessThanOrEqualTo(100.0));
        expect(bigSpec.baseQuantityG, inInclusiveRange(1.0, 5000.0));
        expect(
          bigSpec.food.calories * bigSpec.baseQuantityG / 100.0,
          closeTo(1350.0, 0.5),
        );
        expect(
          bigSpec.food.carbsG * bigSpec.baseQuantityG / 100.0,
          closeTo(150.0, 0.5),
        );
      },
    );

    test(
      'LocalCustomMealRepository persists, updates, scopes, and deletes meals',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = await SharedPreferences.getInstance();
        final repo = LocalCustomMealRepository(prefs: prefs);
        final t1 = DateTime.utc(2026, 12, 3, 10);
        final m1 = CustomMeal(
          id: 'cm_1',
          name: 'Oats & Whey',
          calories: 480,
          proteinG: 36,
          carbsG: 58,
          fatG: 10,
          createdAt: t1,
          updatedAt: t1,
        );

        await repo.saveMeal(m1, userScope: 'user1@test.app');
        final loaded = await repo.listMeals(userScope: 'user1@test.app');
        expect(loaded.length, 1);
        expect(loaded.first.name, 'Oats & Whey');
        expect(await repo.listMeals(userScope: 'other@test.app'), isEmpty);

        await repo.deleteMeal('cm_1', userScope: 'user1@test.app');
        expect(await repo.listMeals(userScope: 'user1@test.app'), isEmpty);
      },
    );
  });

  testWidgets(
    'Home Dashboard updates reactively on meal log/delete, workout completion/delete, and profile/goal changes',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
        'iron_coach_display_name': 'Nour',
      });
      final prefs = await SharedPreferences.getInstance();
      final server = _MutableFakeServer(
        initialGoal: 'build_muscle',
        initialWeightKg: 80.0,
      );

      await _pumpApp(tester, server: server, prefs: prefs);

      // 1. Verify initial Home targets & zero consumed/workouts
      await _scrollHomeTo(tester, find.text("Today's Nutrition"));
      expect(find.text('No meals logged today yet'), findsOneWidget);
      expect(find.text('Target: 3014 kcal'), findsOneWidget);
      expect(find.text('3014 kcal left'), findsNothing);

      await _scrollHomeTo(tester, find.text('Goal Progress'));
      expect(find.text('0 / 3'), findsOneWidget);
      expect(find.text('80 kg'), findsOneWidget);

      // 2. Log a meal -> Home updates consumed, remaining, macros, and Goal Progress immediately
      await tester.tap(findNavTab('Nutrition'));
      await pumpApp(tester);
      await tester.tap(find.text('Log Meal').first);
      await pumpApp(tester);
      await tester.tap(find.text('Choose a food from search or frequent list'));
      await pumpApp(tester);
      await tester.tap(find.text('Chicken breast, cooked'));
      await pumpApp(tester);
      await tester.enterText(find.byType(TextFormField).first, '200');
      await tester.tap(find.text('Save Meal'));
      await pumpApp(tester);

      await tester.tap(findNavTab('Home'));
      await pumpApp(tester);
      // Home retains the scroll offset of Goal Progress below nutrition.
      await _scrollHomeTo(tester, find.text("Today's Nutrition"), delta: -240);
      // 200g chicken breast = 330 kcal, 62g P
      expect(find.text('330 kcal'), findsOneWidget);
      expect(find.text('2684 kcal left'), findsOneWidget);
      expect(find.text('62 g'), findsOneWidget);

      // 3. Delete the logged meal and verify the empty state with its target.
      await tester.tap(findNavTab('Nutrition'));
      await pumpApp(tester);
      final deleteMealBtn = find.byTooltip('Delete meal');
      await tester.ensureVisible(deleteMealBtn);
      await pumpApp(tester);
      await tester.tap(deleteMealBtn);
      await pumpApp(tester);
      await tester.tap(find.text('Delete'));
      await pumpApp(tester);

      await tester.tap(findNavTab('Home'));
      await pumpApp(tester);
      await _scrollHomeTo(tester, find.text("Today's Nutrition"));
      expect(find.text('No meals logged today yet'), findsOneWidget);
      expect(find.text('3014 kcal left'), findsNothing);

      // 4. Complete a workout -> TodayPlanCard shows Completed Today, Activity & Goal Progress update
      await tester.tap(findNavTab('Workouts'));
      await pumpApp(tester);
      await tester.tap(find.text('Log Workout').first);
      await pumpApp(tester);
      await tester.ensureVisible(find.text('Add Exercise'));
      await tester.tap(find.text('Add Exercise'));
      await pumpApp(tester);
      await tester.tap(find.text('Barbell Bench Press - Medium Grip'));
      await pumpApp(tester);

      final weight = find.byKey(const ValueKey<String>('weight_10_0'));
      final reps = find.byKey(const ValueKey<String>('reps_10_0'));
      await tester.ensureVisible(weight);
      await tester.enterText(weight, '80');
      await tester.enterText(reps, '8');
      await tester.tap(find.text('Save Workout'));
      await pumpApp(tester);
      expect(find.text('Workout Completed!'), findsOneWidget);
      final done = find.byKey(
        const ValueKey<String>('workout_summary_awesome_btn'),
      );
      await tester.ensureVisible(done);
      await tester.tap(done);
      await pumpApp(tester);

      await tester.tap(findNavTab('Home'));
      await pumpApp(tester);
      await _scrollHomeTo(tester, find.text('Completed Today'), delta: -240);
      expect(find.text('Completed Today'), findsOneWidget);

      await _scrollHomeTo(tester, find.text('Goal Progress'));
      expect(find.text('1 / 3'), findsOneWidget);

      await _scrollHomeTo(tester, find.text('Last 7 Days Activity'));
      expect(find.text('1/7'), findsOneWidget);
      expect(find.text('640 kg'), findsOneWidget);

      // Delete workout -> Completed Today & counts revert immediately
      await tester.tap(findNavTab('Workouts'));
      await pumpApp(tester);
      await tester.tap(find.text('History').hitTestable());
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Delete workout'));
      await pumpApp(tester);
      await tester.tap(find.text('Delete'));
      await pumpApp(tester);

      await tester.tap(findNavTab('Home'));
      await pumpApp(tester);
      await _scrollHomeTo(tester, find.textContaining('Today:'), delta: -240);
      expect(find.text('Completed Today'), findsNothing);
      await _scrollHomeTo(tester, find.text('Goal Progress'));
      expect(find.text('0 / 3'), findsOneWidget);

      // 5. Change Goal & Weight in Profile -> Home recalculates calorie target & goal chip immediately
      await tester.scrollUntilVisible(
        find.byTooltip('Profile'),
        -240,
        scrollable: find
            .descendant(
              of: find.byType(HomeScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Profile'));
      await pumpApp(tester);

      await tester.ensureVisible(find.text('Lose Fat'));
      await tester.tap(find.text('Lose Fat'));
      await pumpApp(tester);
      final weightField = find.widgetWithText(TextFormField, 'Weight (kg)');
      await tester.ensureVisible(weightField);
      await tester.enterText(weightField, '75');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await pumpApp(tester);
      expect(server.user['goal'], 'lose_fat');
      expect(server.user['weight_kg'], 75.0);

      await tester.pageBack();
      await pumpApp(tester);

      // Header badge reflects Lose Fat
      expect(find.text('Lose Fat'), findsWidgets);
      await _scrollHomeTo(tester, find.text("Today's Nutrition"));
      // Weight 75 kg, Height 178, Age 26: BMR = 750 + 1112.5 - 130 = 1732.5 -> 1733
      // Maint = (1733 * 1.55).round() = 2686; Lose Fat offset -400 = 2286 kcal
      expect(find.text('Target: 2286 kcal'), findsOneWidget);
      expect(find.text('No meals logged today yet'), findsOneWidget);
      expect(find.text('2286 kcal left'), findsNothing);
      await _scrollHomeTo(tester, find.text('Goal Progress'));
      expect(find.text('75 kg'), findsOneWidget);
    },
  );

  testWidgets(
    'Custom meals: validation, create, persist across restart, log to diary, edit without altering history, delete, and RTL Arabic',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
        'iron_coach_display_name': 'Nour',
      });
      final prefs = await SharedPreferences.getInstance();
      final server = _MutableFakeServer();

      await _pumpApp(tester, server: server, prefs: prefs);

      // Go to Nutrition -> scroll to Custom Meals -> Create Meal
      await tester.tap(findNavTab('Nutrition'));
      await pumpApp(tester);

      final createBtn = find.byKey(
        const ValueKey<String>('create_custom_meal_btn'),
      );
      await _scrollNutritionTo(tester, createBtn);
      await tester.tap(createBtn);
      await pumpApp(tester);

      // 1. Validation checks: empty submission -> errors shown
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_meal_submit_btn')),
      );
      await pumpApp(tester);
      expect(find.text('Please enter a meal name.'), findsOneWidget);

      // All zeros -> cross-field validation error
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_name_field')),
        'Zero Meal',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_calories_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_protein_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_carbs_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_fat_field')),
        '0',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_meal_submit_btn')),
      );
      await pumpApp(tester);
      expect(
        find.text('Enter at least one non-zero calorie or macro value.'),
        findsOneWidget,
      );

      // 2. Valid create & save
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_name_field')),
        'Post-Workout Chicken Rice',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_calories_field')),
        '620',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_protein_field')),
        '52',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_carbs_field')),
        '70',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_fat_field')),
        '14',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_meal_submit_btn')),
      );
      await pumpApp(tester);

      expect(find.text('Custom meal saved'), findsOneWidget);
      expect(find.text('Post-Workout Chicken Rice'), findsOneWidget);
      expect(find.text('620 kcal'), findsOneWidget);

      // 3. Simulate full app restart with same SharedPreferences -> custom meal persists!
      await _pumpApp(tester, server: server, prefs: prefs);
      await tester.tap(findNavTab('Nutrition'));
      await pumpApp(tester);
      await _scrollNutritionTo(tester, find.text('Post-Workout Chicken Rice'));
      expect(find.text('Post-Workout Chicken Rice'), findsOneWidget);

      // 4. Tap card to View details -> tap Log to Daily Diary
      await tester.tap(find.text('Post-Workout Chicken Rice'));
      await pumpApp(tester);
      expect(find.text('Custom Meal Details'), findsOneWidget);
      await tester.tap(find.text('Log to Daily Diary'));
      await pumpApp(tester);

      await tester.tap(find.text('Lunch'));
      await pumpApp(tester);
      await tester.tap(
        find.byKey(const ValueKey<String>('confirm_log_custom_meal_btn')),
      );
      await pumpApp(tester);

      expect(find.text('Custom meal logged to diary'), findsOneWidget);
      // Let SnackBar auto-dismiss so it doesn't obscure subsequent bottom sheet actions.
      await tester.pump(const Duration(seconds: 5));
      await pumpApp(tester);
      // Daily summary reflects 620 kcal
      await _scrollNutritionTo(tester, find.text('620'), delta: -240);
      expect(find.text('620'), findsOneWidget);
      expect(find.text('Lunch'), findsOneWidget);

      // Home Dashboard updates immediately too
      await tester.tap(findNavTab('Home'));
      await pumpApp(tester);
      await _scrollHomeTo(tester, find.text("Today's Nutrition"));
      expect(find.text('620 kcal'), findsOneWidget);

      // 5. Edit saved custom meal -> historical diary entry stays 620 kcal!
      await tester.tap(findNavTab('Nutrition'));
      await pumpApp(tester);
      final editFinder = find.byTooltip('Edit');
      await _scrollNutritionTo(tester, editFinder);
      await tester.tap(editFinder.first);
      await pumpApp(tester);

      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_name_field')),
        'Post-Workout Chicken Rice v2',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_calories_field')),
        '750',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_meal_submit_btn')),
      );
      await pumpApp(tester);
      expect(find.text('Custom meal updated'), findsOneWidget);
      expect(find.text('Post-Workout Chicken Rice v2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await pumpApp(tester);

      // Historical diary entry MUST still be 'Post-Workout Chicken Rice' at 620 kcal
      await _scrollNutritionTo(
        tester,
        find.text('Post-Workout Chicken Rice'),
        delta: -240,
      );
      expect(find.text('Post-Workout Chicken Rice'), findsOneWidget);
      expect(find.text('620'), findsOneWidget);

      // Log edited meal as Dinner -> total becomes 620 + 750 = 1370 kcal
      final logFinder = find.text('Log');
      await _scrollNutritionTo(tester, logFinder);
      await tester.tap(logFinder.first);
      await pumpApp(tester);
      await tester.tap(find.text('Dinner'));
      await pumpApp(tester);
      await tester.tap(
        find.byKey(const ValueKey<String>('confirm_log_custom_meal_btn')),
      );
      await pumpApp(tester);
      await _scrollNutritionTo(tester, find.text('1370'), delta: -240);
      expect(find.text('1370'), findsOneWidget);

      // 6. Delete saved custom meal -> removed from saved list, diary entries remain intact!
      final deleteCustomFinder = find.byTooltip('Delete');
      await _scrollNutritionTo(tester, deleteCustomFinder);
      await tester.tap(deleteCustomFinder.first);
      await pumpApp(tester);
      expect(find.text('Delete Custom Meal?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await pumpApp(tester);
      expect(find.text('Custom meal deleted'), findsOneWidget);
      expect(find.text('No saved custom meals yet'), findsOneWidget);
      // Diary total still 1370 kcal
      await _scrollNutritionTo(tester, find.text('1370'), delta: -240);
      expect(find.text('1370'), findsOneWidget);

      // Restart again to verify deletion persisted and Arabic RTL renders cleanly
      await prefs.setString('iron_coach_locale', 'ar');
      await _pumpApp(tester, server: server, prefs: prefs);
      await _scrollHomeTo(tester, find.text('تغذية اليوم'));
      expect(find.text('1370 سعرة'), findsOneWidget);
      await _scrollHomeTo(tester, find.text('التقدم نحو الهدف'));
      expect(find.text('التقدم نحو الهدف'), findsOneWidget);

      await tester.tap(findNavTab('التغذية'));
      await pumpApp(tester);
      await _scrollNutritionTo(tester, find.text('الوجبات المخصصة'));
      expect(find.text('الوجبات المخصصة'), findsOneWidget);
      expect(find.text('لا توجد وجبات مخصصة محفوظة'), findsOneWidget);
    },
  );

  testWidgets(
    'Custom meal logging prevents duplicate submits while request is in flight',
    (WidgetTester tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues(<String, Object>{
        'iron_coach_locale': 'en',
        'iron_coach_display_name': 'Nour',
      });
      final prefs = await SharedPreferences.getInstance();
      final baseServer = _MutableFakeServer();
      var postMealCount = 0;

      final storage = InMemoryTokenStorage('tok_dup');
      final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
      dio.httpClientAdapter = _FakeAdapter((options) async {
        if (options.path == '/meals' && options.method == 'POST') {
          postMealCount++;
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
        return baseServer.handle(options);
      });
      final client = ApiClient(tokenStorage: storage, dio: dio);

      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;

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

      await tester.tap(findNavTab('Nutrition'));
      await pumpApp(tester);
      await _scrollNutritionTo(
        tester,
        find.byKey(const ValueKey<String>('create_custom_meal_btn')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('create_custom_meal_btn')),
      );
      await pumpApp(tester);

      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_name_field')),
        'Quick Shake',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_calories_field')),
        '300',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_protein_field')),
        '30',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_carbs_field')),
        '25',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('custom_meal_fat_field')),
        '6',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('custom_meal_submit_btn')),
      );
      await pumpApp(tester);
      await tester.pump(const Duration(seconds: 5));
      await pumpApp(tester);

      await _scrollNutritionTo(tester, find.text('Log'));
      await tester.tap(find.text('Log').first);
      await pumpApp(tester);

      final submitLogBtn = find.byKey(
        const ValueKey<String>('confirm_log_custom_meal_btn'),
      );
      await tester.tap(submitLogBtn);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.tap(submitLogBtn, warnIfMissed: false);
      await pumpApp(tester);

      expect(postMealCount, 1);
      expect(find.text('Custom meal logged to diary'), findsOneWidget);
    },
  );
}
