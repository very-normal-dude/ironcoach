import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../core/widgets/iron_text_field.dart';
import '../../../data/models/nutrition.dart';
import '../../../data/repositories/food_repository.dart';
import '../application/nutrition_providers.dart';
import 'foods_browser_sheet.dart';
import 'nutrition_widgets.dart';

/// Screen (`/nutrition/log`) to pick a food, enter `quantity_g`, choose optional
/// `meal_type`, select `date`, and submit via `POST /meals`.
class LogMealScreen extends ConsumerStatefulWidget {
  const LogMealScreen({
    super.key,
    this.initialFood,
    this.initialFoodId,
    this.initialDate,
  });

  final Food? initialFood;
  final int? initialFoodId;
  final String? initialDate;

  @override
  ConsumerState<LogMealScreen> createState() => _LogMealScreenState();
}

class _LogMealScreenState extends ConsumerState<LogMealScreen> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();

  Food? _selectedFood;
  MealType? _selectedMealType;
  late DateTime _selectedDate;
  bool _isResolvingInitial = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedDate =
        parseIsoDate(widget.initialDate) ??
        ref.read(selectedNutritionDateProvider);
    _initStartingFood();
  }

  Future<void> _initStartingFood() async {
    if (widget.initialFood != null) {
      _selectedFood = widget.initialFood;
      return;
    }
    if (widget.initialFoodId != null && widget.initialFoodId! > 0) {
      setState(() => _isResolvingInitial = true);
      try {
        final fetched = await ref
            .read(foodRepositoryProvider)
            .getFood(widget.initialFoodId!);
        if (mounted) {
          setState(() => _selectedFood = fetched);
        }
      } catch (_) {
        // User can pick another food manually if initial lookup fails.
      } finally {
        if (mounted) {
          setState(() => _isResolvingInitial = false);
        }
      }
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppColors.kiwiLime,
              onPrimary: AppColors.nearBlack,
              surface: AppColors.charcoal,
              onSurface: AppColors.offWhite,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _openFoodPicker() async {
    final picked = await showModalBottomSheet<Food>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (_) => const FoodPickerSheet(),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedFood = picked;
        _errorMessage = null;
      });
    }
  }

  String? _validateQuantity(String? raw, AppStrings strings) {
    final parsed = double.tryParse((raw ?? '').trim());
    if (parsed == null || !parsed.isFinite || parsed <= 0 || parsed > 5000) {
      return strings.quantityRangeError;
    }
    return null;
  }

  Future<void> _submitMeal(AppStrings strings) async {
    if (_isSubmitting) return;

    if (_selectedFood == null) {
      setState(() => _errorMessage = strings.foodRequiredError);
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final quantityG = double.tryParse(_quantityController.text.trim());
    if (quantityG == null ||
        !quantityG.isFinite ||
        quantityG <= 0 ||
        quantityG > 5000) {
      setState(() => _errorMessage = strings.quantityRangeError);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final request = MealCreate(
      foodId: _selectedFood!.id,
      quantityG: quantityG,
      date: formatIsoDate(_selectedDate),
      mealType: _selectedMealType?.apiValue,
    );

    try {
      final created = await ref.read(nutritionActionsProvider).logMeal(request);
      // Keep the Nutrition Hub focused on the date that was just logged.
      final loggedDate = parseIsoDate(created.date) ?? _selectedDate;
      ref.read(selectedNutritionDateProvider.notifier).setDate(loggedDate);

      if (!mounted) return;
      SoundService.instance.playSuccess();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.mealSavedMessage)));
      context.pop(created);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.localizedMessage(strings));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = strings.errorForStatus(null));
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final textTheme = Theme.of(context).textTheme;
    final dateIso = formatIsoDate(_selectedDate);

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      appBar: AppBar(title: Text(strings.logMealTitle)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            if (_errorMessage != null) ...[
              IronErrorBanner(message: _errorMessage!),
              const SizedBox(height: 14),
            ],
            Text(
              strings.selectedFoodLabel,
              style: textTheme.labelLarge?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
            const SizedBox(height: 8),
            if (_isResolvingInitial)
              IronCard(
                padding: const EdgeInsets.all(20),
                child: IronLoader(size: 22, message: strings.loading),
              )
            else if (_selectedFood == null)
              IronCard(
                onTap: _isSubmitting ? null : _openFoodPicker,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.kiwiLime.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.kiwiLime.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Icon(
                        Icons.search_rounded,
                        color: AppColors.kiwiLime,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        strings.chooseFoodPlaceholder,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.secondaryGray,
                    ),
                  ],
                ),
              )
            else
              FoodListTileCard(
                food: _selectedFood!,
                strings: strings,
                onTap: _isSubmitting ? () {} : _openFoodPicker,
                trailing: TextButton(
                  onPressed: _isSubmitting ? null : _openFoodPicker,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(strings.changeFoodAction),
                ),
              ),
            const SizedBox(height: 16),
            IronCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  IronTextField(
                    controller: _quantityController,
                    onChanged: (_) {
                      if (_errorMessage != null) {
                        setState(() => _errorMessage = null);
                      }
                    },
                    label: strings.quantityGramsLabel,
                    hint: strings.quantityGramsHint,
                    enabled: !_isSubmitting,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textDirection: TextDirection.ltr,
                    validator: (value) => _validateQuantity(value, strings),
                    suffixIcon: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Text(
                        strings.unitGram,
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    strings.mealTypeLabel,
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _MealTypeOptionChip(
                        label: strings.mealTypeAnyNone,
                        selected: _selectedMealType == null,
                        onTap: _isSubmitting
                            ? null
                            : () => setState(() => _selectedMealType = null),
                      ),
                      for (final type in MealType.values)
                        _MealTypeOptionChip(
                          label: strings.translateMealType(type.apiValue),
                          selected: _selectedMealType == type,
                          onTap: _isSubmitting
                              ? null
                              : () => setState(() => _selectedMealType = type),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    strings.mealDateLabel,
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _isSubmitting ? null : _pickDate,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.nearBlack,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.subtleBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                            color: AppColors.kiwiLime,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                dateIso,
                                textAlign: TextAlign.start,
                                style: textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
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
            const SizedBox(height: 20),
            IronButton(
              label: strings.saveMealButton,
              icon: Icons.check_rounded,
              expanded: true,
              isLoading: _isSubmitting,
              onPressed: () => _submitMeal(strings),
            ),
          ],
        ),
      ),
    );
  }
}

class _MealTypeOptionChip extends StatelessWidget {
  const _MealTypeOptionChip({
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
      pressedScale: 0.95,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.kiwiLime.withValues(alpha: 0.16)
                  : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
              ),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? AppColors.kiwiLime : AppColors.offWhite,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
