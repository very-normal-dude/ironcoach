import 'dart:ui' show TextDirection;

final _firstLetter = RegExp(r'\p{L}', unicode: true);
final _arabicLetter = RegExp(r'\p{Script=Arabic}', unicode: true);

/// Use the first letter, ignoring leading numbers and punctuation in catalog
/// names and chat messages. Numeric-only strings inherit the surrounding UI.
TextDirection? contentDirection(String text) {
  final letter = _firstLetter.firstMatch(text)?[0];
  if (letter == null) return null;
  return _arabicLetter.hasMatch(letter) ? TextDirection.rtl : TextDirection.ltr;
}
