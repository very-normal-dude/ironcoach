import 'package:flutter/material.dart';

/// Strict color palette for IRON COACH.
///
/// No orange shades are permitted anywhere in the interface.
abstract final class AppColors {
  /// Primary Accent (Kiwi Lime) — strategic use only: primary buttons,
  /// highlights, active indicators, and progress bars.
  static const Color kiwiLime = Color(0xFFC7FF35);

  /// Main Background (Near Black).
  static const Color nearBlack = Color(0xFF080A07);

  /// Surface / Cards (Charcoal).
  static const Color charcoal = Color(0xFF191D19);

  /// Slightly elevated dark surface for subtle depth and nested containers.
  static const Color charcoalElevated = Color(0xFF212620);

  /// Subtle crisp border for cards and inputs.
  static const Color subtleBorder = Color(0xFF2B322A);

  /// Primary Text (Off White).
  static const Color offWhite = Color(0xFFF5F7F0);

  /// Secondary Text (Gray).
  static const Color secondaryGray = Color(0xFF777E75);

  /// Optional Secondary Accent (Electric Blue).
  static const Color electricBlue = Color(0xFF4D8DFF);

  /// Error Only (Red).
  static const Color errorRed = Color(0xFFFF4545);
}
