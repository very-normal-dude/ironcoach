import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_language_pill.dart';
import '../../../core/widgets/iron_logo.dart';
import '../application/auth_provider.dart';

/// Full-bleed dark athletic hero screen for unauthenticated users.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Sleek dark charcoal/near-black base gradient (always visible fallback).
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF1E241C),
                  AppColors.charcoal,
                  AppColors.nearBlack,
                ],
                stops: [0.0, 0.42, 1.0],
              ),
            ),
          ),
          // Optional athletic hero asset; falls back gracefully when absent.
          Image.asset(
            'assets/images/welcome_bg.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          // Subtle readability scrim over the background.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.nearBlack.withValues(alpha: 0.55),
                  AppColors.nearBlack.withValues(alpha: 0.45),
                  AppColors.nearBlack.withValues(alpha: 0.92),
                  AppColors.nearBlack,
                ],
                stops: const [0.0, 0.35, 0.72, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.kiwiLime.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.kiwiLime.withValues(
                                          alpha: 0.45,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      strings.appName,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: AppColors.kiwiLime,
                                        letterSpacing: 1.4,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const IronLanguagePill(),
                                ],
                              ),
                              Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 460,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const IronLogo(size: 76),
                                        const SizedBox(height: 14),
                                        Wrap(
                                          alignment: WrapAlignment.center,
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            _WelcomeHighlightPill(
                                              icon:
                                                  Icons.fitness_center_rounded,
                                              label: strings
                                                  .welcomeHighlightExercises,
                                            ),
                                            _WelcomeHighlightPill(
                                              icon: Icons.restaurant_rounded,
                                              label:
                                                  strings.welcomeHighlightFoods,
                                            ),
                                            _WelcomeHighlightPill(
                                              icon: Icons.bolt_rounded,
                                              label:
                                                  strings.welcomeHighlightCoach,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 48,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: AppColors.kiwiLime,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    strings.welcomeHeadline,
                                    style: textTheme.displaySmall?.copyWith(
                                      fontSize: 30,
                                      height: 1.15,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.offWhite,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    strings.welcomeSubtitle,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: AppColors.secondaryGray,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  IronButton(
                                    label: strings.getStarted,
                                    icon: Icons.arrow_forward_rounded,
                                    expanded: true,
                                    height: 50,
                                    onPressed: () =>
                                        context.push(AppRoutes.register),
                                  ),
                                  const SizedBox(height: 10),
                                  IronButton(
                                    label: strings.alreadyHaveAccount,
                                    variant: IronButtonVariant.secondary,
                                    expanded: true,
                                    height: 48,
                                    onPressed: () =>
                                        context.push(AppRoutes.login),
                                  ),
                                  const SizedBox(height: 8),
                                  IronButton(
                                    key: const ValueKey<String>(
                                      'welcome_continue_guest_btn',
                                    ),
                                    label: strings.continueAsGuest,
                                    icon: Icons.explore_outlined,
                                    variant: IronButtonVariant.ghost,
                                    expanded: true,
                                    height: 44,
                                    onPressed: () => ref
                                        .read(authProvider.notifier)
                                        .continueAsGuest(),
                                  ),
                                  const SizedBox(height: 4),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeHighlightPill extends StatelessWidget {
  const _WelcomeHighlightPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.charcoal.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppColors.subtleBorder.withValues(alpha: 0.95),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.kiwiLime),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
