import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../application/auth_provider.dart';
import 'auth_form_widgets.dart';

/// Registration screen (`POST /auth/register` + automatic login).
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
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

    setState(() {
      _isSubmitting = true;
      _apiError = null;
    });

    try {
      await ref
          .read(authProvider.notifier)
          .register(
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

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);

    return AuthFormView(
      strings: strings,
      formKey: _formKey,
      title: strings.registerTitle,
      subtitle: strings.registerSubtitle,
      submitLabel: strings.registerTitle,
      switchPromptLabel: strings.haveAccountPrompt,
      onSwitchRoute: () => context.go(AppRoutes.login),
      emailController: _emailController,
      passwordController: _passwordController,
      obscurePassword: _obscurePassword,
      onTogglePasswordVisibility: () =>
          setState(() => _obscurePassword = !_obscurePassword),
      isSubmitting: _isSubmitting,
      onSubmit: _submit,
      errorMessage: _apiError?.localizedMessage(strings),
      passwordAutofillHints: const [AutofillHints.newPassword],
      onContinueAsGuest: () =>
          ref.read(authProvider.notifier).continueAsGuest(),
    );
  }
}
