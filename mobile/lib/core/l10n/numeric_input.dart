import 'package:flutter/services.dart';

/// Normalize one character at a time before ASCII-only filters run.
/// All substitutions preserve selection offsets and composing ranges.
class NumericInput extends TextInputFormatter {
  const NumericInput();

  static final _localDigits = RegExp('[٠-٩۰-۹٫]');
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAllMapped(_localDigits, (match) {
      final code = match[0]!.codeUnitAt(0);
      if (code == 0x066b) return '.';
      return (code - (code >= 0x06f0 ? 0x06f0 : 0x0660)).toString();
    });
    return text == newValue.text ? newValue : newValue.copyWith(text: text);
  }
}
