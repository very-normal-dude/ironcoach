import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/l10n/nutrition_preview_strings.dart';
import '../../../core/l10n/nutrition_saved_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/nutrition_preview.dart';
import '../../../data/repositories/bodyweight_repository.dart';
import '../../../data/repositories/nutrition_preview_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../coach/application/coach_preferences.dart';

class NutritionPreviewDialog extends ConsumerStatefulWidget {
  const NutritionPreviewDialog({
    super.key,
    required this.userId,
    this.forWeeklyPlan = false,
    this.forCoachChat = false,
    this.allowTrainingOnly = false,
  });

  final bool forWeeklyPlan;
  final bool forCoachChat;
  final bool allowTrainingOnly;

  final int userId;

  @override
  ConsumerState<NutritionPreviewDialog> createState() =>
      _NutritionPreviewDialogState();
}

enum _Answer {
  yes(true),
  no(false),
  unsure(null);

  const _Answer(this.value);
  final bool? value;
}

class _NutritionPreviewDialogState
    extends ConsumerState<NutritionPreviewDialog> {
  final _form = GlobalKey<FormState>();
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();

  String? _sex;
  String? _activity;
  _Answer? _pregnancy;
  _Answer? _eatingDisorder;
  _Answer? _other;
  bool _adaptive = false;
  bool _macros = false;
  String? _goal;
  _Answer? _training;
  _Answer? _stable;
  bool _loading = false;
  NutritionPreview? _result;
  ApiException? _error;
  bool _saved = false;
  bool _saveFailed = false;
  bool _expired = false;
  bool _shareOnce = false;
  late final String _server;

  @override
  void initState() {
    super.initState();
    _server = ref.read(apiClientProvider).baseUrl;
    final profile = ref.read(authProvider).user;
    if (profile == null || profile.id != widget.userId) {
      return;
    }
    _age.text = profile.age?.toString() ?? '';
    _height.text = profile.heightCm?.toString() ?? '';
    _weight.text = profile.weightKg?.toString() ?? '';
    if (widget.forCoachChat || widget.forWeeklyPlan) {
      _loadLatestWeight();
      _goal = profile.goal;
    }
  }

  Future<void> _loadLatestWeight() async {
    final initial = _weight.text;
    final server = ref.read(apiClientProvider).baseUrl;
    try {
      final weight = await latestCoachWeight(
        ref.read(bodyweightRepositoryProvider),
        widget.userId,
        server,
      );
      if (!mounted ||
          ref.read(apiClientProvider).baseUrl != server ||
          _authenticatedUserId(ref.read(authProvider)) != widget.userId ||
          _weight.text != initial ||
          _loading ||
          _result != null) {
        return;
      }
      if (weight != null) {
        setState(() => _weight.text = weight.toStringAsFixed(2));
      }
    } on ApiException {
      // The editable profile weight remains available if history cannot load.
    }
  }

  @override
  void dispose() {
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  static int? _authenticatedUserId(AuthState auth) =>
      auth.isAuthenticated ? auth.user?.id : null;

  String _numericText(TextEditingController controller) {
    return controller.text.trim().replaceAllMapped(RegExp('[٠-٩۰-۹٫,]'), (
      match,
    ) {
      final code = match[0]!.codeUnitAt(0);
      if (code == 0x066B || code == 0x002C) return '.';
      return code >= 0x06F0
          ? (code - 0x06F0).toString()
          : (code - 0x0660).toString();
    });
  }

  void _edit(VoidCallback update) {
    setState(() {
      update();
      _result = null;
      _shareOnce = false;
      _saved = _saveFailed = _expired = false;
      _error = null;
    });
  }

  Future<void> _save() async {
    final receipt = _result?.receipt;
    if (receipt == null ||
        _loading ||
        _saved ||
        _authenticatedUserId(ref.read(authProvider)) != widget.userId) {
      return;
    }
    setState(() {
      _loading = true;
      _saveFailed = false;
    });
    try {
      await ref
          .read(nutritionPreviewRepositoryProvider)
          .save(widget.userId, receipt);
      if (mounted) setState(() => _saved = true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _saveFailed = true;
          _expired = error.statusCode == 410;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (_loading ||
        _authenticatedUserId(ref.read(authProvider)) != widget.userId ||
        !_form.currentState!.validate()) {
      return;
    }
    setState(() {
      _loading = true;
      _result = null;
      _shareOnce = false;
      _saved = _saveFailed = _expired = false;
      _error = null;
    });

    try {
      final result = await ref
          .read(nutritionPreviewRepositoryProvider)
          .estimate(
            includeMacros: _macros,
            goal: _goal,
            resistanceTraining: _training?.value,
            previewAccount: widget.userId,
            adaptiveAccount: _adaptive || _macros ? widget.userId : null,
            activityStable: _stable?.value,
            age: int.tryParse(_numericText(_age)),
            heightCm: double.tryParse(_numericText(_height)),
            weightKg: double.tryParse(_numericText(_weight)),
            equationSex: _sex == 'unsure' ? null : _sex,
            activityLevel: _activity == 'unsure' ? null : _activity,
            pregnantOrLactating: _pregnancy?.value,
            eatingDisorderRisk: _eatingDisorder?.value,
            otherContraindication: _other?.value,
          );
      if (mounted) setState(() => _result = result);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error);
    } on TypeError {
      if (mounted) {
        setState(
          () => _error = const ApiException(message: 'Invalid estimate'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _includeNutrition() async {
    final receipt = _result?.receipt;
    if (!_shareOnce ||
        receipt == null ||
        _loading ||
        ref.read(apiClientProvider).baseUrl != _server ||
        _authenticatedUserId(ref.read(authProvider)) != widget.userId) {
      return;
    }
    if (widget.forWeeklyPlan) {
      if (_sex == null ||
          _activity == null ||
          _pregnancy?.value != false ||
          _eatingDisorder?.value != false ||
          _other?.value != false) {
        return;
      }
      final setup = WeeklyNutritionSetup(
        age: int.parse(_numericText(_age)),
        heightCm: double.parse(_numericText(_height)),
        weightKg: double.parse(_numericText(_weight)),
        sex: _sex!,
        activity: _activity!,
        adaptive: _adaptive,
        macros: _macros,
        goal: _goal,
        training: _training?.value,
        stable: _stable?.value,
      );
      setState(() => _loading = true);
      // Initialise the account's preference scope before saving.
      final preferences = ref.read(coachPreferencesProvider.notifier);
      await ref.read(coachPreferencesProvider.future);
      if (!mounted ||
          ref.read(apiClientProvider).baseUrl != _server ||
          _authenticatedUserId(ref.read(authProvider)) != widget.userId) {
        return;
      }
      await preferences.setNutrition(setup);
      if (!mounted) return;
    }
    if (mounted &&
        ref.read(apiClientProvider).baseUrl == _server &&
        _authenticatedUserId(ref.read(authProvider)) == widget.userId) {
      Navigator.of(context).pop(receipt);
    }
  }

  Widget _number(
    TextEditingController controller,
    String label,
    AppStrings strings, {
    required int min,
    required int max,
    bool integer = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        enabled: !_loading,
        decoration: InputDecoration(labelText: label),
        keyboardType: TextInputType.numberWithOptions(decimal: !integer),
        onChanged: (_) => _edit(() {}),
        validator: (_) {
          final input = _numericText(controller);
          if (input.isEmpty) return null;
          final value = integer ? int.tryParse(input) : double.tryParse(input);
          if (value == null || !value.isFinite || value < min || value > max) {
            return strings.previewRange(min, max);
          }
          return null;
        },
      ),
    );
  }

  Widget _choice<T>(
    String label,
    Map<T, String> options,
    ValueChanged<T?> update, {
    T? initialValue,
    bool locked = false,
    Key? fieldKey,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<T>(
        key: fieldKey,
        initialValue: initialValue,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final option in options.entries)
            DropdownMenuItem(
              value: option.key,
              child: Text(option.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: _loading || locked
            ? null
            : (value) => _edit(() => update(value)),
      ),
    );
  }

  Widget _question(
    String question,
    Map<_Answer, String> answers,
    String label,
    ValueChanged<_Answer?> update,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [Text(question), _choice(label, answers, update)],
    );
  }

  String? _feedback(AppStrings strings) {
    final error = _error;
    if (error != null) {
      if (error.isNetworkError || error.isTimeout || error.isValidationError) {
        // Use the localized status, without displaying raw screening data.
        return error.isValidationError
            ? strings.errorForStatus(422)
            : error.localizedMessage(strings);
      }
      return strings.previewUnavailable;
    }
    final result = _result;
    if (result == null) return null;
    final estimate = result.maintenanceKcalPerDay;
    final uncertainty = result.modelRmseKcalPerDay;
    if (result.status == 'initial_estimate' &&
        result.ruleCode == 'NASEM_2023_ADULT_EER' &&
        estimate != null &&
        uncertainty != null) {
      final format = NumberFormat.decimalPattern(strings.langCode);
      return [
        if (_adaptive || _macros) strings.initialLabel,
        strings.previewResult(format.format(estimate)),
        strings.previewUncertainty(format.format(uncertainty)),
        if (_adaptive && result.period != null) result.period!,
        if (_adaptive)
          strings.adaptiveFeedback(
            result.adaptiveCode,
            result.adaptiveKcal == null
                ? null
                : format.format(result.adaptiveKcal),
          ),
        if (result.macros != null) strings.macroFeedback(result.macros!),
      ].join('\n\n');
    }
    return strings.previewDecline(result.ruleCode);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.forLocale(ref.watch(localeProvider));
    final userId = ref.watch(authProvider.select(_authenticatedUserId));
    if (userId != widget.userId ||
        ref.watch(apiClientProvider).baseUrl != _server) {
      return AlertDialog(
        title: Text(strings.previewTitle),
        content: Text(strings.previewUnavailable),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(strings.cancel),
          ),
        ],
      );
    }
    final answers = {
      _Answer.yes: strings.previewYes,
      _Answer.no: strings.previewNo,
      _Answer.unsure: strings.previewUnsure,
    };
    final feedback = _feedback(strings);

    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.forWeeklyPlan
            ? strings.weeklyNutritionSetup
            : strings.previewTitle,
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.forWeeklyPlan
                    ? strings.weeklyNutritionSetupIntro
                    : strings.previewIntro,
              ),
              const SizedBox(height: 12),
              _number(
                _age,
                strings.previewAge,
                strings,
                min: 0,
                max: 120,
                integer: true,
              ),
              _number(
                _height,
                strings.previewHeight,
                strings,
                min: 100,
                max: 250,
              ),
              _number(
                _weight,
                strings.previewWeight,
                strings,
                min: 25,
                max: 350,
              ),
              _choice(
                strings.previewSex,
                {
                  'female': strings.previewFemale,
                  'male': strings.previewMale,
                  'unsure': strings.previewUnsure,
                },
                (value) {
                  if (_sex == value) return;
                  _sex = value;
                  _pregnancy = value == 'male' ? _Answer.no : null;
                },
              ),
              Text(strings.previewActivityHelp),
              _choice(strings.previewActivity, {
                'inactive': strings.previewInactive,
                'low_active': strings.previewLowActive,
                'active': strings.previewActive,
                'very_active': strings.previewVeryActive,
                'unsure': strings.previewUnsure,
              }, (value) => _activity = value),
              const SizedBox(height: 8),
              Text(strings.previewHealthIntro),
              const SizedBox(height: 12),
              Text(strings.previewPregnancy),
              _choice(
                strings.previewAnswer,
                answers,
                (value) => _pregnancy = value,
                fieldKey: ValueKey('pregnancy-$_sex'),
                initialValue: _pregnancy,
                locked: _sex == 'male',
              ),
              _question(
                strings.previewEatingDisorder,
                answers,
                strings.previewAnswer,
                (value) => _eatingDisorder = value,
              ),
              _question(
                strings.previewOther,
                answers,
                strings.previewAnswer,
                (value) => _other = value,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(strings.adaptiveLabel),
                value: _adaptive,
                onChanged: _loading
                    ? null
                    : (value) => _edit(() {
                        _adaptive = value;
                        if (!_macros) _stable = null;
                      }),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(strings.macroOption),
                value: _macros,
                onChanged: _loading
                    ? null
                    : (value) => _edit(() {
                        _macros = value == true;
                        _goal = null;
                        _training = null;
                        if (!_adaptive) _stable = null;
                      }),
              ),
              if (_adaptive || _macros)
                _question(
                  strings.stableActivityQuestion,
                  answers,
                  strings.previewAnswer,
                  (value) => _stable = value,
                ),
              if (_macros) ...[
                _choice(strings.macroGoal, {
                  for (final goal in [
                    'maintain',
                    'gain_strength',
                    'build_muscle',
                    'lose_fat',
                  ])
                    goal: strings.translateGoal(goal),
                }, (value) => _goal = value),
                _question(
                  strings.trainingQuestion,
                  answers,
                  strings.previewAnswer,
                  (value) => _training = value,
                ),
              ],
              if (feedback != null)
                Semantics(liveRegion: true, child: Text(feedback)),
              if ((widget.forWeeklyPlan || widget.forCoachChat) &&
                  _result?.receipt != null) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    widget.forCoachChat
                        ? strings.chatNutritionConsent
                        : strings.planConsent,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  value: _shareOnce,
                  onChanged: _loading
                      ? null
                      : (value) => setState(() => _shareOnce = value == true),
                ),
                FilledButton(
                  onPressed: !_shareOnce || _loading ? null : _includeNutrition,
                  child: Text(
                    widget.forCoachChat
                        ? strings.chatAttachNutrition
                        : strings.combinedPlan,
                  ),
                ),
              ],
              if (!widget.forWeeklyPlan &&
                  !widget.forCoachChat &&
                  _result?.receipt != null &&
                  !_expired)
                TextButton.icon(
                  icon: const Icon(Icons.bookmark_outline),
                  onPressed: _loading || _saved ? null : _save,
                  label: Text(
                    _saved ? strings.savedNotice : strings.savePreview,
                  ),
                ),
              if (_saveFailed)
                Text(_expired ? strings.previewExpired : strings.historyError),
              if (_loading) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.allowTrainingOnly)
          TextButton(
            onPressed: _loading ? null : () => Navigator.of(context).pop(''),
            child: Text(strings.weeklyTrainingOnly),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: Text(strings.previewSubmit),
        ),
      ],
    );
  }
}
