import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_text_field.dart';
import '../../../data/repositories/auth_repository.dart';
import 'auth_form_widgets.dart';

enum _ResetStep { email, password, success }

class PasswordResetSheet extends ConsumerStatefulWidget {
  const PasswordResetSheet({
    super.key,
    required this.initialEmail,
    required this.strings,
  });

  final String initialEmail;
  final AppStrings strings;

  @override
  ConsumerState<PasswordResetSheet> createState() => _PasswordResetSheetState();
}

class _PasswordResetSheetState extends ConsumerState<PasswordResetSheet> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _emailForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  static final _codePattern = RegExp(r'^[0-9]{6}$');

  _ResetStep _step = _ResetStep.email;
  bool _busy = false;
  String? _error;
  Timer? _timer;
  int _resendSeconds = 0;

  AppStrings get strings => widget.strings;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  String _normalizedCode() => String.fromCharCodes(
    _code.text.trim().runes.map(
      (digit) => switch (digit) {
        >= 0x660 && <= 0x669 => digit - 0x660 + 0x30,
        >= 0x6f0 && <= 0x6f9 => digit - 0x6f0 + 0x30,
        _ => digit,
      },
    ),
  );

  Future<void> _perform(
    Future<void> Function(AuthRepository) action,
    VoidCallback onSuccess, {
    bool isConfirmation = false,
  }) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(ref.read(authRepositoryProvider));
      if (mounted) setState(onSuccess);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = isConfirmation && error.statusCode == 400
              ? strings.resetCodeRejected
              : error.localizedMessage(strings);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestCode() async {
    if (_step == _ResetStep.email) {
      if (!(_emailForm.currentState?.validate() ?? false)) return;
    } else if (_resendSeconds > 0) {
      return;
    }
    await _perform((auth) => auth.requestPasswordReset(_email.text), () {
      _code.clear();
      _step = _ResetStep.password;
      _timer?.cancel();
      _resendSeconds = 60;
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() => _resendSeconds--);
        if (_resendSeconds == 0) timer.cancel();
      });
    });
  }

  Future<void> _confirm() async {
    if (!(_passwordForm.currentState?.validate() ?? false)) return;
    await _perform(
      (auth) => auth.confirmPasswordReset(
        email: _email.text,
        code: _normalizedCode(),
        newPassword: _password.text,
      ),
      () {
        _timer?.cancel();
        _code.clear();
        _password.clear();
        _confirmation.clear();
        _step = _ResetStep.success;
      },
      isConfirmation: true,
    );
  }

  void _changeEmail() {
    _timer?.cancel();
    _code.clear();
    _password.clear();
    _confirmation.clear();
    setState(() {
      _error = null;
      _step = _ResetStep.email;
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEmail = _step == _ResetStep.email;
    final isSuccess = _step == _ResetStep.success;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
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
                        isEmail
                            ? strings.forgotPasswordTitle
                            : strings.resetPasswordTitle,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: strings.close,
                      onPressed: _busy
                          ? null
                          : () => Navigator.pop(
                              context,
                              isSuccess ? _email.text.trim() : null,
                            ),
                      icon: const Icon(Icons.close_rounded),
                      color: AppColors.secondaryGray,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(switch (_step) {
                  _ResetStep.email => strings.forgotPasswordSubtitle,
                  _ResetStep.password => strings.resetPasswordInstructions,
                  _ResetStep.success => strings.resetPasswordSuccess,
                }, style: textTheme.bodyMedium),
                const SizedBox(height: 16),
                if (_error case final error?) ...[
                  IronErrorBanner(message: error),
                  const SizedBox(height: 12),
                ],
                if (isEmail) _buildEmailForm(),
                if (_step == _ResetStep.password) _buildPasswordForm(),
                if (isSuccess)
                  IronButton(
                    label: strings.loginTitle,
                    expanded: true,
                    onPressed: () => Navigator.pop(context, _email.text.trim()),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmailForm() => Form(
    key: _emailForm,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IronTextField(
          controller: _email,
          inputFormatters: const [CredentialClick()],
          label: strings.emailLabel,
          hint: strings.emailHint,
          enabled: !_busy,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          textDirection: TextDirection.ltr,
          prefixIcon: const Icon(Icons.mail_outline_rounded),
          validator: (value) => AuthValidators.validateEmail(value, strings),
          onFieldSubmitted: (_) => _requestCode(),
        ),
        const SizedBox(height: 18),
        IronButton(
          key: const ValueKey<String>('forgot_password_submit_btn'),
          label: strings.forgotPasswordSubmit,
          expanded: true,
          isLoading: _busy,
          onPressed: _requestCode,
        ),
      ],
    ),
  );

  Widget _buildPasswordForm() => AutofillGroup(
    child: Form(
      key: _passwordForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_email.text.trim(), textDirection: TextDirection.ltr),
          const SizedBox(height: 12),
          IronTextField(
            controller: _code,
            label: strings.resetCodeLabel,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            textDirection: TextDirection.ltr,
            maxLength: 6,
            autofillHints: const [AutofillHints.oneTimeCode],
            validator: (_) => _codePattern.hasMatch(_normalizedCode())
                ? null
                : strings.resetCodeInvalid,
          ),
          const SizedBox(height: 10),
          IronTextField(
            controller: _password,
            inputFormatters: const [CredentialClick()],
            label: strings.resetNewPassword,
            enabled: !_busy,
            obscureText: true,
            textInputAction: TextInputAction.next,
            textDirection: TextDirection.ltr,
            autofillHints: const [AutofillHints.newPassword],
            validator: (value) {
              final password = value ?? '';
              final length = password.runes.length;
              return length < 8 ||
                      length > 64 ||
                      utf8.encode(password).length > 72
                  ? strings.resetPasswordLength
                  : null;
            },
          ),
          const SizedBox(height: 12),
          IronTextField(
            controller: _confirmation,
            inputFormatters: const [CredentialClick()],
            label: strings.resetConfirmPassword,
            enabled: !_busy,
            obscureText: true,
            textInputAction: TextInputAction.done,
            textDirection: TextDirection.ltr,
            validator: (value) =>
                value == _password.text ? null : strings.resetPasswordMismatch,
            onFieldSubmitted: (_) => _confirm(),
          ),
          const SizedBox(height: 18),
          IronButton(
            label: strings.resetPasswordTitle,
            expanded: true,
            isLoading: _busy,
            onPressed: _confirm,
          ),
          TextButton(
            onPressed: _busy || _resendSeconds > 0 ? null : _requestCode,
            child: Text(
              _resendSeconds > 0
                  ? strings.resetResendWait(_resendSeconds)
                  : strings.resetResend,
            ),
          ),
          TextButton(
            onPressed: _busy ? null : _changeEmail,
            child: Text(strings.resetChangeEmail),
          ),
        ],
      ),
    ),
  );
}
