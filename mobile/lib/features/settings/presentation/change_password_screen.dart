import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../data/repositories/auth_repository.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final strings = AppStrings.of(context);
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(_current.text, _new.text);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error.statusCode) {
          400 => strings.incorrectPassword,
          409 => strings.differentPassword,
          _ => error.localizedMessage(strings),
        };
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    FormFieldValidator<String> validate,
  ) {
    final last = controller == _confirmation;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label, errorMaxLines: 4),
        textDirection: TextDirection.ltr,
        enabled: !_busy,
        obscureText: true,
        enableSuggestions: false,
        autocorrect: false,
        autofillHints: [
          controller == _current
              ? AutofillHints.password
              : AutofillHints.newPassword,
        ],
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted: last ? (_) => _submit() : null,
        validator: validate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        backgroundColor: AppColors.nearBlack,
        appBar: AppBar(title: Text(s.changePassword)),
        body: SafeArea(
          child: Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _field(
                  _current,
                  s.currentPassword,
                  (v) => v == null || v.isEmpty ? s.passwordRequired : null,
                ),
                _field(_new, s.resetNewPassword, (v) {
                  final password = v ?? '';
                  final length = password.runes.length;
                  if (length < 8 ||
                      length > 64 ||
                      utf8.encode(password).length > 72) {
                    return s.resetPasswordLength;
                  }
                  return password == _current.text ? s.differentPassword : null;
                }),
                _field(
                  _confirmation,
                  s.confirmNewPassword,
                  (v) => v == _new.text ? null : s.resetPasswordMismatch,
                ),
                Text(s.otherSessions),
                if (_error case final error?) ...[
                  const SizedBox(height: 12),
                  IronErrorBanner(message: error),
                ],
                const SizedBox(height: 20),
                IronButton(
                  label: s.changePassword,
                  expanded: true,
                  isLoading: _busy,
                  onPressed: _busy ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
