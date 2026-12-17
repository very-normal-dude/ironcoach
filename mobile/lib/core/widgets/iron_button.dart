import 'package:flutter/material.dart';

import '../services/sound_service.dart';
import '../theme/app_colors.dart';
import '../theme/iron_metrics.dart';
import '../theme/iron_glow.dart';
import 'iron_tactile.dart';

enum IronButtonVariant { primary, secondary, ghost, danger }

/// Reusable athletic button primitive for IRON COACH with tactile press motion.
class IronButton extends StatelessWidget {
  const IronButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = IronButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.expanded = false,
    this.height = IronMetrics.buttonHeight,
    this.enableHaptics = true,
    this.enableSound = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IronButtonVariant variant;
  final IconData? icon;
  final bool isLoading;
  final bool expanded;
  final double height;
  final bool enableHaptics;
  final bool enableSound;

  @override
  Widget build(BuildContext context) {
    final rawOnPressed = isLoading ? null : onPressed;
    final effectiveOnPressed = rawOnPressed == null
        ? null
        : () {
            if (enableSound) {
              SoundService.instance.playTap();
            }
            rawOnPressed();
          };
    final isEnabled = effectiveOnPressed != null;
    final child = _buildContent(context, isEnabled: isEnabled);

    final Widget button = switch (variant) {
      IronButtonVariant.primary => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          boxShadow: isEnabled ? IronGlow.primaryButton : null,
        ),
        child: ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.kiwiLime,
            foregroundColor: AppColors.nearBlack,
            disabledBackgroundColor: AppColors.charcoalElevated,
            disabledForegroundColor: AppColors.secondaryGray,
            elevation: 0,
            minimumSize: Size(0, height),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
            ),
          ),
          child: child,
        ),
      ),
      IronButtonVariant.secondary => OutlinedButton(
        onPressed: effectiveOnPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.charcoalElevated,
          foregroundColor: AppColors.offWhite,
          disabledForegroundColor: AppColors.secondaryGray,
          side: const BorderSide(color: AppColors.subtleBorder),
          minimumSize: Size(0, height),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          ),
        ),
        child: child,
      ),
      IronButtonVariant.ghost => TextButton(
        onPressed: effectiveOnPressed,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.kiwiLime,
          disabledForegroundColor: AppColors.secondaryGray,
          minimumSize: Size(0, height),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          ),
        ),
        child: child,
      ),
      IronButtonVariant.danger => OutlinedButton(
        onPressed: effectiveOnPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.errorRed.withValues(alpha: 0.12),
          foregroundColor: AppColors.errorRed,
          disabledForegroundColor: AppColors.secondaryGray,
          side: BorderSide(color: AppColors.errorRed.withValues(alpha: 0.45)),
          minimumSize: Size(0, height),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          ),
        ),
        child: child,
      ),
    };

    final wrapped = IronTactile(
      enabled: isEnabled,
      enableHaptics: enableHaptics,
      child: button,
    );

    if (!expanded) {
      return wrapped;
    }

    return SizedBox(width: double.infinity, child: wrapped);
  }

  Widget _buildContent(BuildContext context, {required bool isEnabled}) {
    if (isLoading) {
      final spinnerColor = switch (variant) {
        IronButtonVariant.primary => AppColors.nearBlack,
        IronButtonVariant.danger => AppColors.errorRed,
        IronButtonVariant.secondary ||
        IronButtonVariant.ghost => AppColors.kiwiLime,
      };
      return SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          valueColor: AlwaysStoppedAnimation<Color>(spinnerColor),
        ),
      );
    }

    final Color contentColor = switch (variant) {
      IronButtonVariant.primary =>
        isEnabled ? AppColors.nearBlack : AppColors.secondaryGray,
      IronButtonVariant.secondary =>
        isEnabled ? AppColors.offWhite : AppColors.secondaryGray,
      IronButtonVariant.ghost =>
        isEnabled ? AppColors.kiwiLime : AppColors.secondaryGray,
      IronButtonVariant.danger =>
        isEnabled ? AppColors.errorRed : AppColors.secondaryGray,
    };

    final labelStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: contentColor,
      fontWeight: FontWeight.w700,
    );

    if (icon == null) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, maxLines: 1, style: labelStyle),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: contentColor),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: labelStyle),
          ),
        ),
      ],
    );
  }
}
