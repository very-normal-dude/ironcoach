import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../data/models/nutrition.dart';

/// Formats macro or calorie values cleanly (`330.0` -> `330`, `7.2` -> `7.2`).
String formatMacroValue(double value) {
  if (value % 1 == 0) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(1);
}

/// Compact dark metric tile for Protein / Carbs / Fat displays.
class MacroMetricTile extends StatelessWidget {
  const MacroMetricTile({
    super.key,
    required this.label,
    required this.value,
    this.accentColor = AppColors.offWhite,
    this.dotColor,
  });

  final String label;
  final String value;
  final Color accentColor;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (dotColor != null) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dotColor,
                  ),
                ),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryGray,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              maxLines: 1,
              style: textTheme.labelLarge?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Subtle pill showing food origin (`user`, `custom`, `usda_foundation`, etc.).
class FoodSourceBadge extends StatelessWidget {
  const FoodSourceBadge({
    super.key,
    required this.source,
    required this.strings,
  });

  final String source;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final normalized = source.trim().toLowerCase();
    final isUserOwned = normalized == 'user';
    final isLocal = normalized == 'custom' || normalized == 'team';
    final Color borderColor;
    final Color bgColor;
    final Color textColor;

    if (isUserOwned) {
      borderColor = AppColors.kiwiLime.withValues(alpha: 0.45);
      bgColor = AppColors.kiwiLime.withValues(alpha: 0.12);
      textColor = AppColors.kiwiLime;
    } else if (isLocal) {
      borderColor = AppColors.electricBlue.withValues(alpha: 0.45);
      bgColor = AppColors.electricBlue.withValues(alpha: 0.12);
      textColor = AppColors.electricBlue;
    } else {
      borderColor = AppColors.subtleBorder;
      bgColor = AppColors.nearBlack;
      textColor = AppColors.secondaryGray;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        strings.translateFoodSource(source),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}

/// Compact pill for meal type (`breakfast`, `lunch`, `dinner`, `snack`, or unset).
class MealTypeBadge extends StatelessWidget {
  const MealTypeBadge({
    super.key,
    required this.mealType,
    required this.strings,
  });

  final String? mealType;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final hasType = mealType != null && mealType!.trim().isNotEmpty;
    final label = hasType
        ? strings.translateMealType(mealType)
        : strings.mealTypeUnset;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: hasType
            ? AppColors.electricBlue.withValues(alpha: 0.14)
            : AppColors.nearBlack,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: hasType
              ? AppColors.electricBlue.withValues(alpha: 0.45)
              : AppColors.subtleBorder,
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: hasType ? AppColors.electricBlue : AppColors.secondaryGray,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}

/// Reusable card showing a [Food] item's localized name, source, and per-100g macros.
class FoodListTileCard extends StatelessWidget {
  const FoodListTileCard({
    super.key,
    required this.food,
    required this.strings,
    required this.onTap,
    this.trailing,
  });

  final Food food;
  final AppStrings strings;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final displayName = food.displayName(isArabic: strings.isArabic);
    final showEnglishSub =
        strings.isArabic &&
        food.nameAr != null &&
        food.nameAr!.trim().isNotEmpty &&
        food.nameAr!.trim() != food.name.trim();

    final showCustomBadge = food.source.trim().toLowerCase() == 'user';

    return IronCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (showEnglishSub) ...[
                      const SizedBox(height: 2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          food.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.start,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.secondaryGray,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${formatMacroValue(food.calories)} ${strings.unitKcal}',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.kiwiLime,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    strings.per100gLabel,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryGray,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    _InlineMacroTag(
                      label: strings.proteinLabel,
                      value:
                          '${formatMacroValue(food.proteinG)} ${strings.unitGram}',
                    ),
                    _InlineMacroTag(
                      label: strings.carbsLabel,
                      value:
                          '${formatMacroValue(food.carbsG)} ${strings.unitGram}',
                    ),
                    _InlineMacroTag(
                      label: strings.fatLabel,
                      value:
                          '${formatMacroValue(food.fatG)} ${strings.unitGram}',
                    ),
                  ],
                ),
              ),
              if (showCustomBadge) ...[
                const SizedBox(width: 8),
                FoodSourceBadge(source: food.source, strings: strings),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _InlineMacroTag extends StatelessWidget {
  const _InlineMacroTag({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return RichText(
      text: TextSpan(
        style: textTheme.labelSmall?.copyWith(
          color: AppColors.secondaryGray,
          fontSize: 11.5,
        ),
        children: [
          TextSpan(text: '$label: '),
          TextSpan(
            text: value,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.offWhite,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
