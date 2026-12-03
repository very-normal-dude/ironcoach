import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_text_field.dart';
import '../../../data/repositories/auth_repository.dart';
import '../application/auth_provider.dart';
import 'auth_form_widgets.dart';

/// Email & password sign-in screen using `POST /auth/login` (form-urlencoded).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  ApiException? _apiError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    ref.read(authProvider.notifier).clearSessionExpiredNotice();
    setState(() {
      _isSubmitting = true;
      _apiError = null;
    });

    try {
      await ref
          .read(authProvider.notifier)
          .login(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _apiError = e);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _apiError = const ApiException(message: 'Unexpected error');
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _openForgotPasswordSheet(AppStrings strings) async {
    if (_isSubmitting) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (sheetContext) => _ForgotPasswordSheet(
        initialEmail: _emailController.text.trim(),
        strings: strings,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final sessionExpired = ref.watch(
      authProvider.select((s) => s.sessionExpired),
    );

    return AuthFormView(
      strings: strings,
      formKey: _formKey,
      title: strings.loginTitle,
      subtitle: strings.loginSubtitle,
      submitLabel: strings.loginTitle,
      switchPromptLabel: strings.noAccountPrompt,
      onSwitchRoute: () {
        ref.read(authProvider.notifier).clearSessionExpiredNotice();
        context.go(AppRoutes.register);
      },
      emailController: _emailController,
      passwordController: _passwordController,
      obscurePassword: _obscurePassword,
      onTogglePasswordVisibility: () =>
          setState(() => _obscurePassword = !_obscurePassword),
      isSubmitting: _isSubmitting,
      onSubmit: _submit,
      errorMessage:
          _apiError?.localizedMessage(strings) ??
          (sessionExpired ? strings.sessionExpiredNotice : null),
      forgotPasswordLabel: strings.forgotPasswordButton,
      onForgotPassword: () => _openForgotPasswordSheet(strings),
      onContinueAsGuest: () {
        ref.read(authProvider.notifier).clearSessionExpiredNotice();
        ref.read(authProvider.notifier).continueAsGuest();
      },
    );
  }
}

class _ForgotPasswordSheet extends StatefulWidget {
  const _ForgotPasswordSheet({
    required this.initialEmail,
    required this.strings,
  });

  final String initialEmail;
  final AppStrings strings;

  @override
  State<_ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<_ForgotPasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  bool _isSubmitting = false;
  bool _showUnavailableNotice = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _showUnavailableNotice = false;
    });

    try {
      // Only call a verified reset endpoint if the backend exposes one.
      if (!AuthRepository.supportsPasswordReset) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        if (mounted) {
          setState(() => _showUnavailableNotice = true);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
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
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.forgotPasswordTitle,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.close,
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.secondaryGray,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                strings.forgotPasswordSubtitle,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.secondaryGray,
                ),
              ),
              const SizedBox(height: 16),
              IronTextField(
                controller: _emailController,
                label: strings.emailLabel,
                hint: strings.emailHint,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                textDirection: TextDirection.ltr,
                prefixIcon: const Icon(
                  Icons.mail_outline_rounded,
                  color: AppColors.secondaryGray,
                ),
                validator: (v) => AuthValidators.validateEmail(v, strings),
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_showUnavailableNotice) ...[
                const SizedBox(height: 14),
                Container(
                  key: const ValueKey<String>(
                    'forgot_password_unavailable_notice',
                  ),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.electricBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.electricBlue.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: AppColors.electricBlue,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              strings.forgotPasswordUnavailableTitle,
                              style: textTheme.labelLarge?.copyWith(
                                color: AppColors.electricBlue,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.forgotPasswordUnavailableBody,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.offWhite,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              IronButton(
                key: const ValueKey<String>('forgot_password_submit_btn'),
                label: strings.forgotPasswordSubmit,
                expanded: true,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 8),
              IronButton(
                label: strings.close,
                variant: IronButtonVariant.ghost,
                expanded: true,
                height: 44,
                onPressed: _isSubmitting
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
