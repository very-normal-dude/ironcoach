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
import 'package:iron_coach/features/nutrition/application/nutrition_providers.dart';
import 'package:iron_coach/features/nutrition/presentation/nutrition_screen.dart';

class _User extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: User(id: 5, email: 'account@example.com'),
  );
}

const _completeRevision =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

Future<(List<RequestOptions>, String)> _showNutrition(
  WidgetTester tester, {
  required String language,
  required bool hasMeals,
  bool staleRevision = false,
}) async {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final date = formatIsoDate(DateTime.now().subtract(const Duration(days: 1)));
  final writes = <RequestOptions>[];
  var status = 'unknown';
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
  final client = ApiClient(
    tokenStorage: InMemoryTokenStorage('token'),
    dio: dio,
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final day = options.queryParameters['date'];
        if (options.method == 'PUT') {
          writes.add(options);
          if (staleRevision) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(requestOptions: options, statusCode: 409),
                type: DioExceptionType.badResponse,
              ),
            );
            return;
          }
          status = options.data['status'] as String;
        }
        const macros = {
          'calories': 100,
          'protein_g': 1,
          'carbs_g': 2,
          'fat_g': 3,
        };
        final data = switch (options.path) {
          '/meals' => {
            'date': day,
            'totals': macros,
            'entries': hasMeals
                ? [
                    {
                      'id': 3,
                      'date': day,
                      'quantity_g': 100,
                      'meal_type': 'lunch',
                      'food': {
                        'id': 2,
                        'name': 'Rice',
                        'source': 'custom',
                        ...macros,
                      },
                      'nutrition': macros,
                    },
                  ]
                : [],
            'meal_revision': _completeRevision,
            'completeness': status,
          },
          '/water' => {
            'date': day,
            'total_ml': 0,
            'goal_ml': 2000,
            'entries': [],
          },
          '/nutrition/readiness' => {
            'weight_days': 7,
            'complete_intake_days': 10,
            'incomplete_intake_days': 3,
            'unknown_intake_days': 15,
            'rule_codes': ['WEIGHT_COVERAGE_REQUIRED'],
          },
          _ => [],
        };
        handler.resolve(
          Response(requestOptions: options, data: data, statusCode: 200),
        );
      },
    ),
  );

  SharedPreferences.setMockInitialValues({'iron_coach_locale': language});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith(_User.new),
      sharedPreferencesProvider.overrideWithValue(prefs),
      apiClientProvider.overrideWithValue(client),
    ],
  );
  addTearDown(container.dispose);
  container.read(selectedNutritionDateProvider.notifier).previousDay();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        locale: Locale(language),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const NutritionScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (writes, date);
}

Future<void> _openStatus(WidgetTester tester, String tooltip) async {
  final menu = find.byTooltip(tooltip);
  await tester.ensureVisible(menu);
  await tester.tap(menu);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'complete requires an explicit confirmation of the displayed snapshot',
    (tester) async {
      final (writes, date) = await _showNutrition(
        tester,
        language: 'en',
        hasMeals: true,
      );
      expect(find.text('Unknown'), findsOneWidget);
      await _openStatus(tester, 'Change status');
      await tester.tap(find.text('Complete'));
      await tester.pumpAndSettle();
      expect(writes, isEmpty);
      await tester.tap(find.text('Confirm complete'));
      await tester.pumpAndSettle();
      expect(writes.single.path, '/nutrition/days/$date/completeness');
      expect(writes.single.headers['X-IronCoach-Account'], 5);
      expect(writes.single.data, {
        'status': 'complete',
        'meal_revision': _completeRevision,
        'today': formatIsoDate(DateTime.now()),
      });
      expect(find.text('Complete'), findsOneWidget);
    },
  );

  testWidgets(
    'empty Arabic day stays unknown until marked incomplete and shows data coverage',
    (tester) async {
      final (writes, _) = await _showNutrition(
        tester,
        language: 'ar',
        hasMeals: false,
      );
      await _openStatus(tester, 'تغيير الحالة');
      expect(find.text('مكتمل'), findsNothing);
      await tester.tap(find.text('غير مكتمل'));
      await tester.pumpAndSettle();
      expect(writes.single.data['status'], 'incomplete');
      final readiness = find.text('تحقّق من اكتمال البيانات السابقة');
      await tester.ensureVisible(readiness);
      await tester.tap(readiness);
      await tester.pumpAndSettle();
      expect(find.textContaining('15 غير محدّدة'), findsOneWidget);
      expect(find.textContaining('نحتاج إلى قياسات وزن'), findsOneWidget);
    },
  );

  testWidgets(
    'a stale snapshot refreshes the day without showing it complete',
    (tester) async {
      final (writes, _) = await _showNutrition(
        tester,
        language: 'en',
        hasMeals: true,
        staleRevision: true,
      );
      await _openStatus(tester, 'Change status');
      await tester.tap(find.text('Complete'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm complete'));
      await tester.pumpAndSettle();
      expect(writes, hasLength(1));
      expect(
        find.text('The meal log changed. Review it and try again.'),
        findsOneWidget,
      );
      expect(find.text('Complete'), findsNothing);
      expect(find.text('Unknown'), findsOneWidget);
    },
  );
}
