import 'package:iron_coach/core/metric_limits.dart';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../data/models/body_weight.dart';
import '../../../data/repositories/bodyweight_repository.dart';
import '../../../data/repositories/local_body_weight_repository.dart';
import '../../auth/application/auth_provider.dart';

typedef _Scope = ({int id, String email, String server});
final _random = Random.secure();

final bodyWeightProvider =
    NotifierProvider<BodyWeightNotifier, List<BodyWeightEntry>>(
      BodyWeightNotifier.new,
    );

/// Loads server history when Progress is opened. Legacy uploads require an
/// explicit action because their old storage key only identifies an email.
final bodyWeightHistoryProvider = FutureProvider.autoDispose<void>((ref) {
  ref.watch(authProvider.select((auth) => auth.user?.id));
  ref.watch(apiClientProvider);
  return ref.read(bodyWeightProvider.notifier).refresh();
});

String _localKey(_Scope scope, String bucket) =>
    LocalBodyWeightRepository.historyScope(
      bucket,
      scope.server,
      scope.id,
      scope.email,
    );

/// Keep the existing calculator input stable across weight-history imports
/// and new measurements. Editing profile weight still changes the input.
final calorieCalculatorWeightProvider = Provider<double?>((ref) {
  final user = ref.watch(authProvider.select((auth) => auth.user));
  if (user == null) return null;
  final server = ref.watch(apiClientProvider).baseUrl;
  final local = ref.watch(localBodyWeightRepositoryProvider);
  final scope = LocalBodyWeightRepository.historyScope(
    'target',
    server,
    user.id,
    user.email,
  );
  return local.legacyTargetWeight(scope, user.email, user.weightKg);
});

class BodyWeightNotifier extends Notifier<List<BodyWeightEntry>> {
  _Scope? _scope;
  Future<void> _tail = Future.value();

  @override
  List<BodyWeightEntry> build() {
    final auth = ref.watch(
      authProvider.select((value) => value.isAuthenticated ? value.user : null),
    );
    final client = ref.watch(apiClientProvider);
    ref.onDispose(() => _scope = null);
    if (auth == null) return const [];
    final scope = (id: auth.id, email: auth.email, server: client.baseUrl);
    _scope = scope;
    final local = ref.watch(localBodyWeightRepositoryProvider);
    final legacy = local.loadSync(userScope: scope.email);
    if (legacy == null) {
      Future<void>.microtask(
        () => _schedule((scope) async {
          await _showLocal(scope, local);
        }),
      ).catchError((Object _) {});
    }
    return _merge(
      local.loadSync(userScope: _localKey(scope, 'cache')) ?? [],
      local.loadSync(userScope: _localKey(scope, 'pending')) ?? [],
      legacy ?? [],
    );
  }

  Future<void> _schedule(Future<void> Function(_Scope scope) action) {
    final scope = _scope;
    if (scope == null) return Future.value();
    final work = _tail.then((_) async {
      if (!_isCurrent(scope)) return;
      await ref
          .read(localBodyWeightRepositoryProvider)
          .preserveLegacyTargetWeight(
            _localKey(scope, 'target'),
            scope.email,
            ref.read(authProvider).user?.weightKg,
          );
      if (_isCurrent(scope)) await action(scope);
    });
    _tail = work.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return work;
  }

  bool _isCurrent(_Scope scope) =>
      _scope == scope &&
      ref.read(authProvider).isAuthenticated &&
      ref.read(authProvider).user?.id == scope.id &&
      ref.read(authProvider).user?.email == scope.email &&
      ref.read(apiClientProvider).baseUrl == scope.server;

  String _legacyId(BodyWeightEntry entry) => 'legacy:${entry.id}';

  bool _canImport(BodyWeightEntry entry) {
    final day = DateTime.tryParse(entry.date);
    return day != null &&
        entry.date.compareTo(_formatDate(DateTime.now())) <= 0 &&
        _formatDate(day) == entry.date &&
        MetricLimits.bodyWeight(entry.weightKg);
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  List<BodyWeightEntry> _merge(
    List<BodyWeightEntry> cache,
    List<BodyWeightEntry> pending,
    List<BodyWeightEntry> legacy,
  ) {
    final byValue = <(String, double), BodyWeightEntry>{
      for (final entry in legacy)
        (entry.date, entry.weightKg): BodyWeightEntry(
          id: _legacyId(entry),
          date: entry.date,
          weightKg: entry.weightKg,
        ),
      for (final entry in pending) (entry.date, entry.weightKg): entry,
      for (final entry in cache) (entry.date, entry.weightKg): entry,
    };
    return byValue.values.toList()..sort((a, b) {
      final date = a.date.compareTo(b.date);
      if (date != 0) return date;
      if (a.id.startsWith('server:') && b.id.startsWith('server:')) {
        return int.parse(
          a.id.substring(7),
        ).compareTo(int.parse(b.id.substring(7)));
      }
      return a.id.compareTo(b.id);
    });
  }

  Future<void> _showLocal(_Scope scope, LocalBodyWeightRepository local) async {
    final cache = await local.listEntries(userScope: _localKey(scope, 'cache'));
    final pending = await local.listEntries(
      userScope: _localKey(scope, 'pending'),
    );
    final legacy = await local.listEntries(userScope: scope.email);
    if (_isCurrent(scope)) state = _merge(cache, pending, legacy);
  }

  Future<void> refresh({bool importLegacy = false}) =>
      _schedule((scope) => _sync(scope, importLegacy: importLegacy));

  Future<void> _sync(_Scope scope, {bool importLegacy = false}) async {
    final local = ref.read(localBodyWeightRepositoryProvider);
    final remote = ref.read(bodyweightRepositoryProvider);
    final pendingKey = _localKey(scope, 'pending');
    final pending = await local.listEntries(userScope: pendingKey);
    final legacy = importLegacy
        ? await local.listEntries(userScope: scope.email)
        : const <BodyWeightEntry>[];
    if (!_isCurrent(scope)) return;

    final candidates = {
      for (final entry in pending)
        if (_canImport(entry)) entry.id: entry,
      for (final entry in legacy)
        if (_canImport(entry) &&
            entry.id.isNotEmpty &&
            _legacyId(entry).length <= 100)
          _legacyId(entry): entry,
    };
    final acknowledged = <String>{};
    final keys = candidates.keys.toList();
    for (var start = 0; start < keys.length; start += 180) {
      if (!_isCurrent(scope)) return;
      final batch = keys.skip(start).take(180);
      acknowledged.addAll(
        await remote.importEntries(scope.id, scope.server, {
          for (final key in batch) key: candidates[key]!,
        }),
      );
    }

    if (!_isCurrent(scope)) return;
    final serverHistory = await remote.list(scope.id, scope.server);
    if (!_isCurrent(scope)) return;
    await local.replaceEntries(
      serverHistory,
      userScope: _localKey(scope, 'cache'),
    );
    if (!_isCurrent(scope)) return;
    if (pending.any((entry) => acknowledged.contains(entry.id))) {
      await local.replaceEntries(
        pending.where((entry) => !acknowledged.contains(entry.id)).toList(),
        userScope: pendingKey,
      );
    }
    if (legacy.any((entry) => acknowledged.contains(_legacyId(entry)))) {
      await local.removeMatchingEntries(
        legacy.where((entry) => acknowledged.contains(_legacyId(entry))),
        userScope: scope.email,
      );
    }
    await _showLocal(scope, local);
  }

  Future<void> logWeight({
    required double weightKg,
    DateTime? date,
    String? entryId,
  }) => _schedule((scope) async {
    final local = ref.read(localBodyWeightRepositoryProvider);
    final pendingKey = _localKey(scope, 'pending');
    if (!MetricLimits.bodyWeight(weightKg) ||
        _formatDate(
              date ?? DateTime.now(),
            ).compareTo(_formatDate(DateTime.now())) >
            0) {
      throw ArgumentError('Invalid body weight or date');
    }
    final entry = BodyWeightEntry(
      id:
          entryId ??
          'pending:${DateTime.now().microsecondsSinceEpoch}:${_random.nextInt(1 << 30)}',
      date: _formatDate(date ?? DateTime.now()),
      weightKg: double.parse(weightKg.toStringAsFixed(2)),
    );

    if (entryId != null) {
      if (!entryId.startsWith('server:')) {
        throw StateError('Sync the measurement before editing');
      }
      await ref
          .read(bodyweightRepositoryProvider)
          .update(scope.id, scope.server, entry);
      await _sync(scope);
      return;
    }

    final pending = await local.listEntries(userScope: pendingKey);
    if (!_isCurrent(scope)) return;
    await local.replaceEntries([...pending, entry], userScope: pendingKey);
    await _showLocal(scope, local);

    try {
      await _sync(scope);
    } on ApiException {
      // The persisted queue remains available after offline/older-server errors.
    }
  });

  Future<void> deleteEntry(String id) => _schedule((scope) async {
    final local = ref.read(localBodyWeightRepositoryProvider);
    if (id.startsWith('server:')) {
      await ref
          .read(bodyweightRepositoryProvider)
          .delete(scope.id, scope.server, id);
      if (!_isCurrent(scope)) return;
      final key = _localKey(scope, 'cache');
      final cached = await local.listEntries(userScope: key);
      final deleted = cached.where((entry) => entry.id == id).firstOrNull;
      await local.replaceEntries(
        cached.where((entry) => entry.id != id).toList(),
        userScope: key,
      );
      if (deleted != null) {
        // Remove a matching legacy copy that was hidden by the server record.
        final legacy = await local.listEntries(userScope: scope.email);
        await local.removeMatchingEntries(
          legacy.where(
            (entry) =>
                entry.date == deleted.date &&
                entry.weightKg == deleted.weightKg,
          ),
          userScope: scope.email,
        );
      }
    } else if (id.startsWith('legacy:')) {
      final legacy = await local.listEntries(userScope: scope.email);
      await local.removeMatchingEntries(
        legacy.where((entry) => _legacyId(entry) == id),
        userScope: scope.email,
      );
    } else {
      final key = _localKey(scope, 'pending');
      final pending = await local.listEntries(userScope: key);
      final entry = pending.where((item) => item.id == id).firstOrNull;
      if (entry == null) return;
      await _sync(scope);
      if (!_isCurrent(scope)) return;
      final synced = state
          .where(
            (item) =>
                item.id.startsWith('server:') &&
                item.date == entry.date &&
                item.weightKg == entry.weightKg,
          )
          .firstOrNull;
      if (synced != null) {
        final remote = ref.read(bodyweightRepositoryProvider);
        await remote.delete(scope.id, scope.server, synced.id);
        await _sync(scope);
      }
    }
    await _showLocal(scope, local);
  });
}
