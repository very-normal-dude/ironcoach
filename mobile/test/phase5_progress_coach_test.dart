import 'dart:async';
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
import 'package:iron_coach/core/router/app_router.dart';
import 'package:iron_coach/features/progress/application/progress_providers.dart';
import 'package:iron_coach/features/progress/presentation/progress_screen.dart';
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
  'email': 'athlete@ironcoach.app',
  'weight_kg': 82.0,
  'height_cm': 180.0,
  'age': 25,
  'goal': 'build_muscle',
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

Future<void> _pumpAuthenticatedApp(
  WidgetTester tester, {
  required _FakeAdapter adapter,
  String locale = 'en',
  List<Map<String, String>>? initialChatHistory,
  bool preservePrefs = false,
}) async {
  if (!preservePrefs) {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': locale,
      'iron_coach_display_name': 'Nour',
      if (initialChatHistory != null)
        'iron_coach_ai_chat_history': jsonEncode(initialChatHistory),
    });
  }
  final prefs = await SharedPreferences.getInstance();
  final storage = InMemoryTokenStorage('tok_phase5');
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

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    ApiConfig.setBaseUrlOverride(null);
  });

  testWidgets(
    'Weekly plan remembers setup and recomputes nutrition on refresh',
    (tester) async {
      var estimates = 0;
      var latestWeight = 80.0;
      final adapter = _FakeAdapter((options) async {
        switch (options.path) {
          case '/auth/me':
            return _json(_authUserJson());
          case '/meals':
            return _json(_emptyDayMealsJson());
          case '/workouts':
          case '/stats/activity':
            return _json([]);
          case '/bodyweights':
            return _json([
              {'id': 42, 'date': '2026-01-01', 'weight_kg': latestWeight},
            ]);
          case '/intelligence/nutrition/initial-estimate':
            estimates++;
            expect(options.data['age'], 25);
            expect(options.data['weight_kg'], latestWeight);
            expect(options.data['activity_level'], 'low_active');
            expect(options.data['eating_disorder_risk'], false);
            final preview = _json({
              'status': 'initial_estimate',
              'rule_code': 'NASEM_2023_ADULT_EER',
              'estimated_maintenance_kcal_per_day': 2300,
              'model_rmse_kcal_per_day': 339,
            });
            preview.headers['x-ironcoach-nutrition-preview'] = [
              'signed-preview-$estimates',
            ];
            return preview;
          case '/advice':
            expect(options.headers['X-IronCoach-Account'], 1);
            return _json({
              'summary': {
                'expert_plan': {'mode': 'ai'},
              },
              'advice': 'Your verified plan',
              'is_mock': false,
            });
          default:
            return _json({}, statusCode: 404);
        }
      });
      await _pumpAuthenticatedApp(tester, adapter: adapter);
      await tester.tap(findNavTab('AI Coach'));
      await pumpApp(tester);
      expect(find.text('Calculate nutrition and include it'), findsNothing);
      await tester.tap(find.text('Get Advice'));
      await pumpApp(tester);
      Future<void> select(int index, String option) async {
        final fields = find.byWidgetPredicate(
          (w) => w is DropdownButtonFormField,
        );
        final field = fields.at(index);
        await tester.ensureVisible(field);
        await tester.tap(field);
        await pumpApp(tester);
        await tester.tap(find.text(option).last);
        await pumpApp(tester);
      }

      await select(0, 'Male');
      await select(1, 'Low active · daily tasks plus brisk walking');
      await select(3, 'No');
      await select(4, 'No');
      await tester.tap(find.text('Get estimate'));
      await pumpApp(tester);
      final send = find.widgetWithText(FilledButton, 'Create combined plan');
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      expect(adapter.calls.where((c) => c.path == '/advice'), isEmpty);
      final consent = find.byType(CheckboxListTile).last;
      await tester.ensureVisible(consent);
      await tester.tap(consent);
      await pumpApp(tester);
      await tester.ensureVisible(send);
      await tester.tap(send);
      await pumpApp(tester);
      expect(adapter.calls.lastWhere((c) => c.path == '/advice').data, {
        'mode': 'weekly',
        'nutrition_receipt': 'signed-preview-1',
        'consent': true,
      });
      expect(find.text('Your verified plan'), findsOneWidget);
      expect(find.textContaining('expert_plan'), findsNothing);
      latestWeight = 79.0;
      await tester.tap(find.text('Refresh Advice'));
      await pumpApp(tester);
      expect(estimates, 2);
      expect(adapter.calls.lastWhere((c) => c.path == '/advice').data, {
        'mode': 'weekly',
        'nutrition_receipt': 'signed-preview-2',
        'consent': true,
      });
      await _pumpAuthenticatedApp(
        tester,
        adapter: adapter,
        preservePrefs: true,
      );
      await tester.tap(findNavTab('AI Coach'));
      await pumpApp(tester);
      await tester.tap(find.text('Get Advice'));
      await pumpApp(tester);
      expect(estimates, 3);
      expect(find.text('Automatic nutrition setup'), findsNothing);
      expect(adapter.calls.lastWhere((c) => c.path == '/advice').data, {
        'mode': 'weekly',
        'nutrition_receipt': 'signed-preview-3',
        'consent': true,
      });
    },
  );

  testWidgets('Coach chat renders streamed text before the reply completes', (
    tester,
  ) async {
    final chunks = StreamController<Uint8List>();
    var chatCalls = 0;
    addTearDown(() {
      if (!chunks.isClosed) unawaited(chunks.close());
    });
    final adapter = _FakeAdapter((options) async {
      switch (options.path) {
        case '/auth/me':
          return _json(_authUserJson());
        case '/meals':
          return _json(_emptyDayMealsJson());
        case '/stats/activity':
        case '/workouts':
          return _json([]);
        case '/chat':
          chatCalls++;
          expect(options.queryParameters['stream'], isTrue);
          expect(options.responseType, ResponseType.stream);
          if (chatCalls <= 2) {
            expect(options.data['share_personal_context'], isTrue);
            expect(options.data['experience_level'], 'beginner');
          } else {
            expect(options.data.containsKey('share_personal_context'), isFalse);
          }
          if (chatCalls > 1) {
            return _json({'reply': 'Next reply', 'is_mock': false});
          }
          return ResponseBody(
            chunks.stream,
            200,
            headers: {
              Headers.contentTypeHeader: ['application/x-ndjson'],
            },
          );
        default:
          return _json({'detail': 'Not found'}, statusCode: 404);
      }
    });

    await _pumpAuthenticatedApp(tester, adapter: adapter);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(IronCoachApp)),
    );
    container.read(routerProvider).push(AppRoutes.settings);
    await pumpApp(tester);
    final personalization = find.widgetWithText(
      SwitchListTile,
      'Personalize replies with my data',
    );
    await tester.ensureVisible(personalization);
    await tester.tap(personalization);
    await pumpApp(tester);
    container.read(routerProvider).pop();
    await pumpApp(tester);
    await tester.tap(findNavTab('AI Coach'));
    await pumpApp(tester);
    await tester.tap(find.text('Chat'));
    await pumpApp(tester);
    expect(find.text('Personalize this reply with my data'), findsNothing);
    expect(find.text('Calculate maintenance for this chat'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Show my next step');
    await tester.pump(); // Rebuild the send button after onChanged.
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();

    final first = utf8.encode('{"type":"delta","text":"مرحباً"}\n');
    final split = first.indexWhere((byte) => byte > 127) + 1;
    chunks.add(Uint8List.fromList(first.sublist(0, split)));
    chunks.add(Uint8List.fromList(first.sublist(split)));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump();
    expect(find.text('مرحباً'), findsOneWidget);

    chunks.add(
      Uint8List.fromList(
        utf8.encode(
          '{"type":"delta","text":" بك"}\n'
          '{"type":"done","result":{"reply":"مرحباً بك","is_mock":false}}\n',
        ),
      ),
    );
    unawaited(chunks.close());
    await pumpApp(tester);
    expect(find.text('مرحباً بك'), findsOneWidget);
    expect(find.text('مرحباً'), findsNothing);
    expect(find.text('Calculate maintenance for this chat'), findsOneWidget);

    await _pumpAuthenticatedApp(tester, adapter: adapter, preservePrefs: true);
    await tester.tap(findNavTab('AI Coach'));
    await pumpApp(tester);
    await tester.tap(find.text('Chat'));
    await pumpApp(tester);
    await tester.enterText(find.byType(TextField).first, 'Another question');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await pumpApp(tester);
    expect(chatCalls, 2);

    final restarted = ProviderScope.containerOf(
      tester.element(find.byType(IronCoachApp)),
    );
    restarted.read(routerProvider).push(AppRoutes.settings);
    await pumpApp(tester);
    await tester.ensureVisible(personalization);
    expect(tester.widget<SwitchListTile>(personalization).value, isTrue);
    await tester.tap(personalization);
    await pumpApp(tester);
    restarted.read(routerProvider).pop();
    await pumpApp(tester);
    expect(find.text('Calculate maintenance for this chat'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'A general question');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await pumpApp(tester);
    expect(chatCalls, 3);
  });

  testWidgets(
    'Progress screen renders activity with missing days as 0, muscle volume chart, and 1RM inspector',
    (WidgetTester tester) async {
      final todayIso = formatStatsIsoDate(DateTime.now());
      final threeDaysAgoIso = formatStatsIsoDate(
        DateTime.now().subtract(const Duration(days: 3)),
      );

      final adapter = _FakeAdapter((options) async {
        if (options.path == '/auth/me') return _json(_authUserJson());
        if (options.path == '/meals') return _json(_emptyDayMealsJson());
        if (options.path == '/workouts') return _json(<dynamic>[]);
        if (options.path == '/stats/activity') {
          final days = options.queryParameters['days'] as int?;
          // Home uses days=7, Progress defaults to days=30, toggle tests days=90.
          return _json(<Map<String, dynamic>>[
            <String, dynamic>{
              'date': threeDaysAgoIso,
              'workouts': 1,
              'sets': 6,
              'volume_kg': 2400.0,
            },
            <String, dynamic>{
              'date': todayIso,
              'workouts': 1,
              'sets': 8,
              'volume_kg': days == 90 ? 4000.0 : 3200.0,
            },
          ]);
        }
        if (options.path == '/stats/muscle-volume') {
          final days = options.queryParameters['days'] as int?;
          return _json(<Map<String, dynamic>>[
            <String, dynamic>{
              'muscle_group': 'chest',
              'sets': days == 30 ? 24 : 10,
              'volume_kg': days == 30 ? 9600.0 : 3600.0,
            },
            <String, dynamic>{
              'muscle_group': 'quadriceps',
              'sets': 4,
              'volume_kg': 2000.0,
            },
          ]);
        }
        if (options.path == '/exercises') {
          return _json(<Map<String, dynamic>>[
            <String, dynamic>{
              'id': 10,
              'name': 'Barbell Bench Press - Medium Grip',
              'muscle_group': 'chest',
              'equipment': 'barbell',
              'level': 'intermediate',
              'category': 'strength',
              'thumbnail_url': null,
            },
          ]);
        }
        if (options.path == '/exercises/10/progress') {
          return _json(<Map<String, dynamic>>[
            <String, dynamic>{
              'date': threeDaysAgoIso,
              'best_estimated_1rm_kg': 95.0,
            },
            <String, dynamic>{'date': todayIso, 'best_estimated_1rm_kg': 105.0},
          ]);
        }
        return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
      });

      await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

      await tester.tap(findNavTab('Progress'));
      await pumpApp(tester);

      // Activity summary treats 28 missing days out of 30 as zero: active days 2/30.
      expect(find.text('Activity & Consistency'), findsOneWidget);
      expect(find.text('2/30'), findsOneWidget);
      expect(find.text('14'), findsOneWidget);
      expect(find.text('5600 kg'), findsOneWidget);

      // Switch activity window to 90d -> active days 2/90 and updated volume.
      await tester.tap(find.text('90d'));
      await pumpApp(tester);
      expect(find.text('2/90'), findsOneWidget);
      expect(find.text('6400 kg'), findsOneWidget);

      // Muscle volume section shows BarChart & translated muscle groups
      await tester.scrollUntilVisible(find.text('Muscle Volume'), 200);
      await pumpApp(tester);
      expect(find.text('Muscle Volume'), findsOneWidget);
      expect(find.byType(BarChart), findsOneWidget);
      expect(find.text('Chest'), findsWidgets);
      expect(find.text('Quadriceps'), findsNWidgets(2));
      expect(find.text('3600 kg'), findsOneWidget);

      // Switch muscle volume window to 30d
      await tester.tap(find.text('30d').last);
      await pumpApp(tester);
      expect(find.text('9600 kg'), findsOneWidget);

      // Exercise 1RM Progress now has its own Lifts tab.
      await tester.tap(find.text('Lifts'));
      await pumpApp(tester);
      await tester.scrollUntilVisible(
        find.text('Exercise 1RM Progress'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ProgressScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await pumpApp(tester);
      await tester.tap(find.text('Select Exercise').first);
      await pumpApp(tester);

      await tester.tap(find.text('Barbell Bench Press - Medium Grip'));
      await pumpApp(tester);

      expect(find.byType(LineChart), findsOneWidget);
      expect(find.text('105.0 kg'), findsOneWidget);
    },
  );

  testWidgets(
    'AI Coach renders /advice & /chat with is_mock Demo badge, enforces 1000-char & 20-turn history caps, and localizes AR/EN',
    (WidgetTester tester) async {
      // Pre-seed 22 turns in local storage to verify 20-turn history capping.
      final seededHistory = List<Map<String, String>>.generate(
        22,
        (i) => <String, String>{
          'role': i.isEven ? 'user' : 'assistant',
          'content': 'Turn $i',
        },
      );

      final adapter = _FakeAdapter((options) async {
        if (options.path == '/auth/me') return _json(_authUserJson());
        if (options.path == '/meals') return _json(_emptyDayMealsJson());
        if (options.path == '/stats/activity') return _json(<dynamic>[]);
        if (options.path == '/workouts') return _json(<dynamic>[]);
        if (options.path == '/advice' && options.method == 'POST') {
          final lang = options.queryParameters['lang'];
          return _json(<String, dynamic>{
            'summary': <String, dynamic>{
              'workouts_completed': 3,
              'avg_daily_calories': 2450,
            },
            'advice': lang == 'ar'
                ? 'ركّز على التدرج في الأوزان وزيادة البروتين.'
                : 'Focus on progressive overload and steady protein intake.',
            'is_mock': true,
          });
        }
        if (options.path == '/chat' && options.method == 'POST') {
          final body = options.data as Map<String, dynamic>;
          final msg = body['message'] as String;
          final history = body['history'] as List<dynamic>;
          expect(msg.length, lessThanOrEqualTo(1000));
          expect(history.length, 20);
          return _json(<String, dynamic>{
            'reply': 'Keep your protein around 160 g daily.',
            'is_mock': true,
          });
        }
        return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
      });

      await _pumpAuthenticatedApp(
        tester,
        adapter: adapter,
        locale: 'en',
        initialChatHistory: seededHistory,
      );

      await tester.tap(findNavTab('AI Coach'));
      await pumpApp(tester);

      // Generate personal advice (is_mock: true)
      await tester.tap(find.text('Get Advice'));
      await pumpApp(tester);
      await tester.tap(find.text('Training only'));
      await pumpApp(tester);

      expect(find.text('Demo Text'), findsOneWidget);
      expect(
        find.text(
          'AI provider is not connected yet — this is demo text, not real advice.',
        ),
        findsOneWidget,
      );
      expect(find.text('Data Summary Used'), findsOneWidget);
      expect(find.text('2450'), findsOneWidget);
      expect(
        find.text('Focus on progressive overload and steady protein intake.'),
        findsOneWidget,
      );

      final adviceCall = adapter.calls.lastWhere((c) => c.path == '/advice');
      expect(adviceCall.queryParameters['lang'], 'en');

      // Switch to Chat tab
      await tester.tap(find.text('Chat'));
      await pumpApp(tester);

      // Enter > 1000 chars and verify TextField enforces maxLength=1000
      final longText = 'A' * 1150;
      await tester.enterText(find.byType(TextField).first, longText);
      await pumpApp(tester);
      expect(find.text('1000 / 1000'), findsOneWidget);

      await tester.tap(find.byTooltip('Send'));
      await pumpApp(tester);

      final chatCall = adapter.calls.lastWhere((c) => c.path == '/chat');
      expect((chatCall.data as Map<String, dynamic>)['message'], 'A' * 1000);
      expect(
        ((chatCall.data as Map<String, dynamic>)['history'] as List<dynamic>)
            .length,
        20,
      );

      expect(
        find.text('Keep your protein around 160 g daily.'),
        findsOneWidget,
      );
      expect(find.text('Demo Text'), findsWidgets);

      // Clear chat confirmation
      await tester.tap(find.byTooltip('Clear chat'));
      await pumpApp(tester);
      expect(find.text('Clear Chat History?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await pumpApp(tester);
      expect(find.text('Ask Your AI Coach'), findsOneWidget);

      // Verify Arabic RTL advice flow passes lang=ar & shows Arabic Demo badge
      await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'ar');
      await tester.tap(findNavTab('المدرب الذكي'));
      await pumpApp(tester);
      await tester.tap(find.text('احصل على التوصية'));
      await pumpApp(tester);
      await tester.tap(find.text('التدريب فقط'));
      await pumpApp(tester);

      expect(find.text('نص تجريبي (Demo)'), findsOneWidget);
      expect(
        find.text('ركّز على التدرج في الأوزان وزيادة البروتين.'),
        findsOneWidget,
      );
      final arAdviceCall = adapter.calls.lastWhere((c) => c.path == '/advice');
      expect(arAdviceCall.queryParameters['lang'], 'ar');
    },
  );

  testWidgets(
    'AI Coach surfaces localized 429, 502, and 504 errors using backend detail',
    (WidgetTester tester) async {
      var nextAdviceStatus = 429;
      var nextChatStatus = 502;

      final adapter = _FakeAdapter((options) async {
        if (options.path == '/auth/me') return _json(_authUserJson());
        if (options.path == '/meals') return _json(_emptyDayMealsJson());
        if (options.path == '/stats/activity') return _json(<dynamic>[]);
        if (options.path == '/workouts') return _json(<dynamic>[]);
        if (options.path == '/advice' && options.method == 'POST') {
          if (nextAdviceStatus == 429) {
            return _json(<String, dynamic>{
              'detail': 'Daily AI allowance of 20 reached',
            }, statusCode: 429);
          }
          return _json(<String, dynamic>{
            'detail': 'Upstream gateway 504 timeout',
          }, statusCode: 504);
        }
        if (options.path == '/chat' && options.method == 'POST') {
          if (nextChatStatus == 502) {
            return _json(<String, dynamic>{
              'detail': 'Provider upstream bad gateway',
            }, statusCode: 502);
          }
          return _json(<String, dynamic>{
            'detail': 'Provider took too long',
          }, statusCode: 504);
        }
        return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
      });

      await _pumpAuthenticatedApp(tester, adapter: adapter, locale: 'en');

      await tester.tap(findNavTab('AI Coach'));
      await pumpApp(tester);

      // 429 on /advice
      await tester.tap(find.text('Get Advice'));
      await pumpApp(tester);
      await tester.tap(find.text('Training only'));
      await pumpApp(tester);
      expect(find.text('Daily AI allowance of 20 reached'), findsOneWidget);

      // 504 on retry of /advice
      nextAdviceStatus = 504;
      await tester.tap(find.text('Retry'));
      await pumpApp(tester);
      expect(find.text('Upstream gateway 504 timeout'), findsOneWidget);

      // 502 then 504 on /chat
      await tester.tap(find.text('Chat'));
      await pumpApp(tester);
      await tester.enterText(find.byType(TextField).first, 'How much protein?');
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Send'));
      await pumpApp(tester);
      expect(find.text('Provider upstream bad gateway'), findsOneWidget);

      // Draft is preserved on error so user can retry immediately -> 504
      nextChatStatus = 504;
      await tester.tap(find.byTooltip('Send'));
      await pumpApp(tester);
      expect(find.text('Provider took too long'), findsOneWidget);
    },
  );
}
