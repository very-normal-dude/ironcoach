import '../../../core/l10n/numeric_input.dart';
import 'package:iron_coach/core/metric_limits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/stats.dart';
import '../../../data/repositories/guest_catalog_data.dart';
import '../../../data/repositories/workout_repository.dart';
import '../../auth/application/auth_provider.dart';
import 'workout_widgets.dart';

/// 1RM Calculator tab calling `GET /tools/1rm?weight_kg=&reps=&formula=`.
class OneRmCalculatorTab extends ConsumerStatefulWidget {
  const OneRmCalculatorTab({super.key});

  @override
  ConsumerState<OneRmCalculatorTab> createState() => _OneRmCalculatorTabState();
}

class _OneRmCalculatorTabState extends ConsumerState<OneRmCalculatorTab> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _repsController = TextEditingController();

  String _formula = 'epley';
  bool _isCalculating = false;
  bool _showFormulaGuide = true;
  String? _error;
  OneRMResult? _result;

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    super.dispose();
  }

  String? _validateWeight(String? value, AppStrings strings) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || !MetricLimits.load(parsed)) {
      return strings.weightRangeError;
    }
    return null;
  }

  String? _validateReps(String? value, AppStrings strings) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed < 1 || parsed > 30) {
      return strings.repsRangeError;
    }
    return null;
  }

  Future<void> _calculate(AppStrings strings) async {
    if (_isCalculating) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final weightKg = double.parse(_weightController.text.trim());
    final reps = int.parse(_repsController.text.trim());

    if (ref.read(authProvider).isGuest) {
      setState(() {
        _error = null;
        _result = GuestCatalogData.calculateOneRm(
          weightKg: weightKg,
          reps: reps,
          formula: _formula,
        );
      });
      return;
    }

    setState(() {
      _isCalculating = true;
      _error = null;
    });

    try {
      final result = await ref
          .read(workoutRepositoryProvider)
          .calculateOneRm(weightKg: weightKg, reps: reps, formula: _formula);
      if (mounted) {
        setState(() => _result = result);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e.localizedMessage(strings));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = strings.errorForStatus(null));
      }
    } finally {
      if (mounted) {
        setState(() => _isCalculating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IronCard(
            padding: const EdgeInsets.all(18),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    strings.oneRmCalculatorTitle,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.oneRmCalculatorSubtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) ...[
                    IronErrorBanner(message: _error!),
                    const SizedBox(height: 14),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _weightController,
                          onChanged: (_) => setState(() {
                            _result = null;
                            _error = null;
                          }),
                          enabled: !_isCalculating,
                          textDirection: TextDirection.ltr,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: const [NumericInput()],
                          validator: (v) => _validateWeight(v, strings),
                          decoration: InputDecoration(
                            errorMaxLines: 4,
                            labelText: strings.weightKgInputLabel,
                            hintText: '100',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _repsController,
                          onChanged: (_) => setState(() {
                            _result = null;
                            _error = null;
                          }),
                          enabled: !_isCalculating,
                          textDirection: TextDirection.ltr,
                          keyboardType: TextInputType.number,
                          inputFormatters: const [NumericInput()],
                          validator: (v) => _validateReps(v, strings),
                          decoration: InputDecoration(
                            errorMaxLines: 4,
                            labelText: strings.repsInputLabel,
                            hintText: '5',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          strings.formulaLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                      ),
                      IronTactile(
                        pressedScale: 0.95,
                        child: InkWell(
                          key: const ValueKey<String>(
                            'one_rm_formula_guide_toggle_chip',
                          ),
                          onTap: () {
                            SoundService.instance.playTap();
                            setState(
                              () => _showFormulaGuide = !_showFormulaGuide,
                            );
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: _showFormulaGuide
                                  ? AppColors.kiwiLime.withValues(alpha: 0.14)
                                  : AppColors.nearBlack,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: _showFormulaGuide
                                    ? AppColors.kiwiLime.withValues(alpha: 0.5)
                                    : AppColors.subtleBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 14,
                                  color: _showFormulaGuide
                                      ? AppColors.kiwiLime
                                      : AppColors.secondaryGray,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  strings.formulaGuideChip,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: _showFormulaGuide
                                        ? AppColors.kiwiLime
                                        : AppColors.offWhite,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _FormulaOption(
                          label: strings.formulaEpley,
                          selected: _formula == 'epley',
                          onTap: _isCalculating
                              ? null
                              : () {
                                  SoundService.instance.playTap();
                                  setState(() {
                                    _formula = 'epley';
                                    _result = null;
                                    _error = null;
                                  });
                                },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _FormulaOption(
                          label: strings.formulaBrzycki,
                          selected: _formula == 'brzycki',
                          onTap: _isCalculating
                              ? null
                              : () {
                                  SoundService.instance.playTap();
                                  setState(() {
                                    _formula = 'brzycki';
                                    _result = null;
                                    _error = null;
                                  });
                                },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  IronButton(
                    label: strings.calculateOneRmButton,
                    icon: Icons.calculate_outlined,
                    expanded: true,
                    isLoading: _isCalculating,
                    onPressed: () => _calculate(strings),
                  ),
                ],
              ),
            ),
          ),
          if ((_result?.reps ?? 0) > 10) Text(strings.highRepWarning),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeOutCubic,
            child: _result == null
                ? const SizedBox.shrink()
                : Padding(
                    key: ValueKey<String>(
                      '${_result!.formula}_${_result!.estimated1rmKg}',
                    ),
                    padding: const EdgeInsets.only(top: 16),
                    child: _OneRmResultCard(result: _result!, strings: strings),
                  ),
          ),
          const SizedBox(height: 16),
          _OneRmFormulaGuideCard(
            strings: strings,
            selectedFormula: _formula,
            expanded: _showFormulaGuide,
            onToggleExpanded: () {
              SoundService.instance.playTap();
              setState(() => _showFormulaGuide = !_showFormulaGuide);
            },
          ),
        ],
      ),
    );
  }
}

class _FormulaOption extends StatelessWidget {
  const _FormulaOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IronTactile(
      enabled: onTap != null,
      pressedScale: 0.96,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.kiwiLime.withValues(alpha: 0.14)
                  : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? AppColors.kiwiLime : AppColors.offWhite,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OneRmResultCard extends StatelessWidget {
  const _OneRmResultCard({required this.result, required this.strings});

  final OneRMResult result;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final formulaLabel = result.formula.toLowerCase() == 'brzycki'
        ? strings.formulaBrzycki
        : strings.formulaEpley;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: IronGlow.highlight,
      ),
      child: IronCard(
        padding: const EdgeInsets.all(20),
        backgroundColor: AppColors.charcoal,
        borderColor: AppColors.kiwiLime.withValues(alpha: 0.65),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.kiwiLime.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                strings.estimatedOneRmLabel,
                style: textTheme.labelMedium?.copyWith(
                  color: AppColors.kiwiLime,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                '${result.estimated1rmKg.toStringAsFixed(1)} ${strings.unitKg}',
                style: textTheme.displaySmall?.copyWith(
                  color: AppColors.kiwiLime,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                IronMetaPill(
                  label:
                      '${formatWeightValue(result.weightKg)} ${strings.unitKg} × ${result.reps}',
                ),
                IronMetaPill(
                  label: formulaLabel,
                  accentColor: AppColors.electricBlue,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OneRmFormulaGuideCard extends StatelessWidget {
  const _OneRmFormulaGuideCard({
    required this.strings,
    required this.selectedFormula,
    required this.expanded,
    required this.onToggleExpanded,
  });

  final AppStrings strings;
  final String selectedFormula;
  final bool expanded;
  final VoidCallback onToggleExpanded;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronCard(
      key: const ValueKey<String>('one_rm_formula_guide_card'),
      padding: EdgeInsets.zero,
      borderColor: expanded
          ? AppColors.kiwiLime.withValues(alpha: 0.35)
          : AppColors.subtleBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IronTactile(
            pressedScale: 0.985,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onToggleExpanded,
                borderRadius: BorderRadius.circular(22),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.kiwiLime.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: AppColors.kiwiLime.withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Icon(
                          Icons.menu_book_rounded,
                          size: 18,
                          color: AppColors.kiwiLime,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.formulaGuideTitle,
                              style: textTheme.titleSmall?.copyWith(
                                color: AppColors.offWhite,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              strings.formulaGuideChip,
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.secondaryGray,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedRotation(
                        turns: expanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.kiwiLime,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            sizeCurve: Curves.easeOutCubic,
            crossFadeState: expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 1),
                  const SizedBox(height: 14),
                  _FormulaGuideItemCard(
                    icon: Icons.trending_up_rounded,
                    accentColor: AppColors.kiwiLime,
                    title: strings.formulaGuideEpleyTitle,
                    rangePill: strings.formulaGuideEpleyRange,
                    description: strings.formulaGuideEpleyDesc,
                    isSelected: selectedFormula == 'epley',
                  ),
                  const SizedBox(height: 10),
                  _FormulaGuideItemCard(
                    icon: Icons.fitness_center_rounded,
                    accentColor: AppColors.electricBlue,
                    title: strings.formulaGuideBrzyckiTitle,
                    rangePill: strings.formulaGuideBrzyckiRange,
                    description: strings.formulaGuideBrzyckiDesc,
                    isSelected: selectedFormula == 'brzycki',
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.kiwiLime.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.kiwiLime.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: AppColors.kiwiLime.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 17,
                            color: AppColors.kiwiLime,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.formulaGuideWhichTitle,
                                style: textTheme.labelLarge?.copyWith(
                                  color: AppColors.kiwiLime,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                strings.formulaGuideWhichDesc,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.offWhite.withValues(
                                    alpha: 0.9,
                                  ),
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormulaGuideItemCard extends StatelessWidget {
  const _FormulaGuideItemCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.rangePill,
    required this.description,
    required this.isSelected,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String rangePill;
  final String description;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? accentColor.withValues(alpha: 0.65)
              : AppColors.subtleBorder,
          width: isSelected ? 1.4 : 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: accentColor.withValues(alpha: 0.4)),
            ),
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: textTheme.labelLarge?.copyWith(
                        color: AppColors.offWhite,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        rangePill,
                        style: textTheme.labelSmall?.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  description,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
