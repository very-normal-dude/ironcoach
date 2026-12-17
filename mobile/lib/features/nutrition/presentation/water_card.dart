import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/numeric_input.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../data/repositories/water_repository.dart';
import '../application/water_providers.dart';

class WaterCard extends ConsumerStatefulWidget {
  const WaterCard({super.key, required this.date, required this.strings});

  final String date;
  final AppStrings strings;

  @override
  ConsumerState<WaterCard> createState() => _WaterCardState();
}

class _WaterCardState extends ConsumerState<WaterCard> {
  bool _busy = false;
  String? _error;

  Future<void> _save(Future<void> Function(WaterRepository) change) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await change(ref.read(waterRepositoryProvider));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException
            ? error.localizedMessage(widget.strings)
            : widget.strings.errorForStatus(null);
      });
    } finally {
      if (mounted) {
        try {
          final provider = waterDayProvider(widget.date);
          ref.invalidate(provider);
          await ref.read(provider.future);
        } catch (_) {
          // The card displays refresh errors and offers a retry.
        }
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Future<void> _editGoal(int current) async {
    final goal = await showDialog<int>(
      context: context,
      builder: (context) =>
          _WaterGoalDialog(initialGoal: current, strings: widget.strings),
    );
    if (goal != null && mounted) {
      await _save((repository) => repository.setGoal(goal));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = waterDayProvider(widget.date);
    final water = ref.watch(provider);
    final strings = widget.strings;
    if (water.hasValue && water.value == null) return const SizedBox.shrink();

    return IronCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.water_drop_outlined, color: AppColors.kiwiLime),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.waterTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (water.valueOrNull case final day?)
                IconButton(
                  tooltip: strings.waterEditGoal,
                  onPressed: _busy ? null : () => _editGoal(day.goalMl),
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
          const SizedBox(height: 8),
          water.when(
            loading: () =>
                LinearProgressIndicator(semanticsLabel: strings.loading),
            error: (error, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  error is ApiException
                      ? error.localizedMessage(strings)
                      : strings.errorForStatus(null),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(provider),
                  child: Text(strings.waterRetry),
                ),
              ],
            ),
            data: (day) {
              if (day == null) return const SizedBox.shrink();
              final progress = (day.totalMl / day.goalMl).clamp(0.0, 1.0);
              final label = strings.waterProgress(day.totalMl, day.goalMl);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(liveRegion: true, child: Text(label)),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progress,
                    color: AppColors.kiwiLime,
                    semanticsLabel: strings.waterTitle,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _save(
                                (repository) =>
                                    repository.addGlass(widget.date),
                              ),
                        icon: const Icon(Icons.add),
                        label: Text(
                          strings.waterAddGlass(WaterRepository.glassMl),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: _busy || day.entries.isEmpty
                            ? null
                            : () => _save(
                                (repository) =>
                                    repository.remove(day.entries.first.id),
                              ),
                        child: Text(strings.waterRemoveLast),
                      ),
                    ],
                  ),
                  if (_busy)
                    LinearProgressIndicator(semanticsLabel: strings.loading),
                ],
              );
            },
          ),
          if (_error case final error?)
            Semantics(liveRegion: true, child: Text(error)),
        ],
      ),
    );
  }
}

class _WaterGoalDialog extends StatelessWidget {
  _WaterGoalDialog({required this.initialGoal, required this.strings});

  final int initialGoal;
  final AppStrings strings;
  final _form = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(strings.waterEditGoal),
    content: Form(
      key: _form,
      child: TextFormField(
        initialValue: initialGoal.toString(),
        inputFormatters: const [NumericInput()],
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: strings.waterGoalField),
        validator: (value) {
          final goal = int.tryParse(value?.trim() ?? '');
          if (goal == null ||
              goal < WaterRepository.minGoalMl ||
              goal > WaterRepository.maxGoalMl) {
            return strings.waterGoalRange(
              WaterRepository.minGoalMl,
              WaterRepository.maxGoalMl,
            );
          }
          return null;
        },
        onSaved: (value) => Navigator.of(context).pop(int.parse(value!.trim())),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(strings.cancel),
      ),
      FilledButton(
        onPressed: () {
          final form = _form.currentState!;
          if (form.validate()) form.save();
        },
        child: Text(strings.save),
      ),
    ],
  );
}
