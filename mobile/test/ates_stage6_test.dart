import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/l10n/app_strings.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/data/models/active_workout_session.dart';
import 'package:iron_coach/data/models/exercise.dart';
import 'package:iron_coach/data/models/workout.dart';
import 'package:iron_coach/data/repositories/ai_coach_repository.dart';
import 'package:iron_coach/data/repositories/intelligence_repository.dart';
import 'package:iron_coach/features/workouts/presentation/ates_recommendations_screen.dart';
import 'package:iron_coach/features/workouts/presentation/ates_set_feedback_dialog.dart';

void main() {
  testWidgets('no-history explanation follows the selected language', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'iron_coach_locale': 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const english =
        'Log two comparable sessions with complete working-set feedback.';
    final dio = Dio();
    addTearDown(() => dio.close());
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.resolve(
            Response(
              requestOptions: options,
              data: [
                {
                  'id': 42,
                  'created_at': '2026-12-01T10:00:00Z',
                  'recommendation': {
                    'decision': 'insufficient_data',
                    'triggered_rules': ['RECORDED_EVIDENCE_REQUIRED'],
                    'reason': english,
                    'current_weight_kg': 60,
                    'recommended_weight_kg': null,
                    'requires_user_approval': true,
                    'source': 'ates',
                    'rule_version': '1.1',
                  },
                },
              ],
              statusCode: 200,
            ),
          );
        },
      ),
    );
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        intelligenceRepositoryProvider.overrideWithValue(
          IntelligenceRepository(
            client: ApiClient(
              tokenStorage: InMemoryTokenStorage('test-token'),
              dio: dio,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: AtesRecommendationsScreen(
            exercise: ExerciseDetail(
              id: 10,
              name: 'Bench Press',
              muscleGroup: 'chest',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Insufficient workout data'), findsOneWidget);
    expect(find.text(english), findsOneWidget);
    expect(find.textContaining('→'), findsNothing);
    await container.read(localeProvider.notifier).setLocale(const Locale('ar'));
    await tester.pumpAndSettle();
    expect(find.text('بيانات التمرين غير كافية'), findsOneWidget);
    expect(
      find.text(
        'سجّل حصتين تدريبيتين قابلتين للمقارنة مع ملاحظات كاملة عن مجموعات العمل.',
      ),
      findsOneWidget,
    );
    expect(find.text(english), findsNothing);
    expect(find.textContaining('←'), findsNothing);
  });

  testWidgets(
    'set feedback lets the user clear or explicitly record observations',
    (tester) async {
      AtesSetFeedback? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                child: const Text('Open set feedback'),
                onPressed: () async {
                  saved = await showAtesSetFeedbackDialog(
                    context,
                    const AppStrings(Locale('en')),
                    const ActiveSetEntry(
                      id: 'set-1',
                      rir: 2,
                      techniqueOk: true,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open set feedback'));
      await tester.pumpAndSettle();
      Future<void> choose(int field, String choice) async {
        await tester.tap(find.byType(DropdownButton<String>).at(field));
        await tester.pumpAndSettle();
        await tester.tap(find.text(choice).last);
        await tester.pumpAndSettle();
      }

      await choose(0, 'Warm-up');
      await choose(1, 'Unspecified');
      await choose(3, 'No');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, (
        rir: null,
        setType: 'warmup',
        techniqueOk: true,
        painReported: false,
      ));
    },
  );

  test(
    'draft round trip preserves explicit zero and false and leaves legacy values unset',
    () {
      final old = ActiveSetEntry.fromJson({'id': 'old', 'recorded_reps': 10});
      expect(old.rir, isNull);
      expect(old.techniqueOk, isNull);
      expect(old.toJson().containsKey('set_type'), isFalse);

      const draft = ActiveSetEntry(
        id: 'set-1',
        rir: 0,
        setType: 'warmup',
        techniqueOk: false,
        painReported: false,
      );
      final restored = ActiveSetEntry.fromJson(
        draft.copyWith(isCompleted: true).toJson(),
      );
      final payload = WorkoutSetCreate(
        exerciseId: 10,
        weightKg: 30,
        reps: 10,
        rir: restored.rir,
        setType: restored.setType,
        techniqueOk: restored.techniqueOk,
        painReported: restored.painReported,
      );
      expect(payload.toJson(), {
        'exercise_id': 10,
        'weight_kg': 30,
        'reps': 10,
        'rir': 0,
        'set_type': 'warmup',
        'technique_ok': false,
        'pain_reported': false,
      });
    },
  );

  testWidgets(
    'saves an explicit assessment and restores final feedback from history',
    (tester) async {
      SharedPreferences.setMockInitialValues({'iron_coach_locale': 'en'});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(800, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final dio = Dio();
      addTearDown(() => dio.close());
      final client = ApiClient(
        tokenStorage: InMemoryTokenStorage('test-token'),
        dio: dio,
      );
      final calls = <RequestOptions>[];
      Map<String, dynamic>? record;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            calls.add(options);
            final Object data;
            if (options.path == '/chat') {
              data = {'reply': 'Demo response', 'is_mock': true};
            } else if (options.method == 'POST') {
              record = {
                'id': 42,
                'created_at': '2026-12-01T10:00:00Z',
                'feedback': null,
                'recommendation': {
                  'decision': 'review',
                  'triggered_rules': ['POSSIBLE_PLATEAU'],
                  'reason':
                      'Four comparable sessions show no repetition progress.',
                  'current_weight_kg': 60,
                  'recommended_weight_kg': null,
                  'requires_user_approval': true,
                  'source': 'ates',
                  'rule_version': '1.1',
                },
              };
              data = record!;
            } else if (options.method == 'PATCH') {
              record = {
                ...record!,
                'feedback': (options.data as Map)['feedback'],
              };
              data = record!;
            } else {
              data = [?record];
            }
            handler.resolve(
              Response(requestOptions: options, data: data, statusCode: 200),
            );
          },
        ),
      );
      final repository = IntelligenceRepository(client: client);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            intelligenceRepositoryProvider.overrideWithValue(repository),
            aiCoachRepositoryProvider.overrideWithValue(
              AiCoachRepository(client: client),
            ),
          ],
          child: const MaterialApp(
            home: AtesRecommendationsScreen(
              exercise: ExerciseDetail(
                id: 10,
                name: 'Bench Press',
                muscleGroup: 'chest',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls.single.path, '/intelligence/recommendations');
      expect(calls.single.queryParameters, {'exercise_id': 10, 'limit': 20});
      expect(find.text('No saved recommendations yet.'), findsOneWidget);
      final fields = find.byType(TextFormField);
      const values = ['60', '2.5', '6', '10', '3'];
      for (var i = 0; i < values.length; i++) {
        await tester.enterText(fields.at(i), values[i]);
      }
      await tester.tap(find.text('Get and save recommendation'));
      await tester.pumpAndSettle();
      expect(calls[1].path, '/intelligence/training/10/recommendations');
      expect(calls[1].data, {
        'weight_kg': 60,
        'increment_kg': 2.5,
        'target_min': 6,
        'target_max': 10,
        'working_sets': 3,
      });
      expect(find.text('Possible plateau'), findsOneWidget);
      expect(
        find.text('Four comparable sessions show no repetition progress.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      expect(calls[2].path, '/intelligence/recommendations/42/feedback');
      expect(calls[2].data, {'feedback': 'rejected'});
      await tester.tap(find.byTooltip('Refresh history'));
      await tester.pumpAndSettle();
      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('Accept'), findsNothing);
      expect(calls.map((call) => call.method), ['GET', 'POST', 'PATCH', 'GET']);
      final discuss = find.text('Ask the AI coach');
      await tester.ensureVisible(discuss);
      await tester.tap(discuss);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Your question'),
        'Why review?',
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(calls.last.path, '/chat');
      expect(calls.last.data, {
        'message': 'Why review?',
        'recommendation_id': 42,
        'history': [],
      });
      expect(find.text('The AI coach is unavailable.'), findsOneWidget);
      expect(find.text('Demo response'), findsNothing);
    },
  );
}
