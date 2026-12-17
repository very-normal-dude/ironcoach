import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/numeric_input.dart';
import '../../../core/config/api_base_url_provider.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/goal_selector_card.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_profile_avatar.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../core/widgets/iron_text_field.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_tour_provider.dart';
import '../../settings/application/settings_provider.dart';
import '../application/profile_avatar_provider.dart';
import 'avatar_crop_dialog.dart';

/// Profile, body metrics, language switcher, server URL override, and logout.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _profileFormKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late final TextEditingController _heightController;
  late final TextEditingController _weightController;
  late final TextEditingController _serverUrlController;

  late String _selectedGoal;
  late TrainingExperienceLevel _selectedExperience;
  bool _isSavingProfile = false;
  bool _isLoggingOut = false;
  bool _isSwitchingAccount = false;
  bool _developerOptionsUnlocked = false;
  int _versionTapCount = 0;
  String? _profileError;
  String? _serverUrlError;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    final user = auth.user;
    _nameController = TextEditingController(text: auth.displayName ?? '');
    _selectedGoal = (user?.goal != null && user!.goal!.trim().isNotEmpty)
        ? user.goal!
        : GoalOption.values.first.apiValue;
    _selectedExperience = ref.read(settingsProvider).experienceLevel;
    _ageController = TextEditingController(text: (user?.age ?? 25).toString());
    _heightController = TextEditingController(
      text: _formatDouble(user?.heightCm ?? 175),
    );
    _weightController = TextEditingController(
      text: _formatDouble(user?.weightKg ?? 75),
    );
    _serverUrlController = TextEditingController(
      text: ref.read(apiBaseUrlProvider),
    );
  }

  static String _formatDouble(double value) {
    return value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _serverUrlController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile(AppStrings strings) async {
    if (_isSavingProfile || _isLoggingOut || _isSwitchingAccount) return;
    if (!(_profileFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSavingProfile = true;
      _profileError = null;
    });

    try {
      await ref
          .read(settingsProvider.notifier)
          .setExperienceLevel(_selectedExperience);
      await ref
          .read(authProvider.notifier)
          .updateProfile(
            displayName: _nameController.text.trim(),
            goal: _selectedGoal,
            age: int.parse(_ageController.text.trim()),
            heightCm: double.parse(_heightController.text.trim()),
            weightKg: double.parse(_weightController.text.trim()),
          );
      if (mounted) {
        SoundService.instance.playSuccess();
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(strings.profileSaved)));
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _profileError = e.localizedMessage(strings));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _profileError = strings.errorForStatus(null));
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingProfile = false);
      }
    }
  }

  Future<bool> _confirmAccountAction({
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
    if (_isLoggingOut || _isSwitchingAccount || _isSavingProfile) return;
    final confirmed = await _confirmAccountAction(
      title: strings.signOutConfirmTitle,
      body: strings.signOutConfirmBody,
      confirmLabel: strings.signOut,
      strings: strings,
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isLoggingOut = true);
    final router = ref.read(routerProvider);
    try {
      await ref.read(authProvider.notifier).logout();
      router.go(AppRoutes.welcome);
    } finally {
      if (mounted) {
        setState(() => _isLoggingOut = false);
      }
    }
  }

  Future<void> _switchAccount(AppStrings strings) async {
    if (_isSwitchingAccount || _isLoggingOut || _isSavingProfile) return;
    final confirmed = await _confirmAccountAction(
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

  Future<void> _pickAvatar(AppStrings strings) async {
    final notifier = ref.read(profileAvatarProvider.notifier);
    final rawBytes = await notifier.pickRawImageBytes();
    if (rawBytes == null || !mounted) return;

    final cropped = await showAvatarCropDialog(
      context,
      imageBytes: rawBytes,
      strings: strings,
    );
    if (cropped == null || !mounted) return;

    final result = await notifier.saveAvatarBytes(cropped);
    if (!mounted) return;

    switch (result) {
      case AvatarPickResult.success:
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(strings.photoUpdatedMessage)));
      case AvatarPickResult.tooLarge:
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(strings.photoTooLargeError)));
      case AvatarPickResult.failed:
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(strings.photoPickErrorMessage)),
          );
      case AvatarPickResult.cancelled:
        break;
    }
  }

  Future<void> _removeAvatar(AppStrings strings) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.subtleBorder),
        ),
        title: Text(
          strings.removePhotoConfirmTitle,
          style: Theme.of(
            dialogContext,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        content: Text(
          strings.removePhotoConfirmBody,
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
    if (confirmed != true || !mounted) return;
    await ref.read(profileAvatarProvider.notifier).removeAvatar();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(strings.photoRemovedMessage)));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, (_, next) {
      final nextName = next.displayName?.trim() ?? '';
      if (_nameController.text.trim().isEmpty && nextName.isNotEmpty) {
        _nameController.text = nextName;
      }
    });

    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final authState = ref.watch(authProvider);
    final avatarState = ref.watch(profileAvatarProvider);
    final targets = ref.read(walkthroughTargetsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      appBar: AppBar(
        title: Text(strings.profileTitle),
        actions: [
          IconButton(
            key: targets.profileSettingsIconKey,
            tooltip: strings.settingsTitle,
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (authState.isGuest) ...[
                    GuestModeHeaderCard(
                      strings: strings,
                      onSignInTap: () => exitGuestAndOpenAuth(context, ref),
                    ),
                    const SizedBox(height: 16),
                  ],
                  _ProfileAvatarCard(
                    key: targets.profileHeaderCardKey,
                    isGuest: authState.isGuest,
                    displayName: authState.isGuest
                        ? strings.guestDisplayName
                        : authState.displayName,
                    email: authState.user?.email,
                    avatarState: avatarState,
                    strings: strings,
                    onPickPhoto: authState.isGuest
                        ? () => showGuestAuthGateModal(context, ref)
                        : () => _pickAvatar(strings),
                    onRemovePhoto: authState.isGuest
                        ? () => showGuestAuthGateModal(context, ref)
                        : () => _removeAvatar(strings),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    strings.accountSectionTitle,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (authState.isGuest)
                    GuestLockedSectionCard(
                      strings: strings,
                      icon: Icons.manage_accounts_outlined,
                      title: strings.accountSectionTitle,
                      subtitle: strings.guestAccountLockedHint,
                      onSignInTap: () => exitGuestAndOpenAuth(context, ref),
                    )
                  else
                    IronCard(
                      padding: const EdgeInsets.all(18),
                      child: Form(
                        key: _profileFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_profileError != null) ...[
                              IronErrorBanner(message: _profileError!),
                              const SizedBox(height: 14),
                            ],
                            IronTextField(
                              controller: _nameController,
                              label: strings.displayNameLabel,
                              hint: strings.displayNameHint,
                              enabled: !_isSavingProfile,
                              maxLength: 40,
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                                color: AppColors.kiwiLime,
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return strings.displayNameRequired;
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              strings.stepGoalTitle,
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.secondaryGray,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final option in GoalOption.values)
                                  _GoalChip(
                                    label: strings.translateGoal(
                                      option.apiValue,
                                    ),
                                    selected: _selectedGoal == option.apiValue,
                                    onTap: _isSavingProfile
                                        ? null
                                        : () => setState(
                                            () =>
                                                _selectedGoal = option.apiValue,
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
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final level
                                    in TrainingExperienceLevel.values)
                                  _GoalChip(
                                    label: switch (level) {
                                      TrainingExperienceLevel.beginner =>
                                        strings.experienceBeginnerTitle,
                                      TrainingExperienceLevel.intermediate =>
                                        strings.experienceIntermediateTitle,
                                      TrainingExperienceLevel.advanced =>
                                        strings.experienceAdvancedTitle,
                                    },
                                    selected: _selectedExperience == level,
                                    onTap: _isSavingProfile
                                        ? null
                                        : () {
                                            SoundService.instance.playTap();
                                            setState(
                                              () => _selectedExperience = level,
                                            );
                                          },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _ageController,
                                    enabled: !_isSavingProfile,
                                    textDirection: TextDirection.ltr,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      const NumericInput(),
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    validator: (v) =>
                                        ProfileMetricValidators.validateAge(
                                          v,
                                          strings,
                                        ),
                                    decoration: InputDecoration(
                                      labelText:
                                          '${strings.ageLabel} (${strings.ageUnit})',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextFormField(
                                    controller: _heightController,
                                    enabled: !_isSavingProfile,
                                    textDirection: TextDirection.ltr,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      const NumericInput(),
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[0-9.]'),
                                      ),
                                    ],
                                    validator: (v) =>
                                        ProfileMetricValidators.validateHeightCm(
                                          v,
                                          strings,
                                        ),
                                    decoration: InputDecoration(
                                      labelText:
                                          '${strings.heightLabel} (${strings.unitCm})',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextFormField(
                                    controller: _weightController,
                                    enabled: !_isSavingProfile,
                                    textDirection: TextDirection.ltr,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      const NumericInput(),
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[0-9.]'),
                                      ),
                                    ],
                                    validator: (v) =>
                                        ProfileMetricValidators.validateWeightKg(
                                          v,
                                          strings,
                                        ),
                                    decoration: InputDecoration(
                                      labelText:
                                          '${strings.weightLabel} (${strings.unitKg})',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            IronButton(
                              label: strings.save,
                              expanded: true,
                              isLoading: _isSavingProfile,
                              onPressed: () => _saveProfile(strings),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 22),
                  Text(
                    strings.preferencesSectionTitle,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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
                              child: _LanguageOptionTile(
                                label: strings.languageArabic,
                                selected: locale.languageCode == 'ar',
                                onTap: () => ref
                                    .read(localeProvider.notifier)
                                    .setLocale(const Locale('ar')),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _LanguageOptionTile(
                                label: strings.languageEnglish,
                                selected: locale.languageCode == 'en',
                                onTap: () => ref
                                    .read(localeProvider.notifier)
                                    .setLocale(const Locale('en')),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const Divider(),
                        const SizedBox(height: 14),
                        _ReplayTourTile(
                          title: strings.replayAppTour,
                          subtitle: strings.replayAppTourSubtitle,
                          onTap: _replayAppTour,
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
                            key: const ValueKey<String>('dev_options_card'),
                            padding: const EdgeInsets.only(top: 18),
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
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              AppColors.secondaryGray,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: Text(
                                          strings.developerOptionsHide,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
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
                  if (!authState.isGuest) ...[
                    const SizedBox(height: 22),
                    Text(
                      strings.accountControlsSectionTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    IronCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            strings.switchAccountSubtitle,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.secondaryGray,
                            ),
                          ),
                          const SizedBox(height: 12),
                          IronButton(
                            key: const ValueKey<String>(
                              'profile_switch_account_btn',
                            ),
                            label: strings.switchAccount,
                            icon: Icons.swap_horiz_rounded,
                            variant: IronButtonVariant.secondary,
                            expanded: true,
                            isLoading: _isSwitchingAccount,
                            onPressed:
                                (_isSavingProfile || _isLoggingOut)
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
                            key: const ValueKey<String>('profile_sign_out_btn'),
                            label: strings.signOut,
                            icon: Icons.logout_rounded,
                            variant: IronButtonVariant.danger,
                            expanded: true,
                            isLoading: _isLoggingOut,
                            onPressed:
                                (_isSavingProfile || _isSwitchingAccount)
                                ? null
                                : () => _signOut(strings),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  _AppVersionTile(
                    label: strings.appVersionLabel,
                    version: strings.appVersionValue,
                    unlocked: _developerOptionsUnlocked,
                    onTap: () => _onVersionTap(strings),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReplayTourTile extends StatelessWidget {
  const _ReplayTourTile({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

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
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.nearBlack,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.subtleBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.kiwiLime.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.kiwiLime.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Icon(
                    Icons.explore_outlined,
                    color: AppColors.kiwiLime,
                    size: 19,
                  ),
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

class _AppVersionTile extends StatelessWidget {
  const _AppVersionTile({
    required this.label,
    required this.version,
    required this.unlocked,
    required this.onTap,
  });

  final String label;
  final String version;
  final bool unlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return IronTactile(
      pressedScale: 0.98,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey<String>('profile_version_tile'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.charcoal,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: unlocked
                    ? AppColors.electricBlue.withValues(alpha: 0.45)
                    : AppColors.subtleBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  unlocked
                      ? Icons.lock_open_rounded
                      : Icons.info_outline_rounded,
                  size: 16,
                  color: unlocked
                      ? AppColors.electricBlue
                      : AppColors.secondaryGray,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.secondaryGray,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    version,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.offWhite,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileAvatarCard extends StatelessWidget {
  const _ProfileAvatarCard({
    super.key,
    required this.isGuest,
    required this.displayName,
    required this.email,
    required this.avatarState,
    required this.strings,
    required this.onPickPhoto,
    required this.onRemovePhoto,
  });

  final bool isGuest;
  final String? displayName;
  final String? email;
  final ProfileAvatarState avatarState;
  final AppStrings strings;
  final VoidCallback onPickPhoto;
  final VoidCallback onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = avatarState.hasPhoto;

    return IronCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              IronTactile(
                enabled: !avatarState.isUpdating,
                pressedScale: 0.94,
                child: InkWell(
                  onTap: avatarState.isUpdating ? null : onPickPhoto,
                  borderRadius: BorderRadius.circular(999),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IronProfileAvatar(
                        bytes: avatarState.bytes,
                        size: 76,
                        ringWidth: 2,
                        displayName: displayName,
                        preferInitials: true,
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: AppColors.kiwiLime,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.charcoal,
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.photo_camera_rounded,
                            size: 14,
                            color: AppColors.nearBlack,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (displayName != null && displayName!.trim().isNotEmpty)
                      Text(
                        displayName!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    else
                      Text(
                        strings.profilePhotoLabel,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (email != null && email!.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          email!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (!isGuest)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          IronButton(
                            label: hasPhoto
                                ? strings.changePhotoAction
                                : strings.addPhotoAction,
                            icon: Icons.photo_library_outlined,
                            variant: IronButtonVariant.secondary,
                            height: 38,
                            isLoading: avatarState.isUpdating,
                            onPressed: onPickPhoto,
                          ),
                          if (hasPhoto)
                            IronButton(
                              label: strings.removePhotoAction,
                              icon: Icons.delete_outline_rounded,
                              variant: IronButtonVariant.danger,
                              height: 38,
                              onPressed: avatarState.isUpdating
                                  ? null
                                  : onRemovePhoto,
                            ),
                        ],
                      )
                    else
                      GuestModeBadge(strings: strings, onTap: onPickPhoto),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip({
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
          onTap: onTap == null
              ? null
              : () {
                  SoundService.instance.playTap();
                  onTap!();
                },
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.kiwiLime.withValues(alpha: 0.14)
                  : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
                width: selected ? 1.5 : 1.0,
              ),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? AppColors.kiwiLime : AppColors.offWhite,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageOptionTile extends StatelessWidget {
  const _LanguageOptionTile({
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
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.kiwiLime.withValues(alpha: 0.14)
                  : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
                width: selected ? 1.5 : 1.0,
              ),
            ),
            child: Text(
              label,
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
