import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/data/models/user.dart';
import 'package:iron_coach/features/auth/application/auth_provider.dart';
import 'package:iron_coach/features/nutrition/presentation/nutrition_screen.dart';

class _SignedInUser extends AuthNotifier {
  @override
  AuthState build() => AuthState(
    status: AuthStatus.authenticated,
    user: User.fromJson({'id': 42, 'email': 'test@example.com', 'age': 30}),
  );
}

const _endpoint = '/intelligence/nutrition/initial-estimate';

Future<void> _pumpNutrition(
  WidgetTester tester, {
  required String language,
  required List<RequestOptions> previews,
  required Map<String, Object?> result,
  Object? Function(RequestOptions)? onHistory,
  void Function(RequestOptions, RequestInterceptorHandler)? onDiscussion,
  String? receipt,
}) async {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({'iron_coach_locale': language});
  final prefs = await SharedPreferences.getInstance();
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
  final client = ApiClient(
    tokenStorage: InMemoryTokenStorage('test-token'),
    dio: dio,
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.path.startsWith('/chat/nutrition/') &&
            onDiscussion != null) {
          onDiscussion(options, handler);
          return;
        }
        final date = options.queryParameters['date'];
        if (options.path == _endpoint ||
            options.path.endsWith('/adaptive-estimate') ||
            options.path.endsWith('/macronutrients')) {
          previews.add(options);
        }
        final data =
            options.path.contains('/nutrition/recommendations') &&
                onHistory != null
            ? onHistory(options)
            : switch (options.path) {
                '/intelligence/nutrition/adaptive-estimate' => result,
                '/intelligence/nutrition/macronutrients' => result,
                _endpoint => result,
                '/water' => {
                  'date': date,
                  'goal_ml': 2000,
                  'total_ml': 0,
                  'entries': [],
                },
                '/meals' => {
                  'date': date,
                  'entries': [],
                  'totals': {
                    'calories': 0,
                    'protein_g': 0,
                    'carbs_g': 0,
                    'fat_g': 0,
                  },
                },
                _ => [],
              };
        handler.resolve(
          Response(
            requestOptions: options,
            data: data,
            statusCode: 200,
            headers: Headers.fromMap({
              if (options.path == _endpoint && receipt != null)
                'X-IronCoach-Nutrition-Preview': [receipt],
            }),
          ),
        );
      },
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(_SignedInUser.new),
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(client),
      ],
      child: MaterialApp(
        locale: Locale(language),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const NutritionScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, int index, String option) async {
  final fields = find.byWidgetPredicate((widget) => widget is DropdownButton);
  await tester.ensureVisible(fields.at(index));
  await tester.tap(fields.at(index));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).hitTestable().last);
  await tester.pumpAndSettle();
}

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets('consented nutrition explanation in $language', (tester) async {
      final ar = language == 'ar';
      final requests = <RequestOptions>[];
      final record = {
        'id': 7,
        'created_at': '2026-12-05T10:00:00Z',
        'previewed_at': '2026-12-05T09:59:00Z',
        'feedback': null,
        'snapshot': {
          'kind': 'initial',
          'source': 'initial',
          'initial_kcal': 2167,
          'initial_model_rmse_kcal': 246,
          'rule_codes': {'initial': 'NASEM_2023_ADULT_EER'},
        },
      };
      await _pumpNutrition(
        tester,
        language: language,
        previews: [],
        result: {},
        onHistory: (_) => [record],
        onDiscussion: (request, handler) {
          requests.add(request);
          if (requests.length == 1) {
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: 200,
                data: ResponseBody.fromString(
                  jsonEncode({'reply': 'Explanation text', 'is_mock': ar}),
                  200,
                ),
              ),
            );
          } else {
            handler.reject(
              DioException(
                requestOptions: request,
                type: DioExceptionType.badResponse,
                response: Response(
                  requestOptions: request,
                  statusCode: requests.length == 2 ? 429 : 404,
                ),
              ),
            );
          }
        },
      );
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(
        find
            .text(ar ? 'تقديرات التغذية المحفوظة' : 'Saved nutrition previews')
            .last,
      );
      await tap(
        find.text(ar ? 'ناقش مع الذكاء الاصطناعي' : 'Discuss with AI').last,
      );
      expect(
        find.text(ar ? 'نتيجة نظام التغذية المحفوظة' : 'Saved ANES result'),
        findsOneWidget,
      );
      final send = find.widgetWithText(
        FilledButton,
        ar ? 'مشاركة وإرسال' : 'Share and send',
      );
      final field = find.byType(TextField).last;
      await tester.enterText(field, 'Why?');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      expect(requests, isEmpty);
      final consent = find.byType(CheckboxListTile).last;
      await tap(consent);
      await tester.ensureVisible(send);
      final submit = tester.widget<FilledButton>(send).onPressed!;
      // Let the streamed Dio response drain on the real async queue.
      await tester.runAsync(() async {
        submit();
        for (var i = 0; i < 10; i++) {
          await Future<void>.delayed(Duration.zero);
        }
      });
      await tester.pumpAndSettle();
      expect(requests.single.path, '/chat/nutrition/7');
      expect(requests.single.headers['X-IronCoach-Account'], 42);
      expect(requests.single.data, {
        'consent': true,
        'message': 'Why?',
        'history': [],
      });
      expect(
        find.text(
          ar ? 'خدمة التفسير بالذكاء الاصطناعي غير متاحة.' : 'Explanation text',
        ),
        findsOneWidget,
      );
      await tester.enterText(field, 'Explain further');
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      await tap(consent);
      await tap(send);
      expect(requests.last.data['history'], ar ? isEmpty : hasLength(2));
      expect(
        find.textContaining(
          ar ? 'تم بلوغ الحد اليومي' : 'Daily AI allowance reached',
        ),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      await tap(consent);
      await tap(send);
      expect(
        find.text(
          ar
              ? 'هذه التوصية المحفوظة غير متاحة لهذا الحساب.'
              : 'This saved recommendation is unavailable for this account.',
        ),
        findsOneWidget,
      );
      expect(send, findsNothing);
    });

    testWidgets('save, review, give feedback and delete in $language', (
      tester,
    ) async {
      final ar = language == 'ar';
      final calls = <String>[];
      Map<String, dynamic>? saved;
      await _pumpNutrition(
        tester,
        language: language,
        previews: [],
        receipt: 'preview-receipt',
        result: {
          'status': 'initial_estimate',
          'rule_code': 'NASEM_2023_ADULT_EER',
          'estimated_maintenance_kcal_per_day': 2167,
          'model_rmse_kcal_per_day': 246,
        },
        onHistory: (request) {
          expect(request.headers['X-IronCoach-Account'], 42);
          calls.add(request.method);
          switch (request.method) {
            case 'POST':
              expect(request.data, {'receipt': 'preview-receipt'});
              return saved = {
                'id': 7,
                'created_at': '2026-12-05T10:00:00Z',
                'previewed_at': '2026-12-05T09:59:00Z',
                'feedback': null,
                'snapshot': {
                  'kind': 'initial',
                  'source': 'initial',
                  'initial_kcal': 2167,
                  'initial_model_rmse_kcal': 246,
                  'rule_codes': {'initial': 'NASEM_2023_ADULT_EER'},
                },
              };
            case 'PUT':
              expect(request.data['feedback'], ar ? 'rejected' : 'accepted');
              saved!['feedback'] = request.data['feedback'];
              return saved;
            case 'DELETE':
              saved = null;
              return null;
            default:
              return [?saved];
          }
        },
      );
      Future<void> tapText(String text) async {
        final finder = find.text(text).last;
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tapText(
        ar ? 'تقدير سعرات الحفاظ على الوزن' : 'Maintenance calorie preview',
      );
      await tapText(ar ? 'احسب التقدير' : 'Get estimate');
      expect(calls, isEmpty);
      await tapText(ar ? 'حفظ هذا التقدير' : 'Save this preview');
      expect(
        find.text(ar ? 'تم حفظ التقدير' : 'Preview saved'),
        findsOneWidget,
      );
      await tapText(ar ? 'إلغاء' : 'Cancel');
      await tester.pumpAndSettle();
      await tapText(
        ar ? 'تقديرات التغذية المحفوظة' : 'Saved nutrition previews',
      );
      expect(
        find.textContaining(ar ? 'تقدير سابق' : 'Historical preview'),
        findsOneWidget,
      );
      await tapText(ar ? 'رفض' : 'Accept');
      expect(find.text(ar ? 'مرفوض' : 'Accepted'), findsOneWidget);
      final delete = find.byTooltip(ar ? 'حذف' : 'Delete').last;
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await tester.pumpAndSettle();
      await tapText(ar ? 'حذف' : 'Delete');
      expect(
        find.text(
          ar
              ? 'لا توجد تقديرات تغذية محفوظة بعد.'
              : 'No saved nutrition previews yet.',
        ),
        findsOneWidget,
      );
      expect(calls, ['POST', 'GET', 'PUT', 'DELETE']);
    });

    testWidgets('macro preview compares confirmed intake in $language', (
      tester,
    ) async {
      final ar = language == 'ar';
      final requests = <RequestOptions>[];
      await _pumpNutrition(
        tester,
        language: language,
        previews: requests,
        result: {
          'rule_version': '0.4.0',
          'rule_code': 'ADULT_RANGE',
          'source': 'initial',
          'energy_kcal': 2167,
          'uncertainty': 'limited',
          'maintenance': {
            'initial': {
              'status': 'initial_estimate',
              'rule_code': 'NASEM_2023_ADULT_EER',
              'estimated_maintenance_kcal_per_day': 2167,
              'model_rmse_kcal_per_day': 246,
            },
            'window_start': '2026-10-12',
            'window_end': '2026-11-08',
            'rule_version': '0.3.0',
            'rule_code': 'WEIGHT_COVERAGE',
            'uncertainty': 'unavailable',
            'adaptive_maintenance_kcal_per_day': null,
          },
          'ranges': {
            'protein_g': {'low': 56, 'high': 112, 'example': 84},
            'carbs_g': {'low': 244, 'high': 352, 'example': 298},
            'fat_g': {'low': 49, 'high': 84, 'example': 71},
          },
          'balance': {
            'rule_code': 'HISTORY_SPARSE',
            'usable_days': 1,
            'nutrients': {
              for (final k in ['protein_g', 'carbs_g', 'fat_g'])
                k: {'median_g': 65, 'pattern': 'insufficient'},
            },
          },
        },
      );
      await tester.tap(
        find.text(
          ar ? 'تقدير سعرات الحفاظ على الوزن' : 'Maintenance calorie preview',
        ),
      );
      await tester.pumpAndSettle();
      final toggle = find.byType(CheckboxListTile);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await _select(tester, 6, ar ? 'الحفاظ على الوزن' : 'Maintain');
      await _select(tester, 7, ar ? 'لا' : 'No');
      await tester.tap(find.text(ar ? 'احسب التقدير' : 'Get estimate'));
      await tester.pumpAndSettle();
      expect(requests.single.path, endsWith('/macronutrients'));
      expect(requests.single.headers['X-IronCoach-Account'], 42);
      expect(requests.single.data['goal'], 'maintain');
      expect(requests.single.data['resistance_training'], false);
      expect(
        find.textContaining(ar ? 'المعادلة الأولية' : 'the initial equation'),
        findsOneWidget,
      );
      expect(
        find.textContaining(ar ? 'المسجّل' : 'Recorded 65'),
        findsOneWidget,
      );
      expect(
        find.textContaining(ar ? 'لتقييم النمط' : 'five complete days'),
        findsOneWidget,
      );
    });
  }
  testWidgets(
    'Arabic history preview explains an incomplete observation period',
    (tester) async {
      final requests = <RequestOptions>[];
      await _pumpNutrition(
        tester,
        language: 'ar',
        previews: requests,
        result: {
          'initial': {
            'status': 'initial_estimate',
            'rule_code': 'NASEM_2023_ADULT_EER',
            'estimated_maintenance_kcal_per_day': 2167,
            'model_rmse_kcal_per_day': 246,
          },
          'window_start': '2026-10-12',
          'window_end': '2026-11-08',
          'rule_version': '0.3.0',
          'rule_code': 'INTAKE_COVERAGE',
          'uncertainty': 'unavailable',
          'adaptive_maintenance_kcal_per_day': null,
        },
      );
      await tester.tap(find.text('تقدير سعرات الحفاظ على الوزن'));
      await tester.pumpAndSettle();
      final toggle = find.byType(SwitchListTile);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await _select(tester, 5, 'نعم');
      await tester.tap(find.text('احسب التقدير'));
      await tester.pumpAndSettle();
      expect(requests.single.data['activity_stable'], true);
      expect(
        find.textContaining('يلزم تأكيد اكتمال سجل الطعام'),
        findsOneWidget,
      );
      expect(find.textContaining('التقدير الأولي بالمعادلة'), findsOneWidget);
    },
  );

  testWidgets(
    'adaptive preview binds the account and displays two separate estimates',
    (tester) async {
      final requests = <RequestOptions>[];
      await _pumpNutrition(
        tester,
        language: 'en',
        previews: requests,
        result: {
          'initial': {
            'status': 'initial_estimate',
            'rule_code': 'NASEM_2023_ADULT_EER',
            'estimated_maintenance_kcal_per_day': 2167,
            'model_rmse_kcal_per_day': 246,
          },
          'window_start': '2026-10-12',
          'window_end': '2026-11-08',
          'rule_version': '0.3.0',
          'rule_code': 'STABLE_WEIGHT_ESTIMATE',
          'uncertainty': 'limited',
          'adaptive_maintenance_kcal_per_day': 2257,
        },
      );
      await tester.tap(find.text('Maintenance calorie preview'));
      await tester.pumpAndSettle();
      final toggle = find.byType(SwitchListTile);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await _select(tester, 5, 'Yes');
      await tester.tap(find.text('Get estimate'));
      await tester.pumpAndSettle();
      expect(requests.single.headers['X-IronCoach-Account'], 42);
      expect(requests.single.data['activity_stable'], true);
      expect(find.textContaining('About 2,167 kcal/day'), findsOneWidget);
      expect(
        find.textContaining('Adaptive maintenance estimate: 2,257'),
        findsOneWidget,
      );
    },
  );

  testWidgets('explicit English preview submits authenticated inputs once', (
    tester,
  ) async {
    final previews = <RequestOptions>[];
    await _pumpNutrition(
      tester,
      language: 'en',
      previews: previews,
      result: {
        'status': 'initial_estimate',
        'rule_code': 'NASEM_2023_ADULT_EER',
        'rule_version': '0.1.0',
        'estimated_maintenance_kcal_per_day': 2167,
        'model_rmse_kcal_per_day': 246,
      },
    );
    expect(previews, isEmpty);
    await tester.tap(find.text('Maintenance calorie preview'));
    await tester.pumpAndSettle();
    expect(previews, isEmpty);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '30');
    await tester.enterText(fields.at(1), '170');
    await tester.enterText(fields.at(2), '70');
    await _select(tester, 0, 'Female');
    await _select(tester, 2, 'Yes');
    await _select(tester, 0, 'Male');
    final pregnancy = find.byKey(const ValueKey('pregnancy-male'));
    final locked = tester.widget<DropdownButtonFormField>(pregnancy);
    expect(locked.onChanged, isNull);
    expect(
      find.descendant(of: pregnancy, matching: find.text('No')),
      findsOneWidget,
    );
    await _select(tester, 0, 'Female');
    final unlocked = tester.widget<DropdownButtonFormField>(
      find.byKey(const ValueKey('pregnancy-female')),
    );
    expect(unlocked.enabled, isTrue);
    expect(unlocked.initialValue, isNull);
    await _select(tester, 1, 'Inactive · mostly routine daily tasks');
    await _select(tester, 2, 'No');
    await _select(tester, 3, 'No');
    await _select(tester, 4, 'No');
    await tester.tap(find.text('Get estimate'));
    await tester.pumpAndSettle();

    expect(previews.single.method, 'POST');
    expect(previews.single.headers['Authorization'], 'Bearer test-token');
    expect(previews.single.data, {
      'age': 30,
      'height_cm': 170.0,
      'weight_kg': 70.0,
      'equation_sex': 'female',
      'activity_level': 'inactive',
      'pregnant_or_lactating': false,
      'eating_disorder_risk': false,
      'other_contraindication': false,
    });
    expect(find.textContaining('About 2,167 kcal/day'), findsOneWidget);
    expect(find.textContaining('246 kcal/day'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maintenance calorie preview'));
    await tester.pumpAndSettle();
    expect(find.textContaining('About 2,167 kcal/day'), findsNothing);
    expect(previews, hasLength(1));
  });

  testWidgets(
    'Arabic preview sends unknown eligibility and localizes decline',
    (tester) async {
      final previews = <RequestOptions>[];
      await _pumpNutrition(
        tester,
        language: 'ar',
        previews: previews,
        result: {
          'status': 'declined',
          'rule_code': 'ELIGIBILITY_UNKNOWN',
          'rule_version': '0.1.0',
          'estimated_maintenance_kcal_per_day': null,
          'model_rmse_kcal_per_day': null,
        },
      );
      final entry = find.text('تقدير سعرات الحفاظ على الوزن');
      expect(Directionality.of(tester.element(entry)), TextDirection.rtl);
      await tester.tap(entry);
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '٣٠');
      await tester.enterText(fields.at(1), '١٧٠٫٥');
      await tester.enterText(fields.at(2), '٧٠');
      await tester.tap(find.text('احسب التقدير'));
      await tester.pumpAndSettle();

      expect(previews.single.data, {
        'age': 30,
        'height_cm': 170.5,
        'weight_kg': 70.0,
        'equation_sex': null,
        'activity_level': null,
        'pregnant_or_lactating': null,
        'eating_disorder_risk': null,
        'other_contraindication': null,
      });
      expect(
        find.text('أكّد عمرك وأجب عن أسئلة الأهلية للمتابعة.'),
        findsOneWidget,
      );
    },
  );
}
