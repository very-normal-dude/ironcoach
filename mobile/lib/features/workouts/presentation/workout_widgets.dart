import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';

/// Formats numeric weights/volumes cleanly (`80.0` -> `80`, `82.5` -> `82.5`).
String formatWeightValue(double value) {
  if (value % 1 == 0) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(1);
}

/// Dark rounded thumbnail frame for exercises with graceful fallback on null/error.
class ExerciseThumbnail extends StatelessWidget {
  const ExerciseThumbnail({
    super.key,
    required this.url,
    this.size = 58,
    this.borderRadius = 14,
  });

  final String? url;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final trimmed = url?.trim();
    final hasUrl = trimmed != null && trimmed.isNotEmpty;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasUrl
          ? Image.network(
              trimmed,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const _ThumbnailFallback(),
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return const _ThumbnailFallback(isLoading: true);
              },
            )
          : const _ThumbnailFallback(),
    );
  }
}

class _ThumbnailFallback extends StatelessWidget {
  const _ThumbnailFallback({this.isLoading = false});

  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: isLoading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.kiwiLime),
              ),
            )
          : const Icon(
              Icons.fitness_center_rounded,
              color: AppColors.secondaryGray,
              size: 24,
            ),
    );
  }
}

/// Compact dark pill for muscle, equipment, level, and category metadata.
class IronMetaPill extends StatelessWidget {
  const IronMetaPill({
    super.key,
    required this.label,
    this.accentColor,
    this.icon,
  });

  final String label;
  final Color? accentColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final borderColor = accentColor != null
        ? accentColor!.withValues(alpha: 0.45)
        : AppColors.subtleBorder;
    final bgColor = accentColor != null
        ? accentColor!.withValues(alpha: 0.12)
        : AppColors.nearBlack;
    final textColor = accentColor ?? AppColors.offWhite;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kiwi Lime personal record badge (`#C7FF35`).
class IronPrBadge extends StatelessWidget {
  const IronPrBadge({super.key, this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.kiwiLime.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.kiwiLime.withValues(alpha: 0.55)),
        boxShadow: IronGlow.highlight,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            size: 12,
            color: AppColors.kiwiLime,
          ),
          const SizedBox(width: 4),
          Text(
            label ?? strings.prBadge,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.kiwiLime,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
