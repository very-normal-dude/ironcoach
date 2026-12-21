import 'package:iron_coach/core/metric_limits.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/numeric_input.dart';
import '../../../core/widgets/iron_empty_message.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../core/widgets/iron_text_field.dart';
import '../../../data/models/custom_meal.dart';
import '../../../data/models/nutrition.dart';
import '../application/custom_meals_providers.dart';
import '../application/nutrition_providers.dart';
import 'nutrition_widgets.dart';

/// Nutrition Hub section displaying saved [CustomMeal] templates with create,
/// view, edit, delete, and one-tap diary logging actions.
class CustomMealsSection extends ConsumerWidget {
  const CustomMealsSection({
    super.key,
    required this.activeDateIso,
    required this.strings,
  });

  final String activeDateIso;
  final AppStrings strings;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CustomMeal meal,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.charcoal,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: AppColors.subtleBorder),
          ),
          title: Text(
            strings.deleteCustomMealTitle,
            style: Theme.of(
              dialogContext,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          content: Text(
            strings.deleteCustomMealConfirmBody(meal.name),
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
        );
      },
    );

    if (confirmed != true || !context.mounted) return;
    await ref.read(customMealsProvider.notifier).deleteMeal(meal.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.customMealDeletedMessage)),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customMeals = ref.watch(customMealsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.customMealsTitle,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    strings.customMealsSubtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            IronButton(
              key: const ValueKey<String>('create_custom_meal_btn'),
              label: strings.createCustomMealCta,
              icon: Icons.add_rounded,
              variant: IronButtonVariant.secondary,
              height: 40,
              onPressed: () => showCustomMealFormSheet(context, ref),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (customMeals.isEmpty)
          IronCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                IronEmptyMessage(
                  title: strings.customMealsEmptyTitle,
                  hint: strings.customMealsEmptySubtitle,
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < customMeals.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _CustomMealCard(
              meal: customMeals[i],
              strings: strings,
              onTap: () => showCustomMealDetailSheet(
                context,
                ref,
                meal: customMeals[i],
                initialDateIso: activeDateIso,
                onDeleteRequested: () =>
                    _confirmDelete(context, ref, customMeals[i]),
              ),
              onLogTap: () => showLogCustomMealSheet(
                context,
                ref,
                meal: customMeals[i],
                initialDateIso: activeDateIso,
              ),
              onEditTap: () => showCustomMealFormSheet(
                context,
                ref,
                existing: customMeals[i],
              ),
              onDeleteTap: () => _confirmDelete(context, ref, customMeals[i]),
            ),
          ],
      ],
    );
  }
}

class _CustomMealCard extends StatelessWidget {
  const _CustomMealCard({
    required this.meal,
    required this.strings,
    required this.onTap,
    required this.onLogTap,
    required this.onEditTap,
    required this.onDeleteTap,
  });

  final CustomMeal meal;
  final AppStrings strings;
  final VoidCallback onTap;
  final VoidCallback onLogTap;
  final VoidCallback onEditTap;
  final VoidCallback onDeleteTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
                      meal.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${formatMacroValue(meal.calories)} ${strings.unitKcal}',
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.kiwiLime,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '• ${strings.perServingLabel}',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey<String>('custom_meal_edit_${meal.id}'),
                tooltip: strings.editAction,
                onPressed: onEditTap,
                icon: const Icon(Icons.edit_outlined, size: 19),
                color: AppColors.offWhite,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                key: ValueKey<String>('custom_meal_delete_${meal.id}'),
                tooltip: strings.delete,
                onPressed: onDeleteTap,
                icon: const Icon(Icons.delete_outline_rounded, size: 19),
                color: AppColors.secondaryGray,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: MacroMetricTile(
                  label: strings.proteinLabel,
                  value:
                      '${formatMacroValue(meal.proteinG)} ${strings.unitGram}',
                  dotColor: AppColors.kiwiLime,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MacroMetricTile(
                  label: strings.carbsLabel,
                  value: '${formatMacroValue(meal.carbsG)} ${strings.unitGram}',
                  dotColor: AppColors.electricBlue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MacroMetricTile(
                  label: strings.fatLabel,
                  value: '${formatMacroValue(meal.fatG)} ${strings.unitGram}',
                  dotColor: AppColors.offWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          IronButton(
            key: ValueKey<String>('custom_meal_log_${meal.id}'),
            label: strings.logCustomMealButton,
            icon: Icons.add_circle_outline_rounded,
            height: 40,
            expanded: true,
            onPressed: onLogTap,
          ),
        ],
      ),
    );
  }
}

/// Opens a bottom sheet showing full saved [CustomMeal] details and actions.
Future<void> showCustomMealDetailSheet(
  BuildContext context,
  WidgetRef ref, {
  required CustomMeal meal,
  required String initialDateIso,
  required VoidCallback onDeleteRequested,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.charcoal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      side: BorderSide(color: AppColors.subtleBorder),
    ),
    builder: (sheetContext) {
      final locale = ref.watch(localeProvider);
      final strings = AppStrings.forLocale(locale);
      final textTheme = Theme.of(sheetContext).textTheme;

      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.subtleBorder,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.customMealDetailsTitle,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: strings.close,
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  icon: const Icon(Icons.close_rounded),
                  color: AppColors.secondaryGray,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              meal.name,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${formatMacroValue(meal.calories)} ${strings.unitKcal} • ${strings.perServingLabel}',
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.kiwiLime,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: MacroMetricTile(
                    label: strings.proteinLabel,
                    value:
                        '${formatMacroValue(meal.proteinG)} ${strings.unitGram}',
                    dotColor: AppColors.kiwiLime,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MacroMetricTile(
                    label: strings.carbsLabel,
                    value:
                        '${formatMacroValue(meal.carbsG)} ${strings.unitGram}',
                    dotColor: AppColors.electricBlue,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: MacroMetricTile(
                    label: strings.fatLabel,
                    value: '${formatMacroValue(meal.fatG)} ${strings.unitGram}',
                    dotColor: AppColors.offWhite,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              strings.customMealSeparateNotice,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.secondaryGray,
              ),
            ),
            const SizedBox(height: 18),
            IronButton(
              label: strings.logCustomMealTitle,
              icon: Icons.add_rounded,
              expanded: true,
              onPressed: () {
                Navigator.of(sheetContext).pop();
                showLogCustomMealSheet(
                  context,
                  ref,
                  meal: meal,
                  initialDateIso: initialDateIso,
                );
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: IronButton(
                    label: strings.editAction,
                    icon: Icons.edit_outlined,
                    variant: IronButtonVariant.secondary,
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      showCustomMealFormSheet(context, ref, existing: meal);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: IronButton(
                    label: strings.delete,
                    icon: Icons.delete_outline_rounded,
                    variant: IronButtonVariant.danger,
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      onDeleteRequested();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Opens a modal bottom sheet to create or edit a saved [CustomMeal].
Future<CustomMeal?> showCustomMealFormSheet(
  BuildContext context,
  WidgetRef ref, {
  CustomMeal? existing,
}) {
  return showModalBottomSheet<CustomMeal>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.charcoal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      side: BorderSide(color: AppColors.subtleBorder),
    ),
    builder: (_) => _CustomMealFormSheet(existing: existing),
  );
}

class _CustomMealFormSheet extends ConsumerStatefulWidget {
  const _CustomMealFormSheet({this.existing});

  final CustomMeal? existing;

  @override
  ConsumerState<_CustomMealFormSheet> createState() =>
      _CustomMealFormSheetState();
}

class _CustomMealFormSheetState extends ConsumerState<_CustomMealFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _caloriesController;
  late final TextEditingController _proteinController;
  late final TextEditingController _carbsController;
  late final TextEditingController _fatController;

  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _caloriesController = TextEditingController(
      text: e != null ? formatMacroValue(e.calories) : '',
    );
    _proteinController = TextEditingController(
      text: e != null ? formatMacroValue(e.proteinG) : '',
    );
    _carbsController = TextEditingController(
      text: e != null ? formatMacroValue(e.carbsG) : '',
    );
    _fatController = TextEditingController(
      text: e != null ? formatMacroValue(e.fatG) : '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    super.dispose();
  }

  String? _validateMacro(
    String? raw,
    AppStrings strings, {
    required double max,
  }) {
    final parsed = double.tryParse((raw ?? '').trim());
    if (parsed == null || !parsed.isFinite || parsed < 0 || parsed > max) {
      return max > 500
          ? strings.customMealCaloriesRangeError
          : strings.customMealMacroRangeError;
    }
    return null;
  }

  Future<void> _submit(AppStrings strings) async {
    if (_isSaving) return;
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final name = _nameController.text.trim();
    final calories = double.parse(_caloriesController.text.trim());
    final protein = double.parse(_proteinController.text.trim());
    final carbs = double.parse(_carbsController.text.trim());
    final fat = double.parse(_fatController.text.trim());

    if (calories == 0 && protein == 0 && carbs == 0 && fat == 0) {
      setState(() => _errorMessage = strings.customMealAtLeastOneValueError);
      return;
    }

    if (!MetricLimits.consistentEnergy(calories, protein, carbs, fat)) {
      setState(() => _errorMessage = strings.inconsistentEnergy);
      return;
    }
    setState(() => _isSaving = true);
    try {
      final notifier = ref.read(customMealsProvider.notifier);
      final saved = _isEditing
          ? await notifier.updateMeal(
              widget.existing!,
              name: name,
              calories: calories,
              proteinG: protein,
              carbsG: carbs,
              fatG: fat,
            )
          : await notifier.createMeal(
              name: name,
              calories: calories,
              proteinG: protein,
              carbsG: carbs,
              fatG: fat,
            );
      if (!mounted) return;
      SoundService.instance.playSuccess();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? strings.customMealUpdatedMessage
                  : strings.customMealSavedMessage,
            ),
          ),
        );
      Navigator.of(context).pop(saved);
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = strings.errorForStatus(null));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.subtleBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing
                          ? strings.editCustomMealTitle
                          : strings.newCustomMealTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.close,
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.secondaryGray,
                  ),
                ],
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                IronErrorBanner(message: _errorMessage!),
              ],
              const SizedBox(height: 10),
              IronTextField(
                key: const ValueKey<String>('custom_meal_name_field'),
                controller: _nameController,
                label: strings.customMealNameLabel,
                hint: strings.customMealNameHint,
                enabled: !_isSaving,
                maxLength: 120,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return strings.customMealNameRequired;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey<String>('custom_meal_calories_field'),
                controller: _caloriesController,
                enabled: !_isSaving,
                textDirection: TextDirection.ltr,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  const NumericInput(),
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                validator: (v) => _validateMacro(v, strings, max: 5000),
                decoration: InputDecoration(
                  labelText: '${strings.caloriesLabel} (${strings.unitKcal})',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey<String>('custom_meal_protein_field'),
                      controller: _proteinController,
                      enabled: !_isSaving,
                      textDirection: TextDirection.ltr,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        const NumericInput(),
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      validator: (v) => _validateMacro(v, strings, max: 500),
                      decoration: InputDecoration(
                        labelText:
                            '${strings.proteinLabel} (${strings.unitGram})',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey<String>('custom_meal_carbs_field'),
                      controller: _carbsController,
                      enabled: !_isSaving,
                      textDirection: TextDirection.ltr,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        const NumericInput(),
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      validator: (v) => _validateMacro(v, strings, max: 500),
                      decoration: InputDecoration(
                        labelText:
                            '${strings.carbsLabel} (${strings.unitGram})',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey<String>('custom_meal_fat_field'),
                      controller: _fatController,
                      enabled: !_isSaving,
                      textDirection: TextDirection.ltr,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        const NumericInput(),
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      validator: (v) => _validateMacro(v, strings, max: 500),
                      decoration: InputDecoration(
                        labelText: '${strings.fatLabel} (${strings.unitGram})',
                      ),
                    ),
                  ),
                ],
              ),
              if (_isEditing) ...[
                const SizedBox(height: 10),
                Text(
                  strings.customMealSeparateNotice,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryGray,
                    fontSize: 11.5,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              IronButton(
                key: const ValueKey<String>('custom_meal_submit_btn'),
                label: _isEditing
                    ? strings.updateCustomMealButton
                    : strings.saveCustomMealButton,
                icon: Icons.check_rounded,
                expanded: true,
                isLoading: _isSaving,
                onPressed: () => _submit(strings),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a modal bottom sheet to log a saved [CustomMeal] into the daily diary.
Future<MealLog?> showLogCustomMealSheet(
  BuildContext context,
  WidgetRef ref, {
  required CustomMeal meal,
  required String initialDateIso,
}) {
  return showModalBottomSheet<MealLog>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.charcoal,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      side: BorderSide(color: AppColors.subtleBorder),
    ),
    builder: (_) =>
        _LogCustomMealSheet(meal: meal, initialDateIso: initialDateIso),
  );
}

class _LogCustomMealSheet extends ConsumerStatefulWidget {
  const _LogCustomMealSheet({required this.meal, required this.initialDateIso});

  final CustomMeal meal;
  final String initialDateIso;

  @override
  ConsumerState<_LogCustomMealSheet> createState() =>
      _LogCustomMealSheetState();
}

class _LogCustomMealSheetState extends ConsumerState<_LogCustomMealSheet> {
  final _formKey = GlobalKey<FormState>();
  final _servingsController = TextEditingController(text: '1');

  MealType? _selectedMealType;
  late DateTime _selectedDate;
  bool _isLogging = false;
  String? _errorMessage;

  static const List<double> _servingPresets = <double>[0.5, 1.0, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    _selectedDate =
        parseIsoDate(widget.initialDateIso) ??
        ref.read(selectedNutritionDateProvider);
  }

  @override
  void dispose() {
    _servingsController.dispose();
    super.dispose();
  }

  double get _currentServings {
    final parsed = double.tryParse(_servingsController.text.trim());
    if (parsed == null || !parsed.isFinite || parsed <= 0) return 1.0;
    return parsed;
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

  Future<void> _submitLog(AppStrings strings) async {
    if (_isLogging) return;
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final servings = double.parse(_servingsController.text.trim());
    final dateIso = formatIsoDate(_selectedDate);

    setState(() => _isLogging = true);
    try {
      final created = await ref
          .read(customMealsProvider.notifier)
          .logCustomMeal(
            meal: widget.meal,
            dateIso: dateIso,
            mealType: _selectedMealType?.apiValue,
            servings: servings,
          );
      final loggedDate = parseIsoDate(created.date) ?? _selectedDate;
      ref.read(selectedNutritionDateProvider.notifier).setDate(loggedDate);

      if (!mounted) return;
      SoundService.instance.playSuccess();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.customMealLoggedMessage)),
        );
      Navigator.of(context).pop(created);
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
        setState(() => _isLogging = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final preview = widget.meal.scaledForServings(_currentServings);
    final dateIso = formatIsoDate(_selectedDate);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.subtleBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.logCustomMealTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.close,
                    onPressed: _isLogging
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.secondaryGray,
                  ),
                ],
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                IronErrorBanner(message: _errorMessage!),
              ],
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.nearBlack,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.subtleBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.meal.name,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${formatMacroValue(preview.calories)} ${strings.unitKcal}',
                          style: textTheme.titleSmall?.copyWith(
                            color: AppColors.kiwiLime,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: MacroMetricTile(
                            label: strings.proteinLabel,
                            value:
                                '${formatMacroValue(preview.proteinG)} ${strings.unitGram}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: MacroMetricTile(
                            label: strings.carbsLabel,
                            value:
                                '${formatMacroValue(preview.carbsG)} ${strings.unitGram}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: MacroMetricTile(
                            label: strings.fatLabel,
                            value:
                                '${formatMacroValue(preview.fatG)} ${strings.unitGram}',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                strings.servingsLabel,
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.secondaryGray,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _servingPresets)
                    _ChoiceChipPill(
                      label: '${formatMacroValue(preset)}×',
                      selected: (_currentServings - preset).abs() < 0.01,
                      onTap: _isLogging
                          ? null
                          : () {
                              setState(() {
                                _servingsController.text = formatMacroValue(
                                  preset,
                                );
                              });
                            },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const ValueKey<String>('custom_meal_servings_field'),
                controller: _servingsController,
                enabled: !_isLogging,
                textDirection: TextDirection.ltr,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  const NumericInput(),
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                ],
                validator: (v) {
                  final parsed = double.tryParse((v ?? '').trim());
                  if (parsed == null ||
                      !parsed.isFinite ||
                      parsed < 0.1 ||
                      parsed > 20) {
                    return strings.servingsRangeError;
                  }
                  final base = widget.meal.toBackendFoodSpec().baseQuantityG;
                  if (base * parsed > 5000.0) {
                    return strings.servingsRangeError;
                  }
                  return null;
                },
                decoration: InputDecoration(labelText: strings.servingsLabel),
              ),
              const SizedBox(height: 14),
              Text(
                strings.mealTypeLabel,
                style: textTheme.labelLarge?.copyWith(
                  color: AppColors.secondaryGray,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ChoiceChipPill(
                    label: strings.mealTypeAnyNone,
                    selected: _selectedMealType == null,
                    onTap: _isLogging
                        ? null
                        : () => setState(() => _selectedMealType = null),
                  ),
                  for (final type in MealType.values)
                    _ChoiceChipPill(
                      label: strings.translateMealType(type.apiValue),
                      selected: _selectedMealType == type,
                      onTap: _isLogging
                          ? null
                          : () => setState(() => _selectedMealType = type),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _isLogging ? null : _pickDate,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.nearBlack,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.subtleBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: AppColors.kiwiLime,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        strings.mealDateLabel,
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.secondaryGray,
                        ),
                      ),
                      const Spacer(),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          dateIso,
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              IronButton(
                key: const ValueKey<String>('confirm_log_custom_meal_btn'),
                label: strings.logCustomMealTitle,
                icon: Icons.check_rounded,
                expanded: true,
                isLoading: _isLogging,
                onPressed: () => _submitLog(strings),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceChipPill extends StatelessWidget {
  const _ChoiceChipPill({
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
