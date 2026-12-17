import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_logo.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_language_pill.dart';
import '../../../core/widgets/iron_loader.dart';
import '../application/auth_provider.dart';

/// Initial splash / session hydration screen shown while [AuthStatus.loading].
class LoadingScreen extends ConsumerStatefulWidget {
  const LoadingScreen({super.key});

  @override
  ConsumerState<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends ConsumerState<LoadingScreen> {
  bool _isSigningOut = false;

  Future<void> _handleSignOut() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);
    try {
      await ref.read(authProvider.notifier).logout();
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final authState = ref.watch(authProvider);
    final startupError = authState.startupError;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IronLanguagePill(compact: true),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const IronLogo(size: 72),
                          const SizedBox(height: 12),
                          Text(
                            strings.appName,
                            style: Theme.of(context).textTheme.displaySmall
                                ?.copyWith(
                                  color: AppColors.offWhite,
                                  letterSpacing: 2.0,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            strings.appTagline,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: AppColors.secondaryGray),
                          ),
                          const SizedBox(height: 32),
                          if (startupError == null)
                            IronLoader(message: strings.loading)
                          else ...[
                            IronErrorBanner(
                              message:
                                  '${strings.startupConnectionError}\n${startupError.localizedMessage(strings)}',
                            ),
                            const SizedBox(height: 16),
                            IronButton(
                              label: strings.retry,
                              icon: Icons.refresh_rounded,
                              expanded: true,
                              onPressed: _isSigningOut
                                  ? null
                                  : () => ref
                                        .read(authProvider.notifier)
                                        .retryHydration(),
                            ),
                            const SizedBox(height: 10),
                            IronButton(
                              label: strings.signOutAndSwitch,
                              variant: IronButtonVariant.secondary,
                              expanded: true,
                              isLoading: _isSigningOut,
                              onPressed: _handleSignOut,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
