import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/iron_tactile.dart';

/// Formats numeric weights/volumes cleanly (`80.0` -> `80`, `82.5` -> `82.5`).
String formatWeightValue(double value) {
  if (value % 1 == 0) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(1);
}

/// Shares the original image file between thumbnails and exercise details.
ImageProvider<Object> exerciseImageProvider(String url) =>
    kIsWeb ? NetworkImage(url) : CachedNetworkImageProvider(url);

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
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cachePx = (size * dpr).round().clamp(32, 512);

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
          ? Image(
              image: ResizeImage.resizeIfNeeded(
                cachePx,
                cachePx,
                exerciseImageProvider(trimmed),
              ),
              width: size,
              height: size,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const _ThumbnailFallback(),
              frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                if (frame != null || wasSynchronouslyLoaded) return child;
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
    return ColoredBox(
      color: AppColors.charcoal,
      child: Center(
        child: Icon(
          Icons.fitness_center_rounded,
          color: isLoading
              ? AppColors.secondaryGray.withValues(alpha: 0.45)
              : AppColors.secondaryGray,
          size: 22,
        ),
      ),
    );
  }
}

/// Horizontal scrollable filter chip strip shared by Exercise Library and Picker.
class ExerciseFilterChipStrip extends StatelessWidget {
  const ExerciseFilterChipStrip({
    super.key,
    required this.items,
    required this.selectedKey,
    required this.onSelect,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  final List<({String? key, String label})> items;
  final String? selectedKey;
  final ValueChanged<String?> onSelect;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: items
            .map((item) {
              final isSelected = selectedKey == item.key;

              return IronTactile(
                pressedScale: 0.95,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => onSelect(item.key),
                    borderRadius: BorderRadius.circular(999),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      constraints: const BoxConstraints(minHeight: 38),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.kiwiLime.withValues(alpha: 0.16)
                            : AppColors.charcoal,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.kiwiLime
                              : AppColors.subtleBorder,
                        ),
                      ),
                      child: Text(
                        item.label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: isSelected
                                  ? AppColors.kiwiLime
                                  : AppColors.offWhite,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                      ),
                    ),
                  ),
                ),
              );
            })
            .toList(growable: false),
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
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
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
