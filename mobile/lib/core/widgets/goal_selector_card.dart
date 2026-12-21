import 'package:iron_coach/core/metric_limits.dart';
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/sound_service.dart';
import '../theme/app_colors.dart';
import 'iron_tactile.dart';

/// Metadata for the 4 core fitness goals supported by onboarding and profile.
class GoalOption {
  const GoalOption({
    required this.apiValue,
    required this.assetPath,
    required this.icon,
  });

  final String apiValue;
  final String assetPath;
  final IconData icon;

  static const List<GoalOption> values = <GoalOption>[
    GoalOption(
      apiValue: 'build_muscle',
      assetPath: 'assets/images/goal_muscle.jpg',
      icon: Icons.fitness_center_rounded,
    ),
    GoalOption(
      apiValue: 'lose_fat',
      assetPath: 'assets/images/goal_fat.jpg',
      icon: Icons.speed_rounded,
    ),
    GoalOption(
      apiValue: 'gain_strength',
      assetPath: 'assets/images/goal_strength.jpg',
      icon: Icons.bolt_rounded,
    ),
    GoalOption(
      apiValue: 'maintain',
      assetPath: 'assets/images/goal_maintain.jpg',
      icon: Icons.balance_rounded,
    ),
  ];
}

/// Shared body-metric validators matching `docs/openapi.json` (`UserProfileUpdate`).
abstract final class ProfileMetricValidators {
  static String? validateAge(String? value, AppStrings strings) {
    final parsed = int.tryParse((value ?? '').trim());
    if (parsed == null || parsed < 18 || parsed > 100) {
      return strings.ageValidationError;
    }
    return null;
  }

  static String? validateHeightCm(String? value, AppStrings strings) {
    final parsed = double.tryParse((value ?? '').trim());
    if (!MetricLimits.height(parsed)) {
      return strings.heightValidationError;
    }
    return null;
  }

  static String? validateWeightKg(String? value, AppStrings strings) {
    final parsed = double.tryParse((value ?? '').trim());
    if (!MetricLimits.bodyWeight(parsed)) {
      return strings.weightValidationError;
    }
    return null;
  }
}

/// Large dark rounded card for selecting a fitness goal, with optional asset slot.
class GoalSelectorCard extends StatelessWidget {
  const GoalSelectorCard({
    super.key,
    required this.option,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final GoalOption option;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final borderRadius = BorderRadius.circular(22);

    return IronTactile(
      pressedScale: 0.975,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          border: Border.all(
            color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
            width: selected ? 1.8 : 1.0,
          ),
          color: AppColors.charcoal,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                SoundService.instance.playTap();
                onTap();
              },
              splashColor: AppColors.kiwiLime.withValues(alpha: 0.08),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 96),
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: AlignmentDirectional.centerStart,
                            end: AlignmentDirectional.centerEnd,
                            colors: [
                              AppColors.charcoal,
                              selected
                                  ? AppColors.kiwiLime.withValues(alpha: 0.07)
                                  : AppColors.charcoalElevated,
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Opacity(
                        opacity: selected ? 0.34 : 0.22,
                        child: Image.asset(
                          option.assetPath,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: AlignmentDirectional.centerStart,
                            end: AlignmentDirectional.centerEnd,
                            colors: [
                              AppColors.charcoal.withValues(alpha: 0.92),
                              AppColors.charcoal.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.kiwiLime.withValues(alpha: 0.18)
                                  : AppColors.nearBlack.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? AppColors.kiwiLime.withValues(alpha: 0.5)
                                    : AppColors.subtleBorder,
                              ),
                            ),
                            child: Icon(
                              option.icon,
                              color: selected
                                  ? AppColors.kiwiLime
                                  : AppColors.offWhite,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  title,
                                  style: textTheme.titleMedium?.copyWith(
                                    color: AppColors.offWhite,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (subtitle.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    subtitle,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.secondaryGray,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected
                                  ? AppColors.kiwiLime
                                  : Colors.transparent,
                              border: Border.all(
                                color: selected
                                    ? AppColors.kiwiLime
                                    : AppColors.subtleBorder,
                                width: 1.5,
                              ),
                            ),
                            child: selected
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: AppColors.nearBlack,
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
