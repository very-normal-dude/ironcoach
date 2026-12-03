import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../data/models/nutrition.dart';
import '../../auth/application/auth_provider.dart';
import '../application/nutrition_providers.dart';
import 'nutrition_widgets.dart';

/// Food Detail screen (`/nutrition/foods/:id`) backed by `GET /foods/{id}`,
/// displaying localized food names, source badge, per-100g nutrition, and log CTA.
class FoodDetailScreen extends ConsumerWidget {
  const FoodDetailScreen({super.key, required this.foodId});

  final int foodId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final foodAsync = ref.watch(foodDetailProvider(foodId));
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final activeDateIso = formatIsoDate(
      ref.watch(selectedNutritionDateProvider),
    );

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      appBar: AppBar(title: Text(strings.foodDetailsTitle)),
      body: foodAsync.when(
        loading: () => IronLoader(message: strings.loading),
        error: (error, _) {
          final message = error is ApiException
              ? error.localizedMessage(strings)
              : strings.errorForStatus(null);
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IronErrorBanner(message: message),
                const SizedBox(height: 14),
                IronButton(
                  label: strings.retry,
                  icon: Icons.refresh_rounded,
                  variant: IronButtonVariant.secondary,
                  expanded: true,
                  onPressed: () => ref.invalidate(foodDetailProvider(foodId)),
                ),
              ],
            ),
          );
        },
        data: (food) => _FoodDetailBody(food: food, strings: strings),
      ),
      bottomNavigationBar: foodAsync.maybeWhen(
        data: (food) => Container(
          decoration: const BoxDecoration(
            color: AppColors.charcoal,
            border: Border(
              top: BorderSide(color: AppColors.subtleBorder, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: IronButton(
                label: strings.logWithThisFoodCta,
                icon: Icons.add_rounded,
                expanded: true,
                onPressed: isGuest
                    ? () => showGuestAuthGateModal(context, ref)
                    : () => context.push(
                        AppRoutes.logMealPath(
                          foodId: food.id,
                          date: activeDateIso,
                        ),
                        extra: food,
                      ),
              ),
            ),
          ),
        ),
        orElse: () => null,
      ),
    );
  }
}

class _FoodDetailBody extends StatelessWidget {
  const _FoodDetailBody({required this.food, required this.strings});

  final Food food;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final displayName = food.displayName(isArabic: strings.isArabic);
    final showEnglishSecondary =
        strings.isArabic &&
        food.nameAr != null &&
        food.nameAr!.trim().isNotEmpty &&
        food.nameAr!.trim() != food.name.trim();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IronCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (showEnglishSecondary) ...[
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      food.name,
                      textAlign: TextAlign.start,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.secondaryGray,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '${strings.sourceLabel}:',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.secondaryGray,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FoodSourceBadge(source: food.source, strings: strings),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          IronCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.nutritionPer100gTitle,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      formatMacroValue(food.calories),
                      style: textTheme.displaySmall?.copyWith(
                        color: AppColors.kiwiLime,
                        fontWeight: FontWeight.w800,
                        fontSize: 32,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      strings.unitKcal,
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.secondaryGray,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: MacroMetricTile(
                        label: strings.proteinLabel,
                        value:
                            '${formatMacroValue(food.proteinG)} ${strings.unitGram}',
                        dotColor: AppColors.kiwiLime,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MacroMetricTile(
                        label: strings.carbsLabel,
                        value:
                            '${formatMacroValue(food.carbsG)} ${strings.unitGram}',
                        dotColor: AppColors.electricBlue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MacroMetricTile(
                        label: strings.fatLabel,
                        value:
                            '${formatMacroValue(food.fatG)} ${strings.unitGram}',
                        dotColor: AppColors.offWhite,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
