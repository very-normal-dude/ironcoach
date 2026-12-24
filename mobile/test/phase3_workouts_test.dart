import 'dart:async';
import 'dart:convert';
import 'dart:io';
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
import 'package:iron_coach/core/widgets/iron_loader.dart';
import 'package:iron_coach/data/models/training_plan.dart';
import 'package:iron_coach/data/models/user.dart';
import 'package:iron_coach/data/repositories/local_active_workout_repository.dart';
import 'package:iron_coach/features/auth/application/auth_provider.dart';
import 'package:iron_coach/features/workouts/application/active_workout_provider.dart';
import 'package:iron_coach/features/workouts/presentation/log_workout_screen.dart';
import 'package:iron_coach/features/workouts/presentation/workout_summary_screen.dart';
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

Map<String, dynamic> _authUserJson() => <String, dynamic>{
      'id': 1,
      'email': 'lifter@ironcoach.app',
      'weight_kg': 80.0,
      'height_cm': 178.0,
      'age': 26,
      'goal': 'build_muscle',
    };

Map<String, dynamic> _emptyDayMealsJson() => <String, dynamic>{
      'date': '2026-12-01',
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
      <String, dynamic>{
        'id': 20,
        'name': 'Wide-Grip Lat Pulldown',
        'muscle_group': 'lats',
        'equipment': 'cable',
        'level': 'beginner',
        'category': 'strength',
        'thumbnail_url': null,
      },
      <String, dynamic>{
        'id': 30,
        'name': 'Dumbbell Flyes',
        'muscle_group': 'chest',
        'equipment': 'dumbbell',
        'level': 'beginner',
        'category': 'strength',
        'thumbnail_url': null,
      },
    ];

class _StarterTestAuth extends AuthNotifier {
  @override
  AuthState build() => AuthState(
    status: AuthStatus.authenticated,
    user: User.fromJson(_authUserJson()),
    displayName: 'Nour',
  );
}

Future<void> _pumpAuthenticatedApp(
  WidgetTester tester, {
  required _FakeAdapter adapter,
  String locale = 'en',
  bool stubAuth = false,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'iron_coach_locale': locale,
    'iron_coach_display_name': 'Nour',
  });
  final prefs = await SharedPreferences.getInstance();
  final storage = InMemoryTokenStorage('tok_phase3');
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
  dio.httpClientAdapter = adapter;
  final client = ApiClient(tokenStorage: storage, dio: dio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (stubAuth) authProvider.overrideWith(_StarterTestAuth.new),
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(storage),
        apiClientProvider.overrideWithValue(client),
      ],
      child: const IronCoachApp(),
    ),
  );
  if (stubAuth) {
    await _pumpStarterFlow(tester);
  } else {
    await pumpApp(tester);
  }
}

// Home has a continuously animated coach card.
Future<void> _pumpStarterFlow(WidgetTester tester) async {
  for (var frame = 0; frame < 5; frame++) {
    await tester.pump(const Duration(milliseconds: 350));
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    ApiConfig.setBaseUrlOverride(null);
  });

  test('Every starter exercise maps to a unique seeded catalog entry', () {
    final catalog = jsonDecode(
      File('../backend/data/free_exercise_db.json').readAsStringSync(),
    ) as List<dynamic>;
    for (final template in StarterWorkoutTemplates.all) {
      final names = <String>{};
      expect(template.exercises, isNotEmpty, reason: template.id);
      for (final spec in template.exercises) {
        expect(names.add(spec.fallbackName), isTrue, reason: template.id);
        expect(
          catalog.where((row) => row['name'] == spec.fallbackName),
          hasLength(1),
          reason: '${template.id}: ${spec.fallbackName}',
        );
      }
    }
  });

  testWidgets('Home opens Push Day with its prescribed exercises and sets', (
    tester,
  ) async {
    final catalog = <Map<String, dynamic>>[
      ..._sampleExercises(),
      {
        'id': 31,
        'name': 'Dumbbell Shoulder Press',
        'muscle_group': 'shoulders',
        'equipment': 'dumbbell',
      },
      {
        'id': 32,
        'name': 'Incline Dumbbell Press',
        'muscle_group': 'chest',
        'equipment': 'dumbbell',
      },
      {
        'id': 33,
        'name': 'Triceps Pushdown',
        'muscle_group': 'triceps',
        'equipment': 'cable',
      },
    ];
    final catalogResponse = Completer<void>();
    var catalogStatus = 503;
    var includeAllExercises = false;
    final adapter = _FakeAdapter((options) async {
      switch (options.path) {
        case '/auth/me':
          return _json(_authUserJson());
        case '/meals':
          return _json(_emptyDayMealsJson());
        case '/exercises':
          await catalogResponse.future;
          if (catalogStatus != 200) {
            return _json({'detail': 'Unavailable'}, statusCode: catalogStatus);
          }
          final q = (options.queryParameters['q'] as String?)?.toLowerCase();
          return _json(
            catalog
                .where(
                  (item) =>
                      (includeAllExercises || item['id'] != 33) &&
                      (q == null ||
                          (item['name'] as String).toLowerCase().contains(q)),
                )
                .toList(),
          );
        default:
          return _json([], statusCode: 404);
      }
    });
    await tester.binding.setSurfaceSize(const Size(900, 1550));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpAuthenticatedApp(tester, adapter: adapter, stubAuth: true);
    final pushDay = find.text('Push Day');
    expect(pushDay, findsOneWidget);
    await tester.tap(pushDay);
    await _pumpStarterFlow(tester);
    await tester.tap(find.text('Start Workout').last);
    await _pumpStarterFlow(tester);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(LogWorkoutScreen)),
    );
    expect(
      find.descendant(
        of: find.byType(LogWorkoutScreen),
        matching: find.byType(IronLoader),
      ),
      findsOneWidget,
    );
    expect(container.read(activeWorkoutSessionProvider), isNull);

    catalogResponse.complete();
    await _pumpStarterFlow(tester);
    expect(
      find.text('Could not load template exercises. Please try again.'),
      findsOneWidget,
    );
    expect(container.read(activeWorkoutSessionProvider), isNull);

    catalogStatus = 200;
    await tester.tap(find.text('Retry'));
    await _pumpStarterFlow(tester);
    expect(
      find.text('Exercises missing from the library: Triceps Pushdown'),
      findsOneWidget,
    );
    expect(container.read(activeWorkoutSessionProvider), isNull);

    includeAllExercises = true;
    await tester.tap(find.text('Retry'));
    await _pumpStarterFlow(tester);

    final session = container.read(activeWorkoutSessionProvider)!;
    final specs = StarterWorkoutTemplates.byId('push')!.exercises;
    expect(session.exercises.map((block) => block.exercise.id), [
      10,
      31,
      32,
      33,
    ]);
    for (final (index, block) in session.exercises.indexed) {
      expect(block.sets, hasLength(specs[index].defaultSets));
      expect(
        block.sets.map((set) => set.plannedReps),
        everyElement(specs[index].defaultReps),
      );
    }
    final saved = container
        .read(localActiveWorkoutRepositoryProvider)
        .loadSync(userScope: _authUserJson()['email'] as String);
    expect(saved?.toJson(), session.toJson());
  });

  testWidgets('Exercise search & filter works in EN and preserves LTR names in AR',
      (WidgetTester tester) async {
    final allExercises = _sampleExercises();
    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/exercises' && options.method == 'GET') {
        final q = (options.queryParameters['q'] as String?)?.toLowerCase();
        final muscle = options.queryParameters['muscle'] as String?;
        final equipment = options.queryParameters['equipment'] as String?;
        final filtered = allExercises.where((e) {
          if (q != null && q.isNotEmpty) {
            if (!(e['name'] as String).toLowerCase().contains(q)) return false;
          }
          if (muscle != null && e['muscle_group'] != muscle) return false;
          if (equipment != null && e['equipment'] != equipment) return false;
          return true;
        }).toList();
        return _json(filtered);
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

    // Open Workouts tab -> switch to Exercises tab
    await tester.tap(findNavTab('Workouts'));
    await pumpApp(tester);
    await tester.tap(find.text('Exercises'));
    await pumpApp(tester);

    expect(find.text('Barbell Bench Press - Medium Grip'), findsOneWidget);
    expect(find.text('Wide-Grip Lat Pulldown'), findsOneWidget);

    // Filter by muscle: Chest
    await tester.tap(find.text('Chest').first);
    await pumpApp(tester);
    expect(find.text('Barbell Bench Press - Medium Grip'), findsOneWidget);
    expect(find.text('Dumbbell Flyes'), findsOneWidget);
    expect(find.text('Wide-Grip Lat Pulldown'), findsNothing);

    // Filter by equipment: Barbell
    await tester.tap(find.text('Barbell').first);
    await pumpApp(tester);
    expect(find.text('Barbell Bench Press - Medium Grip'), findsOneWidget);
    expect(find.text('Dumbbell Flyes'), findsNothing);

    // Search debounced query
    await tester.tap(find.text('All Muscles'));
    await tester.tap(find.text('All Equipment'));
    await pumpApp(tester);

    await tester.enterText(find.byType(TextField).first, 'Lat');
    await tester.pump(const Duration(milliseconds: 400));
    await pumpApp(tester);

    expect(find.text('Wide-Grip Lat Pulldown'), findsOneWidget);
    expect(find.text('Barbell Bench Press - Medium Grip'), findsNothing);

    final searchCall = adapter.calls.lastWhere((c) => c.path == '/exercises');
    expect(searchCall.queryParameters['q'], 'Lat');
  });

  testWidgets('Arabic RTL mode preserves LTR exercise names and translates labels',
      (WidgetTester tester) async {
    final allExercises = _sampleExercises();
    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/exercises' && options.method == 'GET') {
        return _json(allExercises);
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'ar');
    await tester.tap(findNavTab('التمارين'));
    await pumpApp(tester);
    await tester.tap(find.text('مكتبة التمارين'));
    await pumpApp(tester);

    expect(find.text('تسجيل تمرين'), findsOneWidget);
    expect(find.text('الصدر'), findsWidgets);

    final exerciseTitleFinder = find.text('Barbell Bench Press - Medium Grip');
    expect(exerciseTitleFinder, findsOneWidget);
    final dirWidget = tester.widget<Directionality>(
      find
          .ancestor(
            of: exerciseTitleFinder,
            matching: find.byType(Directionality),
          )
          .first,
    );
    expect(dirWidget.textDirection, TextDirection.ltr);
  });

  testWidgets('Exercise detail renders metadata, instructions, 1RM chart, and log CTA',
      (WidgetTester tester) async {
    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/exercises') return _json(_sampleExercises());
      if (options.path == '/exercises/10') {
        return _json(<String, dynamic>{
          'id': 10,
          'name': 'Barbell Bench Press - Medium Grip',
          'muscle_group': 'chest',
          'equipment': 'barbell',
          'level': 'intermediate',
          'category': 'strength',
          'source_id': 'Barbell_Bench_Press_-_Medium_Grip',
          'primary_muscles': <String>['chest'],
          'secondary_muscles': <String>['shoulders', 'triceps'],
          'instructions': <String>[
            'Lie back on a flat bench.',
            'Lower the barbell to mid-chest and press up.',
          ],
          'thumbnail_url': null,
          'image_urls': <String>[],
        });
      }
      if (options.path == '/exercises/10/progress') {
        return _json(<Map<String, dynamic>>[
          <String, dynamic>{
            'date': '2026-11-20',
            'best_estimated_1rm_kg': 95.0,
          },
          <String, dynamic>{
            'date': '2026-11-28',
            'best_estimated_1rm_kg': 105.0,
          },
        ]);
      }
      if (options.path == '/exercises/10/last-session') {
        return _json(<String, dynamic>{'date': null, 'sets': <dynamic>[]});
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

    await tester.tap(findNavTab('Workouts'));
    await pumpApp(tester);
    await tester.tap(find.text('Exercises'));
    await pumpApp(tester);

    await tester.tap(find.text('Barbell Bench Press - Medium Grip'));
    await pumpApp(tester);

    expect(find.text('Exercise Details'), findsOneWidget);
    expect(find.text('Barbell Bench Press - Medium Grip'), findsOneWidget);
    expect(find.text('Primary Muscles'), findsOneWidget);
    expect(find.text('Secondary Muscles'), findsOneWidget);
    expect(find.text('Triceps'), findsOneWidget);
    expect(find.text('Estimated 1RM Progress'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('Lie back on a flat bench.'), findsOneWidget);
    expect(
      find.text('Lower the barbell to mid-chest and press up.'),
      findsOneWidget,
    );

    // Tapping "Log with this Exercise" opens logger with exercise pre-added
    await tester.tap(find.text('Log with this Exercise'));
    await pumpApp(tester);
    expect(find.text('Log Workout Session'), findsOneWidget);
    expect(find.text('Barbell Bench Press - Medium Grip'), findsOneWidget);
  });

  testWidgets('1RM calculator validates bounds and displays API result',
      (WidgetTester tester) async {
    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/tools/1rm') {
        expect(options.queryParameters['weight_kg'], 100.0);
        final reps = options.queryParameters['reps'] as int;
        expect(reps, anyOf(5, 12));
        expect(options.queryParameters['formula'], 'brzycki');
        return _json(<String, dynamic>{
          'weight_kg': 100.0,
          'reps': reps,
          'formula': 'brzycki',
          'estimated_1rm_kg': reps == 5 ? 112.5 : 144.0,
        });
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

    await tester.tap(findNavTab('Workouts'));
    await pumpApp(tester);
    await tester.tap(find.text('1RM Tool'));
    await pumpApp(tester);

    // Validation error on empty submit
    await tester.tap(find.text('Calculate 1RM'));
    await pumpApp(tester);
    expect(find.text('Enter a weight above 0 and up to 1000 kg'), findsOneWidget);
    expect(find.text('Reps must be between 1 and 30'), findsOneWidget);

    // Enter valid weight & reps, select Brzycki
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '١٠٠');
    await tester.enterText(fields.at(1), '٥');
    await tester.tap(find.text('Brzycki').hitTestable().last);
    await tester.tap(find.text('Calculate 1RM'));
    await pumpApp(tester);

    expect(find.text('Estimated 1RM'), findsOneWidget);
    expect(find.text('112.5 kg'), findsOneWidget);
    final warning = find.textContaining('less reliable above 10 reps');
    expect(warning, findsNothing);
    await tester.enterText(fields.at(1), '12');
    await tester.tap(find.text('Calculate 1RM'));
    await pumpApp(tester);
    expect(warning, findsOneWidget);
    await tester.enterText(fields.at(0), '-100');
    await tester.enterText(fields.at(1), '-5');
    await tester.tap(find.text('Calculate 1RM'));
    await pumpApp(tester);
    expect(find.text('Estimated 1RM'), findsNothing);
    expect(warning, findsNothing);
    expect(find.text('Enter a weight above 0 and up to 1000 kg'), findsOneWidget);
    expect(find.text('Reps must be between 1 and 30'), findsOneWidget);
  });

  testWidgets(
      'Workout logging prefills last session, shows PR celebration, and supports deletion',
      (WidgetTester tester) async {
    final workouts = <Map<String, dynamic>>[];

    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/exercises' && options.method == 'GET') {
        return _json(_sampleExercises());
      }
      if (options.path == '/exercises/10' && options.method == 'GET') {
        return _json(<String, dynamic>{
          ..._sampleExercises().first,
          'primary_muscles': <String>['chest'],
          'secondary_muscles': <String>[],
          'instructions': <String>[],
          'image_urls': <String>[],
        });
      }
      if (options.path == '/exercises/10/last-session') {
        return _json(<String, dynamic>{
          'date': '2026-11-25',
          'sets': <Map<String, dynamic>>[
            <String, dynamic>{'weight_kg': 80.0, 'reps': 8},
            <String, dynamic>{'weight_kg': 85.0, 'reps': 6},
          ],
        });
      }
      if (options.path == '/workouts' && options.method == 'GET') {
        return _json(workouts);
      }
      if (options.path == '/workouts' && options.method == 'POST') {
        final created = <String, dynamic>{
          'id': 55,
          'date': (options.data as Map<String, dynamic>)['date'] ?? '2026-12-02',
          'notes': (options.data as Map<String, dynamic>)['notes'],
          'sets': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 501,
              'exercise_id': 10,
              'weight_kg': 80.0,
              'reps': 8,
              'estimated_1rm_kg': 101.3,
              'is_pr': false,
            },
            <String, dynamic>{
              'id': 502,
              'exercise_id': 10,
              'weight_kg': 90.0,
              'reps': 6,
              'estimated_1rm_kg': 108.0,
              'is_pr': true,
            },
          ],
        };
        workouts.insert(0, created);
        return _json(created, statusCode: 201);
      }
      if (options.path == '/workouts/55' && options.method == 'DELETE') {
        workouts.removeWhere((w) => w['id'] == 55);
        return ResponseBody.fromString('', 204);
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

    await tester.tap(findNavTab('Workouts'));
    await pumpApp(tester);
    expect(find.text('No workouts logged yet'), findsOneWidget);

    // Tap Log Workout CTA
    await tester.tap(find.text('Log Workout').first);
    await pumpApp(tester);

    // Open exercise picker modal and pick Bench Press
    await tester.ensureVisible(find.text('Add Exercise'));
    await tester.tap(find.text('Add Exercise'));
    await pumpApp(tester);
    expect(find.text('Select Exercise'), findsOneWidget);
    await tester.tap(find.text('Barbell Bench Press - Medium Grip'));
    await pumpApp(tester);

    // Verify last-session hint & pre-filled sets
    expect(find.text('Last session: 2026-11-25'), findsOneWidget);
    expect(find.text('Pre-fill last session'), findsOneWidget);
    final firstWeight = find.byKey(const ValueKey<String>('weight_10_0'));
    final secondWeight = find.byKey(const ValueKey<String>('weight_10_1'));
    expect(tester.widget<TextFormField>(firstWeight).controller!.text, '80');
    expect(tester.widget<TextFormField>(secondWeight).controller!.text, '85');

    // Update second set weight to 90 kg, enter notes, and save
    await tester.ensureVisible(secondWeight);
    await tester.enterText(secondWeight, '90');
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Session Notes (Optional)'),
      'Strong chest press',
    );

    await tester.tap(find.text('Save Workout'));
    await pumpApp(tester);

    // Verify the workout summary celebrates the saved PR and its set.
    expect(find.text('Workout Completed!'), findsOneWidget);
    expect(find.text('New PR: Barbell Bench Press - Medium Grip'), findsOneWidget);
    expect(find.text('6×90 kg'), findsOneWidget);
    final summary = tester.widget<WorkoutSummaryScreen>(
      find.byType(WorkoutSummaryScreen),
    );
    final record = summary.input.workout.sets.singleWhere((set) => set.isPr);
    expect(record.estimated1rmKg, 108.0);
    final done = find.byKey(const ValueKey<String>('workout_summary_awesome_btn'));
    await tester.ensureVisible(done);
    await tester.tap(done);
    await pumpApp(tester);

    // Open History and verify the workout card and resolved exercise name.
    await tester.tap(find.text('History').hitTestable());
    await pumpApp(tester);
    expect(find.text('Strong chest press'), findsOneWidget);
    expect(find.text('Barbell Bench Press - Medium Grip'), findsOneWidget);
    expect(find.text('PR'), findsOneWidget);

    // Delete workout via confirmation dialog
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await pumpApp(tester);
    expect(find.text('Delete Workout Session?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await pumpApp(tester);

    expect(find.text('Workout deleted'), findsOneWidget);
    expect(find.text('No workouts logged yet'), findsOneWidget);
    expect(
      adapter.calls.any(
        (c) => c.path == '/workouts/55' && c.method == 'DELETE',
      ),
      isTrue,
    );
  });
}
