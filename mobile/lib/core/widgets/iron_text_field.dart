import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/numeric_input.dart';
import '../theme/app_colors.dart';

/// Reusable dark-themed text field primitive for IRON COACH.
class IronTextField extends StatelessWidget {
  const IronTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.enabled = true,
    this.maxLines = 1,
    this.maxLength,
    this.prefixIcon,
    this.suffixIcon,
    this.textDirection,
    this.onChanged,
    this.onFieldSubmitted,
    this.inputFormatters,
    this.autofillHints,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final bool enabled;
  final int maxLines;
  final int? maxLength;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextDirection? textDirection;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;

  @override
  Widget build(BuildContext context) {
    final numeric = keyboardType?.index == TextInputType.number.index;
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      enabled: enabled,
      maxLines: obscureText ? 1 : maxLines,
      maxLength: maxLength,
      textDirection: textDirection ?? (numeric ? TextDirection.ltr : null),
      onChanged: onChanged,
      onFieldSubmitted: onFieldSubmitted,
      inputFormatters: numeric
          ? [const NumericInput(), ...?inputFormatters]
          : inputFormatters,
      autofillHints: autofillHints,
      cursorColor: AppColors.kiwiLime,
      style: Theme.of(
        context,
      ).textTheme.bodyLarge?.copyWith(color: AppColors.offWhite),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
        counterStyle: const TextStyle(color: AppColors.secondaryGray),
      ),
    );
  }
}
