import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/iron_metrics.dart';

/// Minimal Kiwi-Lime loading indicator for IRON COACH.
class IronLoader extends StatelessWidget {
  const IronLoader({
    super.key,
    this.size = 28,
    this.strokeWidth = 2.6,
    this.message,
    this.skeleton = false,
  });

  final double size;
  final double strokeWidth;
  final String? message;
  final bool skeleton;

  @override
  Widget build(BuildContext context) {
    if (skeleton) {
      return Semantics(
        liveRegion: true,
        label:
            message ??
            MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
        child: Align(
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.charcoal,
              borderRadius: BorderRadius.circular(IronMetrics.cardRadius),
            ),
            child: const Padding(
              padding: EdgeInsets.all(IronMetrics.inset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PlaceholderLine(.45),
                  SizedBox(height: 12),
                  _PlaceholderLine(1),
                  SizedBox(height: 8),
                  _PlaceholderLine(.72),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final indicator = SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: strokeWidth,
        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.kiwiLime),
      ),
    );

    if (message == null || message!.trim().isEmpty) {
      return Center(child: indicator);
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          indicator,
          const SizedBox(height: 12),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryGray),
          ),
        ],
      ),
    );
  }
}

class _PlaceholderLine extends StatelessWidget {
  const _PlaceholderLine(this.fraction);
  final double fraction;
  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: fraction,
    child: Container(
      height: 12,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: AppColors.subtleBorder,
      ),
    ),
  );
}
