import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_provider.dart';
import '../l10n/app_strings.dart';
import '../l10n/locale_provider.dart';
import '../router/app_router.dart';
import '../theme/app_colors.dart';
import '../theme/iron_glow.dart';
import 'iron_button.dart';
import 'iron_tactile.dart';

/// Exits Guest Mode cleanly and navigates to Login (or Register).
Future<void> exitGuestAndOpenAuth(
  BuildContext context,
  WidgetRef ref, {
  bool register = false,
}) async {
  await ref.read(authProvider.notifier).exitGuestMode();
  if (context.mounted) {
    context.go(register ? AppRoutes.register : AppRoutes.login);
  }
}

/// Displays the Iron Coach dark-themed Guest Auth Gate bottom sheet with a
/// subtle Kiwi Lime (`#C7FF35`) glow.
Future<void> showGuestAuthGateModal(BuildContext context, WidgetRef ref) async {
  final rootContext = context;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (sheetContext) {
      return _GuestAuthGateSheet(
        onSignInTap: () async {
          Navigator.of(sheetContext).pop();
          await exitGuestAndOpenAuth(rootContext, ref);
        },
        onContinueGuestTap: () => Navigator.of(sheetContext).pop(),
      );
    },
  );
}

class _GuestAuthGateSheet extends ConsumerWidget {
  const _GuestAuthGateSheet({
    required this.onSignInTap,
    required this.onContinueGuestTap,
  });

  final VoidCallback onSignInTap;
  final VoidCallback onContinueGuestTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Container(
              key: const ValueKey<String>('guest_auth_gate_modal'),
              decoration: BoxDecoration(
                color: AppColors.charcoal,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppColors.kiwiLime.withValues(alpha: 0.42),
                  width: 1.2,
                ),
                boxShadow: [
                  ...IronGlow.custom(
                    opacity: 0.22,
                    blurRadius: 28,
                    spreadRadius: 0,
                    offset: const Offset(0, -2),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.55),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(27),
                child: Stack(
                  children: [
                    // Subtle Kiwi Lime corner glow.
                    PositionedDirectional(
                      top: -64,
                      start: -48,
                      width: 180,
                      height: 180,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppColors.kiwiLime.withValues(alpha: 0.16),
                                AppColors.kiwiLime.withValues(alpha: 0.04),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.55, 1.0],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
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
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: AppColors.kiwiLime.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(
                                    color: AppColors.kiwiLime.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                  boxShadow: IronGlow.highlight,
                                ),
                                child: const Icon(
                                  Icons.lock_outline_rounded,
                                  color: AppColors.kiwiLime,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(child: GuestModeBadge(strings: strings)),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            strings.guestGateTitle,
                            style: textTheme.titleLarge?.copyWith(
                              color: AppColors.offWhite,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            strings.guestGateSubtitle,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.secondaryGray,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 22),
                          IronButton(
                            key: const ValueKey<String>(
                              'guest_gate_sign_in_btn',
                            ),
                            label: strings.signInOrCreateAccount,
                            icon: Icons.login_rounded,
                            expanded: true,
                            height: 50,
                            onPressed: onSignInTap,
                          ),
                          const SizedBox(height: 10),
                          IronButton(
                            key: const ValueKey<String>(
                              'guest_gate_continue_btn',
                            ),
                            label: strings.continueBrowsingAsGuest,
                            variant: IronButtonVariant.ghost,
                            expanded: true,
                            height: 44,
                            onPressed: onContinueGuestTap,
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

/// Subtle Kiwi Lime pill indicator for Guest Mode.
class GuestModeBadge extends StatelessWidget {
  const GuestModeBadge({super.key, required this.strings, this.onTap});

  final AppStrings strings;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.kiwiLime.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.kiwiLime,
            ),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                strings.guestModeBadge,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.kiwiLime,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return pill;

    return IronTactile(
      pressedScale: 0.95,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: pill,
        ),
      ),
    );
  }
}

/// Prominent Profile/Settings header banner shown when browsing in Guest Mode.
class GuestModeHeaderCard extends StatelessWidget {
  const GuestModeHeaderCard({
    super.key,
    required this.strings,
    required this.onSignInTap,
    this.subtitle,
  });

  final AppStrings strings;
  final VoidCallback onSignInTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.charcoal,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.kiwiLime.withValues(alpha: 0.42)),
        boxShadow: IronGlow.custom(
          opacity: 0.14,
          blurRadius: 22,
          spreadRadius: -2,
          offset: const Offset(0, 4),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            PositionedDirectional(
              top: -50,
              end: -40,
              width: 150,
              height: 150,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.kiwiLime.withValues(alpha: 0.15),
                        AppColors.kiwiLime.withValues(alpha: 0.04),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Flexible(child: GuestModeBadge(strings: strings)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.guestGateTitle,
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.offWhite,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle ?? strings.guestProfileBannerSubtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  IronButton(
                    label: strings.signInOrCreateAccount,
                    icon: Icons.login_rounded,
                    expanded: true,
                    height: 48,
                    onPressed: onSignInTap,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sleek locked-feature card shown in restricted tabs or sections for guests.
class GuestLockedSectionCard extends StatelessWidget {
  const GuestLockedSectionCard({
    super.key,
    required this.strings,
    required this.title,
    required this.subtitle,
    required this.onSignInTap,
    this.icon = Icons.lock_outline_rounded,
    this.secondaryLabel,
    this.secondaryIcon,
    this.onSecondaryTap,
  });

  final AppStrings strings;
  final String title;
  final String subtitle;
  final VoidCallback onSignInTap;
  final IconData icon;
  final String? secondaryLabel;
  final IconData? secondaryIcon;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.charcoal,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.kiwiLime.withValues(alpha: 0.35)),
        boxShadow: IronGlow.custom(
          opacity: 0.12,
          blurRadius: 20,
          spreadRadius: -2,
          offset: const Offset(0, 4),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            PositionedDirectional(
              top: -54,
              start: -40,
              width: 150,
              height: 150,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.kiwiLime.withValues(alpha: 0.14),
                        AppColors.kiwiLime.withValues(alpha: 0.03),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: AppColors.kiwiLime.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: AppColors.kiwiLime.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Icon(icon, color: AppColors.kiwiLime, size: 26),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(child: GuestModeBadge(strings: strings)),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.offWhite,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.secondaryGray,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  IronButton(
                    label: strings.signInOrCreateAccount,
                    icon: Icons.login_rounded,
                    expanded: true,
                    height: 48,
                    onPressed: onSignInTap,
                  ),
                  if (secondaryLabel != null && onSecondaryTap != null) ...[
                    const SizedBox(height: 10),
                    IronButton(
                      label: secondaryLabel!,
                      icon: secondaryIcon,
                      variant: IronButtonVariant.secondary,
                      expanded: true,
                      height: 44,
                      onPressed: onSecondaryTap,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
