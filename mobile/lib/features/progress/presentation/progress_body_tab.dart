import 'package:iron_coach/core/metric_limits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/numeric_input.dart';
import '../../../core/widgets/iron_empty_message.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/nutrition_history_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/utils/nutrition_targets.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/body_weight.dart';
import '../../../data/models/stats.dart';
import '../../../data/repositories/guest_catalog_data.dart';
import '../../../data/repositories/workout_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../workouts/presentation/workout_widgets.dart';
import '../application/progress_providers.dart';
import 'progress_widgets.dart';

enum _ActivityFactor {
  sedentary(1.2),
  moderate(1.55),
  active(1.725);

  const _ActivityFactor(this.multiplier);
  final double multiplier;
}

/// Progress `Body` tab: bodyweight history and trend chart
/// and clean fitness calculators (`1RM`, `BMI`, and estimated baseline calories).
class ProgressBodyTab extends ConsumerWidget {
  const ProgressBodyTab({super.key, required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        _BodyWeightLogCard(strings: strings),
        const SizedBox(height: 14),
        _FitnessCalculatorsSection(strings: strings),
      ],
    );
  }
}

class _BodyWeightLogCard extends ConsumerStatefulWidget {
  const _BodyWeightLogCard({required this.strings});

  final AppStrings strings;

  @override
  ConsumerState<_BodyWeightLogCard> createState() => _BodyWeightLogCardState();
}

class _BodyWeightLogCardState extends ConsumerState<_BodyWeightLogCard> {
  AppStrings get strings => widget.strings;
  bool _showAll = false;
  bool _syncing = false;

  (int?, String) _account() =>
      (ref.read(authProvider).user?.id, ref.read(apiClientProvider).baseUrl);

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _syncHistory() async {
    final account = _account();
    setState(() => _syncing = true);
    try {
      final consent = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.syncWeightHistory),
          content: Text(strings.syncWeightHistoryBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.syncWeightHistory),
            ),
          ],
        ),
      );
      if (!mounted || consent != true || _account() != account) return;
      await ref.read(bodyWeightProvider.notifier).refresh(importLegacy: true);
      if (mounted) ref.invalidate(bodyWeightHistoryProvider);
    } catch (_) {
      if (mounted && _account() == account) {
        _message(strings.weightHistorySyncError);
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _confirmDeleteWeight(
    BuildContext context,
    BodyWeightEntry entry,
  ) async {
    final account = _account();
    final weightLabel = formatWeightValue(entry.weightKg);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.subtleBorder),
        ),
        title: Text(
          strings.deleteWeightTitle,
          style: Theme.of(
            dialogContext,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        content: Text(
          strings.deleteWeightConfirmBody(entry.date, weightLabel),
          style: Theme.of(
            dialogContext,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              strings.cancel,
              style: const TextStyle(color: AppColors.offWhite),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              strings.delete,
              style: const TextStyle(
                color: AppColors.errorRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || _account() != account) return;
    try {
      await ref.read(bodyWeightProvider.notifier).deleteEntry(entry.id);
      if (mounted && _account() == account) {
        _message(strings.weightDeletedMessage);
      }
    } catch (_) {
      if (mounted && _account() == account) {
        _message(strings.weightHistorySyncError);
      }
    }
  }

  Future<void> _openLogWeightDialog(
    BuildContext context,
    double? initialWeight, {
    BodyWeightEntry? entry,
  }) async {
    final account = _account();
    final result = await showDialog<({double weight, DateTime date})>(
      context: context,
      builder: (_) => _LogWeightDialog(
        initialWeight: initialWeight,
        initialDate: entry == null ? null : DateTime.tryParse(entry.date),
        isEditing: entry != null,
        strings: strings,
      ),
    );
    if (result == null || !mounted || _account() != account) return;
    try {
      await ref
          .read(bodyWeightProvider.notifier)
          .logWeight(
            weightKg: result.weight,
            date: result.date,
            entryId: entry?.id,
          );
      if (!mounted || _account() != account) return;
      final date = formatStatsIsoDate(result.date);
      final savedLocally = ref
          .read(bodyWeightProvider)
          .any(
            (entry) => entry.date == date && entry.id.startsWith('pending:'),
          );
      SoundService.instance.playSuccess();
      _message(
        savedLocally ? strings.weightSavedOnDevice : strings.weightSavedMessage,
      );
    } catch (_) {
      if (mounted && _account() == account) {
        _message(strings.weightHistorySyncError);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final signedIn = ref.watch(authProvider.select((s) => s.isAuthenticated));
    final history = signedIn ? ref.watch(bodyWeightHistoryProvider) : null;
    final entries = ref.watch(bodyWeightProvider);
    final profileWeight = ref.watch(
      authProvider.select((s) => s.user?.weightKg),
    );
    final latest = entries.isNotEmpty ? entries.last : null;
    final previous = entries.length >= 2 ? entries[entries.length - 2] : null;
    final delta = (latest != null && previous != null)
        ? latest.weightKg - previous.weightKg
        : null;

    return IronCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.monitor_weight_outlined,
                color: AppColors.electricBlue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.bodyWeightLogTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IronButton(
                label: strings.logWeightButton,
                icon: Icons.add_rounded,
                height: 38,
                onPressed: isGuest
                    ? () => showGuestAuthGateModal(context, ref)
                    : () => _openLogWeightDialog(
                        context,
                        latest?.weightKg ?? profileWeight,
                      ),
              ),
            ],
          ),
          if (signedIn)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: _syncing || history?.isLoading == true
                    ? null
                    : _syncHistory,
                icon: const Icon(Icons.sync),
                label: Text(strings.syncWeightHistory),
              ),
            ),
          const SizedBox(height: 14),
          if (entries.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.nearBlack,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.subtleBorder),
              ),
              child: Column(
                children: [
                  IronEmptyMessage(
                    title: strings.bodyWeightEmptyTitle,
                    hint: strings.bodyWeightEmptySubtitle,
                  ),
                ],
              ),
            )
          else ...[
            Row(
              children: [
                Text(
                  strings.latestWeightLabel,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.secondaryGray,
                  ),
                ),
                const SizedBox(width: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${formatWeightValue(latest!.weightKg)} ${strings.unitKg}',
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.electricBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (delta != null) ...[
                  const SizedBox(width: 10),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.nearBlack,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.subtleBorder),
                      ),
                      child: Text(
                        '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} ${strings.unitKg}',
                        style: textTheme.labelSmall?.copyWith(
                          color: delta == 0
                              ? AppColors.secondaryGray
                              : AppColors.kiwiLime,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            BodyWeightTrendChart(entries: entries, strings: strings),
            const SizedBox(height: 12),
            for (final entry in entries.reversed.take(
              _showAll ? entries.length : 4,
            )) ...[
              _WeightEntryRow(
                entry: entry,
                strings: strings,
                onEdit: entry.id.startsWith('server:')
                    ? () => _openLogWeightDialog(
                        context,
                        entry.weightKg,
                        entry: entry,
                      )
                    : null,
                onDelete: () => _confirmDeleteWeight(context, entry),
              ),
              const SizedBox(height: 6),
            ],
            if (entries.length > 4)
              TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                child: Text(
                  _showAll
                      ? strings.hideWeightHistory
                      : strings.showWeightHistory,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _WeightEntryRow extends StatelessWidget {
  const _WeightEntryRow({
    required this.entry,
    required this.strings,
    required this.onDelete,
    required this.onEdit,
  });

  final BodyWeightEntry entry;
  final AppStrings strings;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Row(
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              entry.date,
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
          ),
          const Spacer(),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '${formatWeightValue(entry.weightKg)} ${strings.unitKg}',
              style: textTheme.labelLarge?.copyWith(
                color: AppColors.offWhite,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (onEdit != null)
            IconButton(
              tooltip: strings.editWeight,
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              color: AppColors.secondaryGray,
              visualDensity: VisualDensity.compact,
            ),
          IconButton(
            tooltip: strings.delete,
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            color: AppColors.secondaryGray,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _FitnessCalculatorsSection extends ConsumerStatefulWidget {
  const _FitnessCalculatorsSection({required this.strings});

  final AppStrings strings;

  @override
  ConsumerState<_FitnessCalculatorsSection> createState() =>
      _FitnessCalculatorsSectionState();
}

class _FitnessCalculatorsSectionState
    extends ConsumerState<_FitnessCalculatorsSection> {
  final _oneRmFormKey = GlobalKey<FormState>();
  final _liftWeightController = TextEditingController(text: '80');
  final _liftRepsController = TextEditingController(text: '5');
  String _formula = 'epley';
  bool _isCalculating1Rm = false;
  OneRMResult? _oneRmResult;
  String? _oneRmError;

  final _bmiWeightController = TextEditingController();
  final _bmiHeightController = TextEditingController();
  bool _bmiInitialized = false;

  _ActivityFactor _activityFactor = _ActivityFactor.moderate;

  @override
  void dispose() {
    _liftWeightController.dispose();
    _liftRepsController.dispose();
    _bmiWeightController.dispose();
    _bmiHeightController.dispose();
    super.dispose();
  }

  Future<void> _calculate1Rm(AppStrings strings) async {
    if (_isCalculating1Rm) return;
    if (!(_oneRmFormKey.currentState?.validate() ?? false)) return;

    final weightKg = double.parse(_liftWeightController.text.trim());
    final reps = int.parse(_liftRepsController.text.trim());

    if (ref.read(authProvider).isGuest) {
      setState(() {
        _oneRmError = null;
        _oneRmResult = GuestCatalogData.calculateOneRm(
          weightKg: weightKg,
          reps: reps,
          formula: _formula,
        );
      });
      return;
    }

    setState(() {
      _isCalculating1Rm = true;
      _oneRmError = null;
    });

    try {
      final result = await ref
          .read(workoutRepositoryProvider)
          .calculateOneRm(weightKg: weightKg, reps: reps, formula: _formula);
      if (mounted) {
        setState(() => _oneRmResult = result);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _oneRmError = e.localizedMessage(strings));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _oneRmError = strings.errorForStatus(null));
      }
    } finally {
      if (mounted) {
        setState(() => _isCalculating1Rm = false);
      }
    }
  }

  ({double bmi, String label, Color color})? _computeBmi(AppStrings strings) {
    final w = double.tryParse(_bmiWeightController.text.trim());
    final hCm = double.tryParse(_bmiHeightController.text.trim());
    if (w == null ||
        hCm == null ||
        !MetricLimits.bodyWeight(w) ||
        !MetricLimits.height(hCm)) {
      return null;
    }
    final hM = hCm / 100.0;
    final bmi = w / (hM * hM);
    if (bmi < 18.5) {
      return (
        bmi: bmi,
        label: strings.bmiUnderweight,
        color: AppColors.electricBlue,
      );
    }
    if (bmi < 25.0) {
      return (bmi: bmi, label: strings.bmiNormal, color: AppColors.kiwiLime);
    }
    if (bmi < 30.0) {
      return (
        bmi: bmi,
        label: strings.bmiOverweight,
        color: AppColors.offWhite,
      );
    }
    return (bmi: bmi, label: strings.bmiObese, color: AppColors.errorRed);
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final textTheme = Theme.of(context).textTheme;
    final user = ref.watch(authProvider.select((s) => s.user));
    final bodyWeights = ref.watch(bodyWeightProvider);
    final latestBodyWeight = bodyWeights.isNotEmpty
        ? bodyWeights.last.weightKg
        : user?.weightKg;

    if (!_bmiInitialized) {
      _bmiInitialized = true;
      if (latestBodyWeight != null) {
        _bmiWeightController.text = formatWeightValue(latestBodyWeight);
      }
      if (user?.heightCm != null) {
        _bmiHeightController.text = formatWeightValue(user!.heightCm!);
      }
    }

    final bmiResult = _computeBmi(strings);
    final calorieTargets = NutritionTargetsCalculator.calculate(
      user: user,
      latestBodyWeightKg: ref.watch(calorieCalculatorWeightProvider),
      activityMultiplier: _activityFactor.multiplier,
    );
    final canEstimateCalories = calorieTargets != null;
    final int bmr = calorieTargets?.bmr ?? 0;
    final int maintenance = calorieTargets?.maintenanceCalories ?? 0;
    final int goalTarget = calorieTargets?.calorieTarget ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          strings.fitnessCalculatorsTitle,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        // 1. BMI Calculator
        IronCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.bmiCalculatorTitle,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _bmiWeightController,
                      onChanged: (_) => setState(() {}),
                      textDirection: TextDirection.ltr,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [NumericInput()],
                      decoration: InputDecoration(
                        errorMaxLines: 4,
                        errorText:
                            _bmiWeightController.text.isNotEmpty &&
                                !MetricLimits.bodyWeight(
                                  double.tryParse(
                                    _bmiWeightController.text.trim(),
                                  ),
                                )
                            ? strings.weightValidationError
                            : null,
                        labelText: '${strings.weightLabel} (${strings.unitKg})',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _bmiHeightController,
                      onChanged: (_) => setState(() {}),
                      textDirection: TextDirection.ltr,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: const [NumericInput()],
                      decoration: InputDecoration(
                        errorMaxLines: 4,
                        errorText:
                            _bmiHeightController.text.isNotEmpty &&
                                !MetricLimits.height(
                                  double.tryParse(
                                    _bmiHeightController.text.trim(),
                                  ),
                                )
                            ? strings.heightValidationError
                            : null,
                        labelText: '${strings.heightLabel} (${strings.unitCm})',
                      ),
                    ),
                  ),
                ],
              ),
              if (bmiResult != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.nearBlack,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: bmiResult.color.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          bmiResult.bmi.toStringAsFixed(1),
                          style: textTheme.headlineSmall?.copyWith(
                            color: bmiResult.color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: bmiResult.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          bmiResult.label,
                          style: textTheme.labelMedium?.copyWith(
                            color: bmiResult.color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // 2. Baseline Calories Estimator
        IronCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.baselineCaloriesTitle,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                strings.baselineCaloriesSubtitle,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryGray,
                ),
              ),
              const SizedBox(height: 12),
              if (!canEstimateCalories)
                Text(
                  strings.completeProfileForEstimate,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.electricBlue,
                  ),
                )
              else ...[
                Row(
                  children: [
                    for (final factor in _ActivityFactor.values) ...[
                      if (factor != _ActivityFactor.sedentary)
                        const SizedBox(width: 8),
                      Expanded(
                        child: _CalcChip(
                          label: switch (factor) {
                            _ActivityFactor.sedentary =>
                              strings.activitySedentary,
                            _ActivityFactor.moderate =>
                              strings.activityModerate,
                            _ActivityFactor.active => strings.activityActive,
                          },
                          selected: _activityFactor == factor,
                          onTap: () => setState(() => _activityFactor = factor),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ActivitySummaryTile(
                        label: strings.bmrLabel,
                        value: '$bmr ${strings.unitKcal}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ActivitySummaryTile(
                        label: strings.maintenanceCaloriesLabel,
                        value: '$maintenance ${strings.unitKcal}',
                        accentColor: AppColors.electricBlue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ActivitySummaryTile(
                        label: strings.goalCaloriesLabel,
                        value: '$goalTarget ${strings.unitKcal}',
                        accentColor: AppColors.kiwiLime,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // 3. 1RM Calculator (`GET /tools/1rm`)
        IronCard(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _oneRmFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.oneRmCalculatorTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (_oneRmError != null) ...[
                  IronErrorBanner(message: _oneRmError!),
                  const SizedBox(height: 10),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _liftWeightController,
                        enabled: !_isCalculating1Rm,
                        onChanged: (_) => setState(() {
                          _oneRmResult = null;
                          _oneRmError = null;
                        }),
                        textDirection: TextDirection.ltr,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [NumericInput()],
                        validator: (v) {
                          final parsed = double.tryParse(v?.trim() ?? '');
                          if (parsed == null || !MetricLimits.load(parsed)) {
                            return strings.weightRangeError;
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          errorMaxLines: 4,
                          labelText: strings.weightKgInputLabel,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _liftRepsController,
                        enabled: !_isCalculating1Rm,
                        onChanged: (_) => setState(() {
                          _oneRmResult = null;
                          _oneRmError = null;
                        }),
                        textDirection: TextDirection.ltr,
                        keyboardType: TextInputType.number,
                        inputFormatters: const [NumericInput()],
                        validator: (v) {
                          final parsed = int.tryParse(v?.trim() ?? '');
                          if (parsed == null || parsed < 1 || parsed > 30) {
                            return strings.repsRangeError;
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          errorMaxLines: 4,
                          labelText: strings.repsInputLabel,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _CalcChip(
                        label: strings.formulaEpley,
                        selected: _formula == 'epley',
                        onTap: () => setState(() {
                          if (_isCalculating1Rm) return;
                          _formula = 'epley';
                          _oneRmResult = null;
                          _oneRmError = null;
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _CalcChip(
                        label: strings.formulaBrzycki,
                        selected: _formula == 'brzycki',
                        onTap: () => setState(() {
                          if (_isCalculating1Rm) return;
                          _formula = 'brzycki';
                          _oneRmResult = null;
                          _oneRmError = null;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                IronButton(
                  label: strings.calculateOneRmButton,
                  icon: Icons.calculate_rounded,
                  expanded: true,
                  isLoading: _isCalculating1Rm,
                  onPressed: () => _calculate1Rm(strings),
                ),
                if ((_oneRmResult?.reps ?? 0) > 10)
                  Text(strings.highRepWarning),
                if (_oneRmResult != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.nearBlack,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.kiwiLime.withValues(alpha: 0.5),
                      ),
                      boxShadow: IronGlow.highlight,
                    ),
                    child: Row(
                      children: [
                        Text(
                          strings.estimatedOneRmLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                        const Spacer(),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            '${_oneRmResult!.estimated1rmKg.toStringAsFixed(1)} ${strings.unitKg}',
                            style: textTheme.titleLarge?.copyWith(
                              color: AppColors.kiwiLime,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CalcChip extends StatelessWidget {
  const _CalcChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IronTactile(
      pressedScale: 0.95,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.kiwiLime : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected ? AppColors.nearBlack : AppColors.offWhite,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LogWeightDialog extends StatefulWidget {
  const _LogWeightDialog({
    required this.initialWeight,
    required this.strings,
    this.initialDate,
    this.isEditing = false,
  });

  final double? initialWeight;
  final DateTime? initialDate;
  final bool isEditing;
  final AppStrings strings;

  @override
  State<_LogWeightDialog> createState() => _LogWeightDialogState();
}

class _LogWeightDialogState extends State<_LogWeightDialog> {
  late final TextEditingController _controller;
  final _formKey = GlobalKey<FormState>();
  var _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    if (_selectedDate.isAfter(DateTime.now())) _selectedDate = DateTime.now();
    _controller = TextEditingController(
      text: widget.initialWeight != null
          ? formatWeightValue(widget.initialWeight!)
          : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _normalizeWeight(String value) =>
      value.trim().replaceAllMapped(RegExp('[٠-٩۰-۹٫,]'), (match) {
        final code = match[0]!.codeUnitAt(0);
        if (code == 0x066B || code == 0x002C) return '.';
        return (code - (code >= 0x06F0 ? 0x06F0 : 0x0660)).toString();
      });

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      final weight = double.tryParse(_normalizeWeight(_controller.text));
      if (weight != null) {
        Navigator.of(context).pop((weight: weight, date: _selectedDate));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    return AlertDialog(
      scrollable: true,
      backgroundColor: AppColors.charcoal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.subtleBorder),
      ),
      title: Text(
        widget.isEditing ? strings.editWeight : strings.logWeightButton,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _controller,
              autofocus: true,
              textDirection: TextDirection.ltr,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: const [NumericInput()],
              validator: (v) {
                final parsed = double.tryParse(_normalizeWeight(v ?? ''));
                if (!MetricLimits.bodyWeight(parsed)) {
                  return strings.weightValidationError;
                }
                return null;
              },
              decoration: InputDecoration(
                errorMaxLines: 4,
                labelText: strings.weightKgInputLabel,
                hintText: '78.5',
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: _selectedDate.isBefore(DateTime(2020))
                      ? _selectedDate
                      : DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (picked != null && mounted) {
                  setState(() => _selectedDate = picked);
                }
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.nearBlack,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.subtleBorder),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: AppColors.kiwiLime,
                    ),
                    const SizedBox(width: 8),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        formatStatsIsoDate(_selectedDate),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            strings.cancel,
            style: const TextStyle(color: AppColors.offWhite),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            strings.save,
            style: const TextStyle(
              color: AppColors.kiwiLime,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
