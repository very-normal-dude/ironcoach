import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/iron_metrics.dart';
import 'iron_tactile.dart';

/// Reusable dark charcoal card primitive for IRON COACH with subtle ambient depth
/// and tactile press motion when interactive.
class IronCard extends StatelessWidget {
  const IronCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(IronMetrics.inset),
    this.margin,
    this.borderRadius = IronMetrics.cardRadius,
    this.backgroundColor,
    this.borderColor,
    this.elevated = false,
    this.onTap,
    this.enableTactile = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final bool elevated;
  final VoidCallback? onTap;
  final bool enableTactile;

  @override
  Widget build(BuildContext context) {
    final resolvedBackground =
        backgroundColor ??
        (elevated ? AppColors.charcoalElevated : AppColors.charcoal);
    final resolvedBorder =
        borderColor ??
        (elevated
            ? AppColors.subtleBorder.withValues(alpha: 0.95)
            : AppColors.subtleBorder);
    final radius = BorderRadius.circular(borderRadius);

    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: resolvedBackground,
        borderRadius: radius,
        border: Border.all(color: resolvedBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.nearBlack.withValues(
              alpha: elevated ? 0.36 : 0.24,
            ),
            blurRadius: elevated ? 16 : 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashColor: AppColors.kiwiLime.withValues(alpha: 0.08),
          highlightColor: AppColors.kiwiLime.withValues(alpha: 0.04),
          child: content,
        ),
      );
      if (enableTactile) {
        content = IronTactile(pressedScale: 0.975, child: content);
      }
    }

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }

    return content;
  }
}
