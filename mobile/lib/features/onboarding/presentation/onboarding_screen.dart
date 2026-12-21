import 'package:iron_coach/core/metric_limits.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/goal_selector_card.dart';
import '../../../core/widgets/horizontal_ruler_picker.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_language_pill.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../core/widgets/iron_text_field.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../settings/application/settings_provider.dart';

enum _WeightUnit { kg, lbs }

enum _HeightUnit { cm, ft }

/// 3-step athletic onboarding questionnaire:
/// 1) Display Name (local)
/// 2) Fitness Goal (`build_muscle`, `lose_fat`, `gain_strength`, `maintain`)
/// 3) Body Metrics (`age`, `height_cm`, `weight_kg`) via horizontal ruler pickers
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const int _totalSteps = 4;
  static const double _lbsPerKg = 2.20462262185;
  static const double _cmPerInch = 2.54;

  final _nameFormKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;

  late int _age;
  late double _heightCm;
  late int _heightInches;
  late double _weightKg;
  late int _weightLbs;

  _HeightUnit _heightUnit = _HeightUnit.cm;
  _WeightUnit _weightUnit = _WeightUnit.kg;

  int _step = 0;
  String? _selectedGoal;
  late TrainingExperienceLevel _selectedExperience;
  String? _stepError;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    final user = auth.user;
    _nameController = TextEditingController(text: auth.displayName ?? '');
    _selectedGoal = user?.goal;
    _selectedExperience = ref.read(settingsProvider).experienceLevel;

    _age = (user?.age ?? 25).clamp(18, 100);
    _heightCm = ((user?.heightCm ?? 175.0).clamp(
      MetricLimits.minHeight,
      MetricLimits.maxHeight,
    )).toDouble();
    _heightInches = (_heightCm / _cmPerInch).round().clamp(39, 99);
    _weightKg = ((user?.weightKg ?? 75.0).clamp(
      MetricLimits.minWeight,
      MetricLimits.maxWeight,
    )).toDouble();
    _weightLbs = (_weightKg * _lbsPerKg).round().clamp(55, 772);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _goBack() {
    if (_isSubmitting || _step == 0) return;
    setState(() {
      _step -= 1;
      _stepError = null;
    });
  }

  Future<void> _goNextOrFinish(AppStrings strings) async {
    if (_isSubmitting) return;
    setState(() => _stepError = null);

    if (_step == 0) {
      if (!(_nameFormKey.currentState?.validate() ?? false)) return;
      setState(() => _step = 1);
      return;
    }

    if (_step == 1) {
      if (_selectedGoal == null || _selectedGoal!.trim().isEmpty) {
        setState(() => _stepError = strings.goalRequired);
        return;
      }
      setState(() => _step = 2);
      return;
    }

    if (_step == 2) {
      await ref
          .read(settingsProvider.notifier)
          .setExperienceLevel(_selectedExperience);
      if (mounted) {
        setState(() => _step = 3);
      }
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(settingsProvider.notifier)
          .setExperienceLevel(_selectedExperience);
      await ref
          .read(authProvider.notifier)
          .completeOnboarding(
            displayName: _nameController.text.trim(),
            goal: _selectedGoal!,
            age: _age,
            heightCm: _heightCm,
            weightKg: _weightKg,
          );
      SoundService.instance.playSuccess();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _stepError = e.localizedMessage(strings));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _stepError = strings.errorForStatus(null));
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  static String _formatCleanNumber(double value) {
    return value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
  }

  static String _formatFeetInches(int totalInches) {
    final feet = totalInches ~/ 12;
    final inches = totalInches % 12;
    return "$feet'$inches\"";
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final textTheme = Theme.of(context).textTheme;
    final progress = (_step + 1) / _totalSteps;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (_step > 0)
                            IconButton(
                              onPressed: _isSubmitting ? null : _goBack,
                              icon: const Icon(Icons.arrow_back_rounded),
                              color: AppColors.offWhite,
                              style: IconButton.styleFrom(
                                backgroundColor: AppColors.charcoal,
                                side: const BorderSide(
                                  color: AppColors.subtleBorder,
                                ),
                              ),
                            )
                          else
                            IconButton(
                              tooltip: strings.logout,
                              onPressed: _isSubmitting
                                  ? null
                                  : () => ref
                                        .read(authProvider.notifier)
                                        .logout(),
                              icon: const Icon(Icons.logout_rounded),
                              color: AppColors.secondaryGray,
                              style: IconButton.styleFrom(
                                backgroundColor: AppColors.charcoal,
                                side: const BorderSide(
                                  color: AppColors.subtleBorder,
                                ),
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              strings.onboardingStepOf(_step + 1, _totalSteps),
                              textAlign: TextAlign.center,
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.secondaryGray,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const IronLanguagePill(compact: true),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: progress),
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          builder: (context, value, _) {
                            return LinearProgressIndicator(
                              value: value,
                              minHeight: 6,
                              backgroundColor: AppColors.charcoalElevated,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppColors.kiwiLime,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: switch (_step) {
                        0 => _buildStepOne(strings, textTheme),
                        1 => _buildStepTwo(strings, textTheme),
                        2 => _buildStepExperience(strings, textTheme),
                        _ => _buildStepThree(strings, textTheme),
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_stepError != null) ...[
                        IronErrorBanner(message: _stepError!),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          if (_step > 0) ...[
                            Expanded(
                              flex: 1,
                              child: IronButton(
                                label: strings.back,
                                variant: IronButtonVariant.secondary,
                                onPressed: _isSubmitting ? null : _goBack,
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            flex: 2,
                            child: IronButton(
                              label: _step == _totalSteps - 1
                                  ? strings.finishSetup
                                  : strings.next,
                              isLoading: _isSubmitting,
                              onPressed: () => _goNextOrFinish(strings),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepOne(AppStrings strings, TextTheme textTheme) {
    return Form(
      key: _nameFormKey,
      child: Column(
        key: const ValueKey<int>(0),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.stepNameTitle, style: textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            strings.stepNameSubtitle,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.secondaryGray,
            ),
          ),
          const SizedBox(height: 24),
          IronCard(
            padding: const EdgeInsets.all(20),
            child: IronTextField(
              controller: _nameController,
              label: strings.displayNameLabel,
              hint: strings.displayNameHint,
              textInputAction: TextInputAction.done,
              maxLength: 40,
              prefixIcon: const Icon(
                Icons.person_outline_rounded,
                color: AppColors.kiwiLime,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return strings.displayNameRequired;
                }
                return null;
              },
              onFieldSubmitted: (_) => _goNextOrFinish(strings),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepTwo(AppStrings strings, TextTheme textTheme) {
    return Column(
      key: const ValueKey<int>(1),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(strings.stepGoalTitle, style: textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          strings.stepGoalSubtitle,
          style: textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
        ),
        const SizedBox(height: 20),
        for (final option in GoalOption.values) ...[
          GoalSelectorCard(
            option: option,
            title: strings.translateGoal(option.apiValue),
            subtitle: strings.goalDescription(option.apiValue),
            selected: _selectedGoal == option.apiValue,
            onTap: () {
              setState(() {
                _selectedGoal = option.apiValue;
                _stepError = null;
              });
            },
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildStepExperience(AppStrings strings, TextTheme textTheme) {
    final options =
        <
          ({
            TrainingExperienceLevel level,
            String title,
            String subtitle,
            IconData icon,
          })
        >[
          (
            level: TrainingExperienceLevel.beginner,
            title: strings.experienceBeginnerTitle,
            subtitle: strings.experienceBeginnerSubtitle,
            icon: Icons.directions_walk_rounded,
          ),
          (
            level: TrainingExperienceLevel.intermediate,
            title: strings.experienceIntermediateTitle,
            subtitle: strings.experienceIntermediateSubtitle,
            icon: Icons.fitness_center_rounded,
          ),
          (
            level: TrainingExperienceLevel.advanced,
            title: strings.experienceAdvancedTitle,
            subtitle: strings.experienceAdvancedSubtitle,
            icon: Icons.local_fire_department_rounded,
          ),
        ];

    return Column(
      key: const ValueKey<int>(2),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(strings.stepExperienceTitle, style: textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          strings.stepExperienceSubtitle,
          style: textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
        ),
        const SizedBox(height: 20),
        for (final item in options) ...[
          _ExperienceLevelCard(
            title: item.title,
            subtitle: item.subtitle,
            icon: item.icon,
            selected: _selectedExperience == item.level,
            onTap: () {
              SoundService.instance.playTap();
              setState(() {
                _selectedExperience = item.level;
                _stepError = null;
              });
            },
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildStepThree(AppStrings strings, TextTheme textTheme) {
    final weightDisplayValue = _weightUnit == _WeightUnit.kg
        ? _formatCleanNumber(_weightKg)
        : _weightLbs.toString();
    final weightUnitLabel = _weightUnit == _WeightUnit.kg
        ? strings.unitKg
        : strings.unitLbs;

    final heightDisplayValue = _heightUnit == _HeightUnit.cm
        ? _formatCleanNumber(_heightCm)
        : _formatFeetInches(_heightInches);
    final heightUnitLabel = _heightUnit == _HeightUnit.cm
        ? strings.unitCm
        : strings.unitFt;

    return Column(
      key: const ValueKey<int>(3),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(strings.stepMetricsTitle, style: textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(
          strings.stepMetricsSubtitle,
          style: textTheme.bodyMedium?.copyWith(color: AppColors.secondaryGray),
        ),
        const SizedBox(height: 18),
        BodyMetricRulerCard(
          label: strings.weightLabel,
          formattedValue: weightDisplayValue,
          unitLabel: weightUnitLabel,
          minValue: _weightUnit == _WeightUnit.kg
              ? MetricLimits.minWeight
              : 55.0,
          maxValue: _weightUnit == _WeightUnit.kg
              ? MetricLimits.maxWeight
              : 772.0,
          step: _weightUnit == _WeightUnit.kg ? 0.5 : 1.0,
          value: _weightUnit == _WeightUnit.kg
              ? _weightKg
              : _weightLbs.toDouble(),
          majorTickInterval: 10,
          mediumTickInterval: _weightUnit == _WeightUnit.kg ? 2 : 5,
          tickSpacing: _weightUnit == _WeightUnit.kg ? 11.0 : 10.0,
          enabled: !_isSubmitting,
          unitSwitcher: UnitPillSwitcher<_WeightUnit>(
            enabled: !_isSubmitting,
            selectedValue: _weightUnit,
            options: [
              RulerUnitOption(value: _WeightUnit.kg, label: strings.unitKgPill),
              RulerUnitOption(
                value: _WeightUnit.lbs,
                label: strings.unitLbsPill,
              ),
            ],
            onChanged: (nextUnit) {
              setState(() {
                _weightUnit = nextUnit;
              });
            },
          ),
          onChanged: (next) {
            setState(() {
              if (_weightUnit == _WeightUnit.kg) {
                _weightKg = (next * 2).round() / 2.0;
                _weightLbs = (_weightKg * _lbsPerKg).round().clamp(55, 772);
              } else {
                _weightLbs = next.round().clamp(55, 772);
                _weightKg = double.parse(
                  (_weightLbs / _lbsPerKg).toStringAsFixed(1),
                ).clamp(MetricLimits.minWeight, MetricLimits.maxWeight);
              }
            });
          },
        ),
        const SizedBox(height: 14),
        BodyMetricRulerCard(
          label: strings.heightLabel,
          formattedValue: heightDisplayValue,
          unitLabel: heightUnitLabel,
          minValue: _heightUnit == _HeightUnit.cm
              ? MetricLimits.minHeight
              : 39.0,
          maxValue: _heightUnit == _HeightUnit.cm
              ? MetricLimits.maxHeight
              : 99.0,
          step: 1.0,
          value: _heightUnit == _HeightUnit.cm
              ? _heightCm
              : _heightInches.toDouble(),
          majorTickInterval: _heightUnit == _HeightUnit.cm ? 10 : 12,
          mediumTickInterval: _heightUnit == _HeightUnit.cm ? 5 : 6,
          tickSpacing: _heightUnit == _HeightUnit.cm ? 10.0 : 12.0,
          tickLabelBuilder: _heightUnit == _HeightUnit.ft
              ? (v) => "${(v / 12).round()}'"
              : null,
          enabled: !_isSubmitting,
          unitSwitcher: UnitPillSwitcher<_HeightUnit>(
            enabled: !_isSubmitting,
            selectedValue: _heightUnit,
            options: [
              RulerUnitOption(value: _HeightUnit.cm, label: strings.unitCmPill),
              RulerUnitOption(value: _HeightUnit.ft, label: strings.unitFtPill),
            ],
            onChanged: (nextUnit) {
              setState(() {
                _heightUnit = nextUnit;
              });
            },
          ),
          onChanged: (next) {
            setState(() {
              if (_heightUnit == _HeightUnit.cm) {
                _heightCm = next.roundToDouble().clamp(
                  MetricLimits.minHeight,
                  MetricLimits.maxHeight,
                );
                _heightInches = (_heightCm / _cmPerInch).round().clamp(39, 99);
              } else {
                _heightInches = next.round().clamp(39, 99);
                _heightCm = double.parse(
                  (_heightInches * _cmPerInch).toStringAsFixed(1),
                ).clamp(MetricLimits.minHeight, MetricLimits.maxHeight);
              }
            });
          },
        ),
        const SizedBox(height: 14),
        BodyMetricRulerCard(
          label: strings.ageLabel,
          formattedValue: _age.toString(),
          unitLabel: strings.ageUnit,
          staticUnitBadge: strings.ageUnit,
          minValue: 18.0,
          maxValue: 100.0,
          step: 1.0,
          value: _age.toDouble(),
          majorTickInterval: 10,
          mediumTickInterval: 5,
          tickSpacing: 12.0,
          enabled: !_isSubmitting,
          onChanged: (next) {
            setState(() {
              _age = next.round().clamp(18, 100);
            });
          },
        ),
        const SizedBox(height: 10),
        Text(
          strings.rulerDragHint,
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.secondaryGray,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }
}

class _ExperienceLevelCard extends StatelessWidget {
  const _ExperienceLevelCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return IronTactile(
      pressedScale: 0.98,
      child: IronCard(
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        borderColor: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
        backgroundColor: selected
            ? AppColors.kiwiLime.withValues(alpha: 0.08)
            : AppColors.charcoal,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.kiwiLime.withValues(alpha: 0.18)
                    : AppColors.nearBlack,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
                ),
              ),
              child: Icon(
                icon,
                color: selected ? AppColors.kiwiLime : AppColors.secondaryGray,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleSmall?.copyWith(
                      color: selected ? AppColors.kiwiLime : AppColors.offWhite,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}
