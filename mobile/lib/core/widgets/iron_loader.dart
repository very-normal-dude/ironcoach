import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Minimal Kiwi-Lime loading indicator for IRON COACH.
class IronLoader extends StatelessWidget {
  const IronLoader({
    super.key,
    this.size = 28,
    this.strokeWidth = 2.6,
    this.message,
  });

  final double size;
  final double strokeWidth;
  final String? message;

  @override
  Widget build(BuildContext context) {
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
