import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/nutrition_history_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/repositories/nutrition_history_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../application/nutrition_providers.dart';

class NutritionHistoryCard extends ConsumerStatefulWidget {
  const NutritionHistoryCard({
    super.key,
    required this.day,
    required this.strings,
    required this.accountId,
  });

  final DayMeals day;
  final AppStrings strings;
  final int accountId;

  @override
  ConsumerState<NutritionHistoryCard> createState() =>
      _NutritionHistoryCardState();
}

class _NutritionHistoryCardState extends ConsumerState<NutritionHistoryCard> {
  bool _saving = false;

  Future<void> _classify(String status) async {
    if (_saving) return;
    final day = widget.day;
    final strings = widget.strings;
    final accountId = widget.accountId;
    final server = ref.read(apiClientProvider).baseUrl;
    final revision = day.mealRevision;
    if (revision == null) return;

    if (status == 'complete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.confirmMealsTitle),
          content: Text(strings.confirmMealsBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.confirmMeals),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (!mounted ||
        ref.read(authProvider).user?.id != accountId ||
        ref.read(apiClientProvider).baseUrl != server) {
      return;
    }

    setState(() => _saving = true);
    try {
      await ref
          .read(nutritionHistoryRepositoryProvider)
          .setCompleteness(
            accountId: accountId,
            server: server,
            date: day.date,
            today: formatIsoDate(DateTime.now()),
            status: status,
            revision: revision,
          );
    } on ApiException catch (error) {
      if (mounted) {
        final message = error.isConflict
            ? strings.mealsChanged
            : strings.errorForStatus(error.statusCode);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) {
        ref.invalidate(dayMealsProvider(day.date));
        setState(() => _saving = false);
      }
    }
  }

  void _showReadiness() {
    final accountId = widget.accountId;
    final strings = widget.strings;
    final server = ref.read(apiClientProvider).baseUrl;
    final result = ref
        .read(nutritionHistoryRepositoryProvider)
        .readiness(
          accountId: accountId,
          server: server,
          today: formatIsoDate(DateTime.now()),
        );
    showDialog<void>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final currentId = ref.watch(
            authProvider.select((auth) => auth.user?.id),
          );
          final currentServer = ref.watch(apiClientProvider).baseUrl;
          return AlertDialog(
            title: Text(strings.historyReadiness),
            content: FutureBuilder<NutritionReadiness>(
              future: result,
              builder: (context, snapshot) {
                if (currentId != accountId ||
                    currentServer != server ||
                    snapshot.hasError) {
                  return Text(strings.errorForStatus(null));
                }
                final history = snapshot.data;
                if (history == null) return Text(strings.loading);
                return Text(
                  [
                    strings.readinessCoverage(
                      history.weightDays,
                      history.completeDays,
                      history.incompleteDays,
                      history.unknownDays,
                    ),
                    ...history.ruleCodes.map(strings.readinessRule),
                  ].join('\n\n'),
                );
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.cancel),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final strings = widget.strings;
    final today = formatIsoDate(DateTime.now());
    final isFuture = day.date.compareTo(today) > 0;
    final canComplete = day.date.compareTo(today) < 0 && day.entries.isNotEmpty;

    return IronCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.mealLogCompleteness,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(strings.completenessLabel(day.completeness)),
                  ],
                ),
              ),
              if (!isFuture)
                PopupMenuButton<String>(
                  enabled: !_saving,
                  tooltip: strings.changeMealStatus,
                  onSelected: _classify,
                  itemBuilder: (_) => [
                    if (canComplete)
                      PopupMenuItem(
                        value: 'complete',
                        child: Text(strings.completenessLabel('complete')),
                      ),
                    PopupMenuItem(
                      value: 'incomplete',
                      child: Text(strings.completenessLabel('incomplete')),
                    ),
                    PopupMenuItem(
                      value: 'unknown',
                      child: Text(strings.completenessLabel('unknown')),
                    ),
                  ],
                ),
            ],
          ),
          TextButton(
            onPressed: _showReadiness,
            child: Text(strings.historyReadiness),
          ),
        ],
      ),
    );
  }
}
