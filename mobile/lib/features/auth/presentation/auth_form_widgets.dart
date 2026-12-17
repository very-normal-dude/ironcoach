import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_language_pill.dart';
import '../../../core/widgets/iron_text_field.dart';

/// Shared form validation helpers matching `docs/openapi.json` constraints.
abstract final class AuthValidators {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? validateEmail(String? value, AppStrings strings) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return strings.emailRequired;
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return strings.emailInvalid;
    }
    return null;
  }

  static String? validatePassword(String? value, AppStrings strings) {
    final raw = value ?? '';
    if (raw.isEmpty) {
      return strings.passwordRequired;
    }
    if (raw.length < 8 || raw.length > 64) {
      return strings.passwordLengthError;
    }
    return null;
  }
}

/// Shared minimal dark auth screen scaffold used by Login and Register.
class AuthFormView extends StatelessWidget {
  const AuthFormView({
    super.key,
    required this.strings,
    required this.formKey,
    required this.title,
    required this.subtitle,
    required this.submitLabel,
    required this.switchPromptLabel,
    required this.onSwitchRoute,
    required this.emailController,
    required this.passwordController,
    required this.obscurePassword,
    required this.onTogglePasswordVisibility,
    required this.isSubmitting,
    required this.onSubmit,
    this.errorMessage,
    this.registrationFields,
    this.passwordAutofillHints = const [AutofillHints.password],
    this.onContinueAsGuest,
    this.forgotPasswordLabel,
    this.onForgotPassword,
  });

  final AppStrings strings;
  final GlobalKey<FormState> formKey;
  final String title;
  final String subtitle;
  final String submitLabel;
  final String switchPromptLabel;
  final VoidCallback onSwitchRoute;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool obscurePassword;
  final VoidCallback onTogglePasswordVisibility;
  final bool isSubmitting;
  final VoidCallback onSubmit;
  final String? errorMessage;
  final Widget? registrationFields;
  final Iterable<String> passwordAutofillHints;
  final VoidCallback? onContinueAsGuest;
  final String? forgotPasswordLabel;
  final VoidCallback? onForgotPassword;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: isSubmitting
                            ? null
                            : () {
                                if (context.canPop()) {
                                  context.pop();
                                } else {
                                  context.go('/welcome');
                                }
                              },
                        icon: const Icon(Icons.arrow_back_rounded),
                        color: AppColors.offWhite,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.charcoal,
                          side: const BorderSide(color: AppColors.subtleBorder),
                        ),
                      ),
                      const IronLanguagePill(compact: true),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text(
                    strings.appName,
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.kiwiLime,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  ),
                  const SizedBox(height: 24),
                  IronCard(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (errorMessage != null) ...[
                            IronErrorBanner(message: errorMessage!),
                            const SizedBox(height: 16),
                          ],
                          IronTextField(
                            controller: emailController,
                            label: strings.emailLabel,
                            hint: strings.emailHint,
                            enabled: !isSubmitting,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            textDirection: TextDirection.ltr,
                            autofillHints: const [AutofillHints.email],
                            prefixIcon: const Icon(
                              Icons.mail_outline_rounded,
                              color: AppColors.secondaryGray,
                            ),
                            validator: (v) =>
                                AuthValidators.validateEmail(v, strings),
                          ),
                          const SizedBox(height: 16),
                          IronTextField(
                            controller: passwordController,
                            label: strings.passwordLabel,
                            hint: strings.passwordHint,
                            enabled: !isSubmitting,
                            obscureText: obscurePassword,
                            textInputAction: registrationFields == null
                                ? TextInputAction.done
                                : TextInputAction.next,
                            textDirection: TextDirection.ltr,
                            autofillHints: passwordAutofillHints,
                            prefixIcon: const Icon(
                              Icons.lock_outline_rounded,
                              color: AppColors.secondaryGray,
                            ),
                            suffixIcon: IconButton(
                              onPressed: onTogglePasswordVisibility,
                              icon: Icon(
                                obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: AppColors.secondaryGray,
                              ),
                            ),
                            validator: (v) =>
                                AuthValidators.validatePassword(v, strings),
                            onFieldSubmitted: registrationFields == null
                                ? (_) => onSubmit()
                                : null,
                          ),
                          if (forgotPasswordLabel != null &&
                              onForgotPassword != null) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                key: const ValueKey<String>(
                                  'forgot_password_btn',
                                ),
                                onPressed: isSubmitting
                                    ? null
                                    : onForgotPassword,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(forgotPasswordLabel!),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ] else
                            const SizedBox(height: 22),
                          ?registrationFields,
                          IronButton(
                            label: submitLabel,
                            expanded: true,
                            isLoading: isSubmitting,
                            onPressed: onSubmit,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: isSubmitting ? null : onSwitchRoute,
                    child: Text(switchPromptLabel),
                  ),
                  if (onContinueAsGuest != null) ...[
                    const SizedBox(height: 8),
                    IronButton(
                      key: const ValueKey<String>('auth_continue_guest_btn'),
                      label: strings.continueAsGuest,
                      icon: Icons.explore_outlined,
                      variant: IronButtonVariant.secondary,
                      expanded: true,
                      height: 46,
                      onPressed: isSubmitting ? null : onContinueAsGuest,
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
