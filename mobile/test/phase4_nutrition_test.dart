import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/config/api_config.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/features/nutrition/application/nutrition_providers.dart';
import 'package:iron_coach/main.dart';
import 'package:iron_coach/data/models/user.dart';
import 'package:iron_coach/features/auth/application/auth_provider.dart';
import 'package:iron_coach/features/nutrition/presentation/nutrition_screen.dart';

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

Map<String, dynamic> _authUserJson() => <String, dynamic>{
      'id': 1,
      'email': 'athlete@ironcoach.app',
      'weight_kg': 80.0,
      'height_cm': 178.0,
      'age': 26,
      'goal': 'build_muscle',
    };

List<Map<String, dynamic>> _sampleFoods() => <Map<String, dynamic>>[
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
      <String, dynamic>{
        'id': 2,
        'name': 'Oats, rolled',
        'name_ar': null,
        'calories': 389.0,
        'protein_g': 16.9,
        'carbs_g': 66.3,
        'fat_g': 6.9,
        'source': 'usda_sr_legacy',
      },
      <String, dynamic>{
        'id': 3,
        'name': 'Homemade Kabsa Chicken',
        'name_ar': 'كبسة دجاج منزلية',
        'calories': 195.0,
        'protein_g': 14.0,
        'carbs_g': 22.0,
        'fat_g': 5.5,
        'source': 'user',
      },
    ];

Map<String, dynamic> _emptyDayMealsJson(String date) => <String, dynamic>{
      'date': date,
      'totals': <String, dynamic>{
        'calories': 0.0,
        'protein_g': 0.0,
        'carbs_g': 0.0,
        'fat_g': 0.0,
      },
      'entries': <dynamic>[],
    };

Future<void> _pumpAuthenticatedApp(
  WidgetTester tester, {
  required _FakeAdapter adapter,
  String locale = 'en',
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'iron_coach_locale': locale,
    'iron_coach_display_name': 'Nour',
  });
  final prefs = await SharedPreferences.getInstance();
  final storage = InMemoryTokenStorage('tok_phase4');
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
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
}

class _AuthenticatedNutritionUser extends AuthNotifier {
  @override
  AuthState build() => AuthState(
    status: AuthStatus.authenticated,
    user: User.fromJson(_authUserJson()),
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
      'Food search, mine filter, detail view, and AR/EN name display work accurately',
      (WidgetTester tester) async {
    final foods = _sampleFoods();
    final todayIso = formatIsoDate(DateTime.now());

    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson(todayIso));
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/stats/nutrition') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/foods' && options.method == 'GET') {
        final q = (options.queryParameters['q'] as String?)?.toLowerCase();
        final mine = options.queryParameters['mine'] == true;
        final filtered = foods.where((f) {
          if (mine && f['source'] != 'user') return false;
          if (q != null && q.isNotEmpty) {
            final en = (f['name'] as String).toLowerCase();
            final ar = (f['name_ar'] as String?)?.toLowerCase() ?? '';
            return en.contains(q) || ar.contains(q);
          }
          return true;
        }).toList();
        return _json(filtered);
      }
      if (options.path == '/foods/1' && options.method == 'GET') {
        return _json(foods.first);
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    // 1. Test English mode search, filter, and detail navigation
    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

    await tester.tap(find.text('Nutrition').last);
    await pumpApp(tester);

    // Open Food Explorer
    await tester.tap(find.byTooltip('Browse Foods'));
    await pumpApp(tester);

    expect(find.text('Food Explorer'), findsOneWidget);
    expect(find.text('Chicken breast, cooked'), findsOneWidget);
    expect(find.text('Oats, rolled'), findsOneWidget);
    expect(find.text('Homemade Kabsa Chicken'), findsOneWidget);

    // Verify limit=30 & offset=0 contract
    final initialFoodsCall = adapter.calls.lastWhere((c) => c.path == '/foods');
    expect(initialFoodsCall.queryParameters['limit'], 30);
    expect(initialFoodsCall.queryParameters['offset'], 0);

    // Toggle "My Foods" (mine=true)
    await tester.tap(find.text('My Foods'));
    await pumpApp(tester);
    expect(find.text('Homemade Kabsa Chicken'), findsOneWidget);
    expect(find.text('Chicken breast, cooked'), findsNothing);

    final mineCall = adapter.calls.lastWhere((c) => c.path == '/foods');
    expect(mineCall.queryParameters['mine'], isTrue);

    // Switch back to Frequent & All and search 'Chicken'
    await tester.tap(find.text('Frequent & All'));
    await pumpApp(tester);

    await tester.enterText(find.byType(TextField).first, 'Chicken');
    await tester.pump(const Duration(milliseconds: 400));
    await pumpApp(tester);
    expect(find.text('Chicken breast, cooked'), findsOneWidget);
    expect(find.text('Oats, rolled'), findsNothing);

    // Open Food Detail (/nutrition/foods/1)
    await tester.tap(find.text('Chicken breast, cooked'));
    await pumpApp(tester);

    expect(find.text('Food Details'), findsOneWidget);
    expect(find.text('Nutrition per 100 g'), findsOneWidget);
    expect(find.text('USDA Foundation'), findsOneWidget);
    expect(find.text('Log Meal with This Food'), findsOneWidget);

    // 2. Test Arabic RTL mode nameAr display and fallback to name when nameAr is null
    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'ar');

    await tester.tap(find.text('التغذية').last);
    await pumpApp(tester);
    await tester.tap(find.byTooltip('تصفح الأطعمة'));
    await pumpApp(tester);

    // Food with name_ar displays Arabic name; food with null name_ar falls back to English name
    expect(find.text('صدر دجاج مطبوخ'), findsOneWidget);
    expect(find.text('Chicken breast, cooked'), findsNothing);
    expect(find.text('كبسة دجاج منزلية'), findsOneWidget);
    expect(find.text('Oats, rolled'), findsOneWidget);

    await tester.tap(find.text('صدر دجاج مطبوخ'));
    await pumpApp(tester);
    expect(find.text('صدر دجاج مطبوخ'), findsOneWidget);
    expect(find.text('Chicken breast, cooked'), findsNothing);
    expect(find.text('الزراعة الأمريكية · أساسي'), findsOneWidget);
  });

  testWidgets(
      'Meal logging validates quantity, displays backend-scaled nutrition without re-scaling, and updates 7-day chart & home',
      (WidgetTester tester) async {
    final foods = _sampleFoods();
    final todayIso = formatIsoDate(DateTime.now());
    final loggedEntries = <Map<String, dynamic>>[];

    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/foods' && options.method == 'GET') {
        return _json(foods);
      }
      if (options.path == '/meals' && options.method == 'GET') {
        final totalCal = loggedEntries.fold<double>(
          0,
          (sum, e) => sum + ((e['nutrition'] as Map)['calories'] as num).toDouble(),
        );
        final totalP = loggedEntries.fold<double>(
          0,
          (sum, e) => sum + ((e['nutrition'] as Map)['protein_g'] as num).toDouble(),
        );
        final totalC = loggedEntries.fold<double>(
          0,
          (sum, e) => sum + ((e['nutrition'] as Map)['carbs_g'] as num).toDouble(),
        );
        final totalF = loggedEntries.fold<double>(
          0,
          (sum, e) => sum + ((e['nutrition'] as Map)['fat_g'] as num).toDouble(),
        );
        return _json(<String, dynamic>{
          'date': options.queryParameters['date'] ?? todayIso,
          'totals': <String, dynamic>{
            'calories': totalCal,
            'protein_g': totalP,
            'carbs_g': totalC,
            'fat_g': totalF,
          },
          'entries': loggedEntries,
        });
      }
      if (options.path == '/stats/nutrition') {
        if (loggedEntries.isEmpty) return _json(<dynamic>[]);
        // Only 1 day returned out of 7; chart must handle missing 6 days cleanly.
        return _json(<Map<String, dynamic>>[
          <String, dynamic>{
            'date': todayIso,
            'calories': 412.0,
            'protein_g': 77.5,
            'carbs_g': 5.0,
            'fat_g': 9.0,
            'meals': 1,
          },
        ]);
      }
      if (options.path == '/meals' && options.method == 'POST') {
        final body = options.data as Map<String, dynamic>;
        expect(body['food_id'], 1);
        expect(body['quantity_g'], 200.0);
        expect(body['meal_type'], 'lunch');
        expect(body['date'], todayIso);

        // Intentionally use backend values (412 kcal, 77.5g P) distinct from
        // food.calories * 2 (330 kcal, 62g P) to verify Flutter never re-scales.
        final created = <String, dynamic>{
          'id': 91,
          'date': todayIso,
          'meal_type': 'lunch',
          'quantity_g': 200.0,
          'food': foods.first,
          'nutrition': <String, dynamic>{
            'calories': 412.0,
            'protein_g': 77.5,
            'carbs_g': 5.0,
            'fat_g': 9.0,
          },
        };
        loggedEntries.add(created);
        return _json(created, statusCode: 201);
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

    await tester.tap(find.text('Nutrition').last);
    await pumpApp(tester);

    // Empty state shown initially
    expect(find.text('No meals logged for this date'), findsOneWidget);
    expect(
      find.text('Log meals to see your 7-day nutrition overview here.'),
      findsOneWidget,
    );

    // Open Log Meal screen via header CTA
    await tester.tap(find.text('Log Meal').first);
    await pumpApp(tester);

    // Submitting without selecting food shows localized error
    await tester.tap(find.text('Save Meal'));
    await pumpApp(tester);
    expect(find.text('Please select a food before saving.'), findsOneWidget);

    // Pick food from FoodPickerSheet
    await tester.tap(find.text('Choose a food from search or frequent list'));
    await pumpApp(tester);
    expect(find.text('Select Food'), findsOneWidget);
    await tester.tap(find.text('Chicken breast, cooked'));
    await pumpApp(tester);

    // Validate quantity > 0 and <= 5000
    await tester.enterText(find.byType(TextFormField).first, '6000');
    await tester.tap(find.text('Save Meal'));
    await pumpApp(tester);
    expect(
      find.text('Enter a valid quantity between 0.1 and 5000 g.'),
      findsOneWidget,
    );

    // Enter valid 200g, select Lunch, and submit
    await tester.enterText(find.byType(TextFormField).first, '200');
    await tester.tap(find.text('Lunch'));
    await pumpApp(tester);
    await tester.tap(find.text('Save Meal'));
    await pumpApp(tester);

    expect(find.text('Meal logged successfully'), findsOneWidget);

    // Hub now shows exact backend-scaled values (412 kcal, 77.5 g P) and BarChart
    expect(find.text('412'), findsOneWidget);
    expect(find.text('412 kcal'), findsOneWidget);
    expect(find.text('77.5 g'), findsWidgets);
    expect(find.text('330 kcal'), findsNothing);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);

    // Home dashboard was invalidated and shows refreshed today's calories
    await tester.tap(find.text('Home').last);
    await pumpApp(tester);
    await scrollHomeTo(tester, find.text("Today's Nutrition"));
    expect(find.text('412 kcal'), findsOneWidget);
    expect(find.text('1 meal logged today'), findsOneWidget);
  });

  testWidgets(
      'Date navigation, meal deletion, and error/retry states work cleanly',
      (WidgetTester tester) async {
    final foods = _sampleFoods();
    final today = DateTime.now();
    final todayIso = formatIsoDate(today);
    final yesterdayIso = formatIsoDate(today.subtract(const Duration(days: 1)));

    var failMealsOnce = true;
    final todayEntries = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 42,
        'date': todayIso,
        'meal_type': 'breakfast',
        'quantity_g': 100.0,
        'food': foods[1],
        'nutrition': <String, dynamic>{
          'calories': 389.0,
          'protein_g': 16.9,
          'carbs_g': 66.3,
          'fat_g': 6.9,
        },
      },
    ];

    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/stats/nutrition') return _json(<dynamic>[]);
      if (options.path == '/meals' && options.method == 'GET') {
        final reqDate = options.queryParameters['date'] as String?;
        if (reqDate == todayIso && failMealsOnce) {
          failMealsOnce = false;
          return _json(
            <String, dynamic>{'detail': 'Database temporarily busy'},
            statusCode: 500,
          );
        }
        if (reqDate == yesterdayIso) {
          return _json(_emptyDayMealsJson(yesterdayIso));
        }
        final totalCal = todayEntries.isEmpty ? 0.0 : 389.0;
        final totalP = todayEntries.isEmpty ? 0.0 : 16.9;
        final totalC = todayEntries.isEmpty ? 0.0 : 66.3;
        final totalF = todayEntries.isEmpty ? 0.0 : 6.9;
        return _json(<String, dynamic>{
          'date': todayIso,
          'totals': <String, dynamic>{
            'calories': totalCal,
            'protein_g': totalP,
            'carbs_g': totalC,
            'fat_g': totalF,
          },
          'entries': todayEntries,
        });
      }
      if (options.path == '/meals/42' && options.method == 'DELETE') {
        todayEntries.clear();
        return ResponseBody.fromString('', 204);
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

    await tester.tap(find.text('Nutrition').last);
    await pumpApp(tester);

    // First load failed -> error banner + Retry recovers
    expect(find.text('Database temporarily busy'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await pumpApp(tester);

    expect(find.text('Oats, rolled'), findsOneWidget);
    expect(find.text('389 kcal'), findsOneWidget);
    expect(find.text('Breakfast'), findsOneWidget);

    // Navigate to previous day -> fetches yesterday's date and shows empty state
    await tester.tap(find.byTooltip('Previous day'));
    await pumpApp(tester);
    expect(find.text(yesterdayIso), findsOneWidget);
    expect(find.text('No meals logged for this date'), findsOneWidget);

    // Navigate back to today
    await tester.tap(find.byTooltip('Next day'));
    await pumpApp(tester);
    expect(find.text('Oats, rolled'), findsOneWidget);

    // Delete meal with confirmation
    final deleteFinder = find.byTooltip('Delete meal');
    await tester.ensureVisible(deleteFinder);
    await pumpApp(tester);
    await tester.tap(deleteFinder);
    await pumpApp(tester);
    expect(find.text('Delete Meal?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await pumpApp(tester);

    expect(find.text('Meal deleted'), findsOneWidget);
    expect(find.text('No meals logged for this date'), findsOneWidget);
    expect(
      adapter.calls.any((c) => c.path == '/meals/42' && c.method == 'DELETE'),
      isTrue,
    );
  });

  testWidgets('Water card retries, logs, removes, edits goal and browses days', (
    tester,
  ) async {
    final today = DateTime.now();
    final todayIso = formatIsoDate(today);
    final yesterdayIso = formatIsoDate(
      DateTime(today.year, today.month, today.day - 1),
    );
    final entries = <Map<String, dynamic>>[];
    var goal = 2000;
    var failNextWaterRead = true;
    final adapter = _FakeAdapter((options) async {
      final date = options.queryParameters['date'] as String?;
      switch ((options.method, options.path)) {
        case ('GET', '/auth/me'):
          return _json(_authUserJson());
        case ('GET', '/meals'):
          return _json(_emptyDayMealsJson(date ?? todayIso));
        case ('GET', '/water'):
          if (failNextWaterRead) {
            failNextWaterRead = false;
            return _json({'detail': 'Water unavailable'}, statusCode: 500);
          }
          final dayEntries = entries.where((entry) => entry['date'] == date);
          return _json({
            'date': date,
            'goal_ml': goal,
            'total_ml': dayEntries.fold<int>(
              0, (total, entry) => total + (entry['amount_ml'] as int),
            ),
            'entries': dayEntries.toList(),
          });
        case ('POST', '/water/entries'):
          final entry = {'id': 42, ...options.data as Map<String, dynamic>};
          entries.add(entry);
          return _json(entry, statusCode: 201);
        case ('DELETE', '/water/entries/42'):
          entries.clear();
          return ResponseBody.fromString('', 204);
        case ('PATCH', '/water/goal'):
          goal = options.data['goal_ml'] as int;
          return _json({'goal_ml': goal});
        default:
          return _json(<dynamic>[]);
      }
    });

    SharedPreferences.setMockInitialValues({'iron_coach_locale': 'en'});
    final prefs = await SharedPreferences.getInstance();
    final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
    dio.httpClientAdapter = adapter;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_AuthenticatedNutritionUser.new),
          sharedPreferencesProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(
            ApiClient(tokenStorage: InMemoryTokenStorage('tok_water'), dio: dio),
          ),
        ],
        child: const MaterialApp(home: NutritionScreen()),
      ),
    );
    await pumpApp(tester);
    expect(find.text('Water unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry water log'));
    await pumpApp(tester);
    expect(find.text('0 of 2000 mL'), findsOneWidget);

    await tester.tap(find.text('Add glass (250 mL)'));
    await pumpApp(tester);
    expect(entries.single, {'id': 42, 'date': todayIso, 'amount_ml': 250});
    expect(find.text('250 of 2000 mL'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous day'));
    await pumpApp(tester);
    expect(find.text(yesterdayIso), findsOneWidget);
    expect(find.text('0 of 2000 mL'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit water goal'));
    await pumpApp(tester);
    await tester.enterText(find.byType(TextFormField), '0');
    await tester.tap(find.text('Save'));
    await pumpApp(tester);
    expect(find.text('Enter a whole number from 250 to 10000 mL.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '2300');
    await tester.tap(find.text('Save'));
    await pumpApp(tester);
    expect(find.text('0 of 2300 mL'), findsOneWidget);

    await tester.tap(find.byTooltip('Next day'));
    await pumpApp(tester);
    expect(find.text('250 of 2300 mL'), findsOneWidget);
    await tester.tap(find.text('Remove last glass'));
    await pumpApp(tester);
    expect(entries, isEmpty);
    expect(find.text('0 of 2300 mL'), findsOneWidget);
  });
}
