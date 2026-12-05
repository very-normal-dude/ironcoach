import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/data/models/user.dart';
import 'package:iron_coach/features/auth/application/auth_provider.dart';
import 'package:iron_coach/features/progress/application/body_weight_provider.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => _account(1, 'one@example.com', 73);

  AuthState _account(int id, String email, double weight) => AuthState(
    status: AuthStatus.authenticated,
    user: User(id: id, email: email, weightKg: weight),
  );

  void switchAccount() => state = _account(2, 'two@example.com', 68);
  void changeProfileWeight() => state = _account(1, 'one@example.com', 76);
}

class _FakeHistory {
  final requests = <RequestOptions>[];
  final readings = <int, List<Map<String, dynamic>>>{};
  final receipts = <int, Set<String>>{};
  bool failAfterImport = false;
  bool offline = false;
  Completer<void>? importStarted;
  Completer<void>? releaseImport;
  int _id = 10;

  ApiClient createClient() {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
    final client = ApiClient(
      tokenStorage: InMemoryTokenStorage('test-token'),
      dio: dio,
    );
    dio.interceptors.add(InterceptorsWrapper(onRequest: _handle));
    return client;
  }

  Future<void> _handle(
    RequestOptions request,
    RequestInterceptorHandler handler,
  ) async {
    requests.add(request);
    expect(request.headers['Authorization'], 'Bearer test-token');
    final account = request.headers['X-IronCoach-Account'] as int;
    final rows = readings.putIfAbsent(account, () => []);
    final imported = receipts.putIfAbsent(account, () => {});
    void unavailable() => handler.reject(
      DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
      ),
    );
    void answer(dynamic data) => handler.resolve(
      Response(requestOptions: request, data: data, statusCode: 200),
    );

    if (offline) {
      unavailable();
      return;
    }
    if (request.path == '/bodyweights/import') {
      final entries = (request.data as List).cast<Map<String, dynamic>>();
      for (final entry in entries) {
        final sourceId = entry['source_id'] as String;
        if (imported.add(sourceId) &&
            !rows.any(
              (row) =>
                  row['date'] == entry['date'] &&
                  row['weight_kg'] == entry['weight_kg'],
            )) {
          rows.add({
            'id': _id++,
            'date': entry['date'],
            'weight_kg': entry['weight_kg'],
          });
        }
      }
      importStarted?.complete();
      await releaseImport?.future;
      if (failAfterImport) {
        failAfterImport = false;
        unavailable();
      } else {
        answer({
          'acknowledged': entries.map((entry) => entry['source_id']).toList(),
        });
      }
    } else if (request.path == '/bodyweights') {
      answer(rows.map((row) => {...row}).toList());
    } else {
      final id = int.parse(request.path.split('/').last);
      if (request.method == 'PUT') {
        final row = rows.firstWhere((row) => row['id'] == id);
        row.addAll(request.data as Map<String, dynamic>);
        answer({...row});
      } else {
        rows.removeWhere((row) => row['id'] == id);
        answer(null);
      }
    }
  }
}

Future<(ProviderContainer, SharedPreferences)> _setup(_FakeHistory api) async {
  SharedPreferences.setMockInitialValues({
    'iron_coach_body_weight_v1_one@example.com':
        '[{"id":"old1","date":"2025-01-02","weight_kg":70.5}]',
    'iron_coach_body_weight_v1_two@example.com':
        '[{"id":"other","date":"2025-01-02","weight_kg":65}]',
    'iron_coach_body_weight_v1':
        '[{"id":"unscoped","date":"2025-01-02","weight_kg":99}]',
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith(_Auth.new),
      apiClientProvider.overrideWithValue(api.createClient()),
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
  );
  addTearDown(container.dispose);
  return (container, prefs);
}

void main() {
  test(
    'legacy import is opt-in, retries safely and keeps same-date conflicts',
    () async {
      final api = _FakeHistory()
        ..readings[1] = [
          {'id': 5, 'date': '2025-01-02', 'weight_kg': 71},
        ];
      final (container, prefs) = await _setup(api);
      final weights = container.read(bodyWeightProvider.notifier);
      expect(container.read(calorieCalculatorWeightProvider), 70.5);

      await weights.refresh();
      expect(api.requests.map((request) => request.path), ['/bodyweights']);
      expect(
        container.read(bodyWeightProvider).map((entry) => entry.weightKg),
        unorderedEquals([70.5, 71]),
      );

      api.failAfterImport = true;
      await expectLater(
        weights.refresh(importLegacy: true),
        throwsA(isA<ApiException>()),
      );
      expect(
        prefs.getString('iron_coach_body_weight_v1_one@example.com'),
        contains('old1'),
      );
      expect(api.readings[1], hasLength(2));

      await weights.refresh(importLegacy: true);
      await weights.refresh(importLegacy: true);
      expect(api.readings[1], hasLength(2));
      expect(
        prefs.getString('iron_coach_body_weight_v1_one@example.com'),
        '[]',
      );
      expect(
        prefs.getString('iron_coach_body_weight_v1_two@example.com'),
        contains('other'),
      );
      expect(
        prefs.getString('iron_coach_body_weight_v1'),
        contains('unscoped'),
      );
      expect(container.read(calorieCalculatorWeightProvider), 70.5);

      (container.read(authProvider.notifier) as _Auth).changeProfileWeight();
      expect(container.read(calorieCalculatorWeightProvider), isNull);
    },
  );

  test(
    'offline records survive restart and cloud update and deletion stay scoped',
    () async {
      final api = _FakeHistory()..offline = true;
      final (container, prefs) = await _setup(api);
      final date = DateTime(2025, 1, 3);
      await container
          .read(bodyWeightProvider.notifier)
          .logWeight(weightKg: 80, date: date);
      expect(
        container.read(bodyWeightProvider).last.id,
        startsWith('pending:'),
      );

      final restarted = ProviderContainer(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          apiClientProvider.overrideWithValue(api.createClient()),
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
      );
      addTearDown(restarted.dispose);
      final weights = restarted.read(bodyWeightProvider.notifier);
      expect(restarted.read(bodyWeightProvider).last.weightKg, 80);
      api.offline = false;
      await weights.refresh();
      final synced = restarted.read(bodyWeightProvider).last;
      expect(synced.id, startsWith('server:'));

      await weights.logWeight(weightKg: 81, date: date, entryId: synced.id);
      expect(api.readings[1]!.single['weight_kg'], 81);
      expect(restarted.read(calorieCalculatorWeightProvider), 70.5);
      await weights.deleteEntry(synced.id);
      expect(api.readings[1], isEmpty);

      (restarted.read(authProvider.notifier) as _Auth).switchAccount();
      expect(restarted.read(bodyWeightProvider).single.weightKg, 65);
      await weights.refresh();
      expect(api.requests.last.headers['X-IronCoach-Account'], 2);
      expect(api.readings[2], isEmpty);
    },
  );

  test(
    'an in-flight acknowledgment cannot clear or display another account’s weights',
    () async {
      final api = _FakeHistory()
        ..importStarted = Completer<void>()
        ..releaseImport = Completer<void>();
      final (container, prefs) = await _setup(api);
      final weights = container.read(bodyWeightProvider.notifier);
      final transfer = weights.refresh(importLegacy: true);
      await api.importStarted!.future;
      (container.read(authProvider.notifier) as _Auth).switchAccount();
      expect(container.read(bodyWeightProvider).single.weightKg, 65);
      api.releaseImport!.complete();
      await transfer;

      expect(api.requests.single.headers['X-IronCoach-Account'], 1);
      expect(api.readings[1]!.single['weight_kg'], 70.5);
      expect(api.readings[2], isNull);
      expect(container.read(bodyWeightProvider).single.weightKg, 65);
      expect(
        prefs.getString('iron_coach_body_weight_v1_one@example.com'),
        contains('old1'),
      );
      expect(
        prefs.getString('iron_coach_body_weight_v1_two@example.com'),
        contains('other'),
      );
    },
  );
}
