import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Strategic, lightweight Kiwi Lime (`#C7FF35`) ambient glow tokens.
///
/// Strictly reserved for 5 high-impact focal points:
/// 1. Active tab pill in the floating curved bottom nav bar (`navPill`).
/// 2. Primary `#C7FF35` CTA buttons (`primaryButton`).
/// 3. `IronCoachRobotIcon` header/card badges (`robotBadge`).
/// 4. Streak counter and PR / 1RM highlight moments (`highlight`).
/// 5. Centerpiece logo on the Welcome screen (`welcomeLogo`).
abstract final class IronGlow {
  static List<BoxShadow> custom({
    double opacity = 0.18,
    double blurRadius = 22,
    double spreadRadius = -2,
    Offset offset = const Offset(0, 4),
  }) {
    return <BoxShadow>[
      BoxShadow(
        color: AppColors.kiwiLime.withValues(alpha: opacity),
        blurRadius: blurRadius,
        spreadRadius: spreadRadius,
        offset: offset,
      ),
    ];
  }

  /// Focal point 1: Active floating bottom nav tab pill.
  static List<BoxShadow> get navPill => custom(
    opacity: 0.16,
    blurRadius: 18,
    spreadRadius: -2,
    offset: const Offset(0, 2),
  );

  /// Focal point 2: Primary `#C7FF35` CTA button.
  static List<BoxShadow> get primaryButton => custom(
    opacity: 0.20,
    blurRadius: 22,
    spreadRadius: -2,
    offset: const Offset(0, 6),
  );

  /// Focal point 3: `IronCoachRobotIcon` badge/header.
  static List<BoxShadow> get robotBadge => custom(
    opacity: 0.18,
    blurRadius: 20,
    spreadRadius: -1,
    offset: const Offset(0, 4),
  );

  /// Focal point 4: Streak counter & PR / 1RM highlight moments.
  static List<BoxShadow> get highlight => custom(
    opacity: 0.18,
    blurRadius: 20,
    spreadRadius: -2,
    offset: const Offset(0, 4),
  );

  /// Focal point 5: Centerpiece logo on Welcome screen.
  static List<BoxShadow> get welcomeLogo => custom(
    opacity: 0.20,
    blurRadius: 28,
    spreadRadius: 0,
    offset: Offset.zero,
  );
}
