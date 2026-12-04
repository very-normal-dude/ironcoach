import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../application/auth_provider.dart';
import 'auth_form_widgets.dart';
import 'password_reset_sheet.dart';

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
    final resetEmail = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.charcoal,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(color: AppColors.subtleBorder),
      ),
      builder: (sheetContext) => PasswordResetSheet(
        initialEmail: _emailController.text.trim(),
        strings: strings,
      ),
    );
    if (mounted && resetEmail != null) {
      _emailController.text = resetEmail;
      _passwordController.clear();
      setState(() => _apiError = null);
    }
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
