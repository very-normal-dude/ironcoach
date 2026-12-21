import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/api_base_url_provider.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../core/widgets/iron_text_field.dart';
import '../../../data/models/streak_freeze.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../coach/application/coach_preferences.dart';
import '../../home/application/home_tour_provider.dart';
import '../../nutrition/presentation/nutrition_preview_dialog.dart';
import '../application/settings_provider.dart';
import 'change_password_screen.dart';

/// Dedicated Settings screen (`/settings`) backed by [LocalSettingsRepository].
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _serverUrlController;
  bool _developerOptionsUnlocked = false;
  bool _isSigningOut = false;
  bool _isSwitchingAccount = false;
  bool _isDeletingAccount = false;
  int _versionTapCount = 0;
  String? _serverUrlError;

  @override
  void initState() {
    super.initState();
    _serverUrlController = TextEditingController(
      text: ref.read(apiBaseUrlProvider),
    );
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    super.dispose();
  }

  Future<void> _applyServerUrl(AppStrings strings) async {
    final raw = _serverUrlController.text.trim();
    final uri = Uri.tryParse(raw);
    final isValid =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;

    if (!isValid) {
      setState(() => _serverUrlError = strings.serverUrlInvalid);
      return;
    }

    setState(() => _serverUrlError = null);
    await ref.read(apiBaseUrlProvider.notifier).setBaseUrl(raw);
    if (mounted) {
      _serverUrlController.text = ref.read(apiBaseUrlProvider);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.serverUrlSaved)));
    }
  }

  Future<void> _resetServerUrl(AppStrings strings) async {
    setState(() => _serverUrlError = null);
    await ref.read(apiBaseUrlProvider.notifier).resetBaseUrl();
    if (mounted) {
      _serverUrlController.text = ref.read(apiBaseUrlProvider);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(strings.serverUrlReset)));
    }
  }

  void _onVersionTap(AppStrings strings) {
    if (_developerOptionsUnlocked) return;
    HapticFeedback.selectionClick();
    final next = _versionTapCount + 1;
    if (next >= 5) {
      setState(() {
        _versionTapCount = 0;
        _developerOptionsUnlocked = true;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.developerOptionsUnlocked)),
        );
    } else {
      setState(() => _versionTapCount = next);
    }
  }

  Future<void> _replayAppTour() async {
    await ref.read(homeTourProvider.notifier).replayTour();
    if (!mounted) return;
    context.go(AppRoutes.home);
  }

  Future<bool> _confirmSessionDialog({
    required String title,
    required String body,
    required String confirmLabel,
    required AppStrings strings,
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: destructive
                ? AppColors.errorRed.withValues(alpha: 0.45)
                : AppColors.subtleBorder,
          ),
        ),
        title: Text(
          title,
          style: Theme.of(
            dialogContext,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        content: Text(
          body,
          style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
            color: AppColors.secondaryGray,
            height: 1.45,
          ),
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
              confirmLabel,
              style: TextStyle(
                color: destructive ? AppColors.errorRed : AppColors.kiwiLime,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _signOut(AppStrings strings) async {
    if (_isSigningOut || _isSwitchingAccount || _isDeletingAccount) return;
    final confirmed = await _confirmSessionDialog(
      title: strings.signOutConfirmTitle,
      body: strings.signOutConfirmBody,
      confirmLabel: strings.signOut,
      strings: strings,
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSigningOut = true);
    final router = ref.read(routerProvider);
    try {
      await ref.read(authProvider.notifier).logout();
      router.go(AppRoutes.welcome);
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  Future<void> _switchAccount(AppStrings strings) async {
    if (_isSwitchingAccount || _isSigningOut || _isDeletingAccount) return;
    final confirmed = await _confirmSessionDialog(
      title: strings.switchAccountConfirmTitle,
      body: strings.switchAccountConfirmBody,
      confirmLabel: strings.switchAccount,
      strings: strings,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSwitchingAccount = true);
    final router = ref.read(routerProvider);
    try {
      await ref.read(authProvider.notifier).logout();
      router.go(AppRoutes.login);
    } finally {
      if (mounted) {
        setState(() => _isSwitchingAccount = false);
      }
    }
  }

  Future<void> _confirmDeleteAccount(AppStrings strings) async {
    if (_isDeletingAccount || _isSigningOut || _isSwitchingAccount) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: AppColors.errorRed.withValues(alpha: 0.45)),
        ),
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.errorRed,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                strings.deleteAccountTitle,
                style: Theme.of(
                  dialogContext,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            strings.deleteAccountConfirmBody,
            style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
              color: AppColors.secondaryGray,
              height: 1.45,
            ),
          ),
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
            key: const ValueKey<String>('confirm_delete_account_btn'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              strings.deleteAccountConfirmAction,
              style: const TextStyle(
                color: AppColors.errorRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingAccount = true);
    try {
      await ref.read(authProvider.notifier).clearLocalAccountData();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.deleteAccountLocalClearedNotice)),
        );
      context.go(AppRoutes.login);
    } finally {
      if (mounted) {
        setState(() => _isDeletingAccount = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final settings = ref.watch(settingsProvider);
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final userId = ref.watch(authProvider.select((s) => s.user?.id));
    final coach = ref.watch(coachPreferencesProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      appBar: AppBar(title: Text(strings.settingsTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isGuest) ...[
                    GuestModeHeaderCard(
                      strings: strings,
                      onSignInTap: () => exitGuestAndOpenAuth(context, ref),
                    ),
                    const SizedBox(height: 20),
                  ],
                  _SectionLabel(label: strings.settingsLanguageDisplaySection),
                  const SizedBox(height: 10),
                  IronCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          strings.languageLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _SettingsChoiceChip(
                                label: strings.languageArabic,
                                selected: locale.languageCode == 'ar',
                                onTap: () => ref
                                    .read(localeProvider.notifier)
                                    .setLocale(const Locale('ar')),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SettingsChoiceChip(
                                label: strings.languageEnglish,
                                selected: locale.languageCode == 'en',
                                onTap: () => ref
                                    .read(localeProvider.notifier)
                                    .setLocale(const Locale('en')),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          strings.experienceLevelLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _SettingsChoiceChip(
                                label: strings.experienceBeginnerTitle,
                                selected:
                                    settings.experienceLevel ==
                                    TrainingExperienceLevel.beginner,
                                onTap: () {
                                  SoundService.instance.playTap();
                                  notifier.setExperienceLevel(
                                    TrainingExperienceLevel.beginner,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SettingsChoiceChip(
                                label: strings.experienceIntermediateTitle,
                                selected:
                                    settings.experienceLevel ==
                                    TrainingExperienceLevel.intermediate,
                                onTap: () {
                                  SoundService.instance.playTap();
                                  notifier.setExperienceLevel(
                                    TrainingExperienceLevel.intermediate,
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _SettingsChoiceChip(
                                label: strings.experienceAdvancedTitle,
                                selected:
                                    settings.experienceLevel ==
                                    TrainingExperienceLevel.advanced,
                                onTap: () {
                                  SoundService.instance.playTap();
                                  notifier.setExperienceLevel(
                                    TrainingExperienceLevel.advanced,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (!isGuest && userId != null) ...[
                    _SectionLabel(label: strings.navAiCoach),
                    const SizedBox(height: 10),
                    IronCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(strings.chatPersonalContext),
                            subtitle: Text(
                              strings.chatPersonalContextDisclosure,
                            ),
                            value: coach.asData?.value.personalize ?? false,
                            onChanged: coach.asData == null
                                ? null
                                : (enabled) => ref
                                      .read(coachPreferencesProvider.notifier)
                                      .setPersonalize(enabled),
                          ),
                          const Divider(),
                          _ActionTile(
                            icon: Icons.restaurant_outlined,
                            title: strings.weeklyNutritionSetup,
                            subtitle: coach.asData?.value.nutrition != null
                                ? strings.weeklyNutritionEnabled
                                : strings.weeklyNutritionDisabled,
                            onTap: () async {
                              if (coach.asData == null) return;
                              await showDialog<String>(
                                context: context,
                                builder: (_) => NutritionPreviewDialog(
                                  userId: userId,
                                  forWeeklyPlan: true,
                                ),
                              );
                            },
                          ),
                          if (coach.asData?.value.nutrition != null)
                            TextButton(
                              onPressed: () => ref
                                  .read(coachPreferencesProvider.notifier)
                                  .setNutrition(null),
                              child: Text(strings.weeklyNutritionDisable),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  _SectionLabel(label: strings.settingsSoundFeedbackSection),
                  const SizedBox(height: 10),
                  IronCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    child: Column(
                      children: [
                        _SettingsSwitchRow(
                          icon: Icons.graphic_eq_rounded,
                          label: strings.soundEffectsLabel,
                          subtitle: strings.soundEffectsSubtitle,
                          value: settings.soundEffectsEnabled,
                          onChanged: (enabled) =>
                              notifier.setSoundEffectsEnabled(enabled),
                        ),
                        const Divider(),
                        _SettingsSwitchRow(
                          icon: Icons.keyboard_outlined,
                          label: strings.typingSoundLabel,
                          subtitle: strings.typingSoundSubtitle,
                          value:
                              settings.soundEffectsEnabled &&
                              settings.typingSoundEnabled,
                          onChanged: settings.soundEffectsEnabled
                              ? notifier.setTypingSoundEnabled
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel(label: strings.settingsWorkoutWeightsSection),
                  const SizedBox(height: 10),
                  IronCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          strings.weightPrecisionLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _SettingsChoiceChip(
                                label: '0.5 ${strings.unitKg}',
                                selected: settings.weightPrecisionKg == 0.5,
                                onTap: () => notifier.setWeightPrecision(0.5),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SettingsChoiceChip(
                                label: '0.25 ${strings.unitKg}',
                                selected: settings.weightPrecisionKg == 0.25,
                                onTap: () => notifier.setWeightPrecision(0.25),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          strings.weightStepLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            for (final step in const <double>[
                              1.25,
                              2.5,
                              5.0,
                            ]) ...[
                              if (step != 1.25) const SizedBox(width: 8),
                              Expanded(
                                child: _SettingsChoiceChip(
                                  label:
                                      '${step % 1 == 0 ? step.toStringAsFixed(0) : step} ${strings.unitKg}',
                                  selected: settings.weightStepKg == step,
                                  onTap: () => notifier.setWeightStep(step),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel(label: strings.settingsRestTimerSection),
                  const SizedBox(height: 10),
                  IronCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    child: Column(
                      children: [
                        _SettingsSwitchRow(
                          icon: Icons.vibration_rounded,
                          label: strings.restVibrationLabel,
                          value: settings.restVibrationEnabled,
                          onChanged: (v) {
                            SoundService.instance.playTap();
                            notifier.setRestVibration(v);
                          },
                        ),
                        const Divider(),
                        _SettingsSwitchRow(
                          icon: Icons.flash_on_rounded,
                          label: strings.restFlashLabel,
                          value: settings.restFlashEnabled,
                          onChanged: (v) {
                            SoundService.instance.playTap();
                            notifier.setRestFlash(v);
                          },
                        ),
                        const Divider(),
                        _SettingsSwitchRow(
                          icon: Icons.volume_up_rounded,
                          label: strings.restSoundCueLabel,
                          value: settings.restSoundCueEnabled,
                          onChanged: (v) {
                            SoundService.instance.playTap();
                            notifier.setRestSoundCue(v);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel(label: strings.settingsStreakFreezeSection),
                  const SizedBox(height: 10),
                  const _StreakFreezeCard(),
                  const SizedBox(height: 20),
                  _SectionLabel(label: strings.aboutAppTitle),
                  const SizedBox(height: 10),
                  IronCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ActionTile(
                          icon: Icons.explore_outlined,
                          title: strings.replayAppTour,
                          subtitle: strings.replayAppTourSubtitle,
                          onTap: _replayAppTour,
                        ),
                        const SizedBox(height: 12),
                        IronTactile(
                          pressedScale: 0.98,
                          child: InkWell(
                            key: const ValueKey<String>(
                              'settings_version_tile',
                            ),
                            onTap: () => _onVersionTap(strings),
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.nearBlack,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: _developerOptionsUnlocked
                                      ? AppColors.electricBlue.withValues(
                                          alpha: 0.45,
                                        )
                                      : AppColors.subtleBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _developerOptionsUnlocked
                                        ? Icons.lock_open_rounded
                                        : Icons.info_outline_rounded,
                                    size: 18,
                                    color: _developerOptionsUnlocked
                                        ? AppColors.electricBlue
                                        : AppColors.secondaryGray,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      strings.appVersionLabel,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: AppColors.secondaryGray,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      strings.appVersionValue,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: AppColors.offWhite,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    switchInCurve: Curves.easeOutCubic,
                    child: !_developerOptionsUnlocked
                        ? const SizedBox.shrink()
                        : Padding(
                            key: const ValueKey<String>('settings_dev_options'),
                            padding: const EdgeInsets.only(top: 16),
                            child: IronCard(
                              padding: const EdgeInsets.all(18),
                              borderColor: AppColors.electricBlue.withValues(
                                alpha: 0.45,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.developer_mode_rounded,
                                        color: AppColors.electricBlue,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          strings.developerOptionsTitle,
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => setState(() {
                                          _developerOptionsUnlocked = false;
                                          _versionTapCount = 0;
                                        }),
                                        child: Text(
                                          strings.developerOptionsHide,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  IronTextField(
                                    controller: _serverUrlController,
                                    label: strings.serverUrlLabel,
                                    hint: strings.serverUrlHint,
                                    textDirection: TextDirection.ltr,
                                    keyboardType: TextInputType.url,
                                    prefixIcon: const Icon(
                                      Icons.dns_outlined,
                                      color: AppColors.electricBlue,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    strings.serverUrlHelper,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: AppColors.secondaryGray,
                                    ),
                                  ),
                                  if (_serverUrlError != null) ...[
                                    const SizedBox(height: 10),
                                    IronErrorBanner(message: _serverUrlError!),
                                  ],
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: IronButton(
                                          label: strings.applyUrl,
                                          variant: IronButtonVariant.secondary,
                                          onPressed: () =>
                                              _applyServerUrl(strings),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: IronButton(
                                          label: strings.resetUrl,
                                          variant: IronButtonVariant.ghost,
                                          onPressed: () =>
                                              _resetServerUrl(strings),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel(label: strings.settingsLegalSection),
                  const SizedBox(height: 10),
                  IronCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ActionTile(
                          icon: Icons.privacy_tip_outlined,
                          title: strings.privacyPolicyTitle,
                          subtitle: strings.privacyPolicySubtitle,
                          onTap: () => context.push(AppRoutes.privacyPolicy),
                        ),
                        const SizedBox(height: 10),
                        _ActionTile(
                          icon: Icons.description_outlined,
                          title: strings.termsOfServiceTitle,
                          subtitle: strings.termsOfServiceSubtitle,
                          onTap: () => context.push(AppRoutes.termsOfService),
                        ),
                      ],
                    ),
                  ),
                  if (!isGuest) ...[
                    const SizedBox(height: 20),
                    _SectionLabel(label: strings.accountControlsSectionTitle),
                    const SizedBox(height: 10),
                    IronCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          IronButton(
                            label: strings.changePassword,
                            icon: Icons.lock_outline,
                            variant: IronButtonVariant.secondary,
                            expanded: true,
                            onPressed:
                                (_isSigningOut ||
                                    _isDeletingAccount ||
                                    _isSwitchingAccount)
                                ? null
                                : () async {
                                    final changed = await Navigator.of(context)
                                        .push<bool>(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                const ChangePasswordScreen(),
                                          ),
                                        );
                                    if (changed == true && context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            strings.passwordChanged,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                          ),
                          const SizedBox(height: 14),
                          const Divider(),
                          const SizedBox(height: 14),
                          Text(
                            strings.switchAccountSubtitle,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.secondaryGray,
                            ),
                          ),
                          const SizedBox(height: 12),
                          IronButton(
                            key: const ValueKey<String>(
                              'settings_switch_account_btn',
                            ),
                            label: strings.switchAccount,
                            icon: Icons.swap_horiz_rounded,
                            variant: IronButtonVariant.secondary,
                            expanded: true,
                            isLoading: _isSwitchingAccount,
                            onPressed: (_isSigningOut || _isDeletingAccount)
                                ? null
                                : () => _switchAccount(strings),
                          ),
                          const SizedBox(height: 14),
                          const Divider(),
                          const SizedBox(height: 14),
                          Text(
                            strings.signOutSubtitle,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.secondaryGray,
                            ),
                          ),
                          const SizedBox(height: 12),
                          IronButton(
                            key: const ValueKey<String>(
                              'settings_sign_out_btn',
                            ),
                            label: strings.signOut,
                            icon: Icons.logout_rounded,
                            variant: IronButtonVariant.danger,
                            expanded: true,
                            isLoading: _isSigningOut,
                            onPressed:
                                (_isSwitchingAccount || _isDeletingAccount)
                                ? null
                                : () => _signOut(strings),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _SectionLabel(label: strings.settingsAccountDataSection),
                    const SizedBox(height: 10),
                    IronCard(
                      padding: const EdgeInsets.all(18),
                      borderColor: AppColors.errorRed.withValues(alpha: 0.35),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            strings.deleteAccountSubtitle,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.secondaryGray,
                            ),
                          ),
                          const SizedBox(height: 14),
                          IronButton(
                            key: const ValueKey<String>(
                              'settings_delete_account_btn',
                            ),
                            label: strings.deleteAccountTitle,
                            icon: Icons.delete_forever_outlined,
                            variant: IronButtonVariant.danger,
                            expanded: true,
                            isLoading: _isDeletingAccount,
                            onPressed: (_isSigningOut || _isSwitchingAccount)
                                ? null
                                : () => _confirmDeleteAccount(strings),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StreakFreezeCard extends ConsumerWidget {
  const _StreakFreezeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final freeze = ref.watch(streakFreezeProvider);
    final notifier = ref.read(streakFreezeProvider.notifier);
    final today = ref.watch(streakTodayProvider);
    final left = freeze.remaining(today);
    final active = left > 0;
    final textTheme = Theme.of(context).textTheme;
    final lastDay = today.add(Duration(days: left - 1));
    final buttonStyle = IconButton.styleFrom(
      backgroundColor: AppColors.nearBlack,
      foregroundColor: AppColors.offWhite,
      disabledForegroundColor: AppColors.secondaryGray,
      minimumSize: const Size.square(48),
    );
    return IronCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsSwitchRow(
            key: const ValueKey('streak_freeze_toggle'),
            icon: Icons.ac_unit_rounded,
            iconColor: AppColors.electricBlue,
            label: strings.streakFreezeEnableLabel,
            value: active,
            onChanged: notifier.setEnabled,
          ),
          const SizedBox(height: 4),
          Text(
            active
                ? strings.streakFreezeThrough(
                    MaterialLocalizations.of(context).formatMediumDate(lastDay),
                    left,
                  )
                : strings.streakFreezeEnableSubtitle,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.offWhite.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 16),
          Text(strings.streakFreezeDuration, style: textTheme.labelLarge),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                style: buttonStyle,
                tooltip: strings.streakFreezeRemoveDay,
                onPressed: (active ? left : freeze.days) > 1
                    ? () => notifier.setDays(freeze.days - 1)
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  label: strings.streakFreezeDuration,
                  child: Text(
                    '${freeze.days}',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: active ? AppColors.kiwiLime : AppColors.offWhite,
                    ),
                  ),
                ),
              ),
              IconButton(
                style: buttonStyle,
                tooltip: strings.streakFreezeAddDay,
                onPressed: freeze.days < StreakFreeze.maxDays
                    ? () => notifier.setDays(freeze.days + 1)
                    : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}

class _SettingsChoiceChip extends StatelessWidget {
  const _SettingsChoiceChip({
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
      pressedScale: 0.96,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            SoundService.instance.playTap();
            onTap();
          },
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.kiwiLime : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(18),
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
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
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

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    super.key,
    required this.icon,
    this.iconColor = AppColors.kiwiLime,
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: iconColor.withValues(alpha: 0.4)),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.offWhite,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: AppColors.nearBlack,
            activeTrackColor: AppColors.kiwiLime,
            inactiveThumbColor: AppColors.secondaryGray,
            inactiveTrackColor: AppColors.nearBlack,
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return IronTactile(
      pressedScale: 0.975,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            SoundService.instance.playTap();
            onTap();
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.nearBlack,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.subtleBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.kiwiLime.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.kiwiLime.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Icon(icon, color: AppColors.kiwiLime, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.offWhite,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryGray,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.secondaryGray,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
