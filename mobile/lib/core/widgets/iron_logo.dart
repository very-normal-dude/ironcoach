import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/iron_glow.dart';

/// Geometric athletic IRON COACH emblem with a subtle low-opacity Kiwi Lime
/// (`#C7FF35`) radial glow.
class IronLogo extends StatelessWidget {
  const IronLogo({super.key, this.size = 96, this.showGlow = true});

  final double size;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final glowSize = size * 1.85;
    final glowOffset = -(glowSize - size) / 2;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (showGlow)
            Positioned(
              left: glowOffset,
              top: glowOffset,
              width: glowSize,
              height: glowSize,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.kiwiLime.withValues(alpha: 0.16),
                        AppColors.kiwiLime.withValues(alpha: 0.05),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.52, 1.0],
                    ),
                  ),
                ),
              ),
            ),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.charcoal.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(size * 0.28),
              border: Border.all(
                color: AppColors.kiwiLime.withValues(alpha: 0.42),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.nearBlack.withValues(alpha: 0.55),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
                if (showGlow) ...IronGlow.welcomeLogo,
              ],
            ),
            child: CustomPaint(
              size: Size.square(size),
              painter: const _IronLogoPainter(),
            ),
          ),
        ],
      ),
    );
  }
}

class _IronLogoPainter extends CustomPainter {
  const _IronLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 64.0;
    canvas.save();
    canvas.scale(scale, scale);

    // Outer hexagonal weight-plate ring.
    final hexRing = Path()
      ..moveTo(32, 10)
      ..lineTo(51, 21)
      ..lineTo(51, 43)
      ..lineTo(32, 54)
      ..lineTo(13, 43)
      ..lineTo(13, 21)
      ..close();

    canvas.drawPath(
      hexRing,
      Paint()
        ..color = AppColors.subtleBorder.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );

    // Inner precision barbell & upright 'I' core in crisp Off White.
    final plateBarPaint = Paint()
      ..color = AppColors.offWhite
      ..style = PaintingStyle.fill;

    // Left weight plates.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(16.5, 25.0, 4.0, 14.0),
        const Radius.circular(1.5),
      ),
      plateBarPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(21.5, 22.0, 4.2, 20.0),
        const Radius.circular(1.6),
      ),
      plateBarPaint,
    );

    // Right weight plates.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(38.3, 22.0, 4.2, 20.0),
        const Radius.circular(1.6),
      ),
      plateBarPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(43.5, 25.0, 4.0, 14.0),
        const Radius.circular(1.5),
      ),
      plateBarPaint,
    );

    // Center Kiwi Lime precision bar + upward athletic chevron.
    final limePaint = Paint()
      ..color = AppColors.kiwiLime
      ..style = PaintingStyle.fill;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(26.5, 30.1, 11.0, 3.8),
        const Radius.circular(1.5),
      ),
      limePaint,
    );

    final apexChevron = Path()
      ..moveTo(32, 16.5)
      ..lineTo(37.5, 22.5)
      ..lineTo(34.5, 22.5)
      ..lineTo(32, 19.8)
      ..lineTo(29.5, 22.5)
      ..lineTo(26.5, 22.5)
      ..close();
    canvas.drawPath(apexChevron, limePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IronLogoPainter oldDelegate) => false;
}
