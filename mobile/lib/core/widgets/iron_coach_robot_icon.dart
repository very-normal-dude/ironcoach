import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Sleek, geometric, tech-forward AI coach robot head vector icon with a
/// glowing Kiwi Lime (`#C7FF35`) visor and optional expressive wink factor.
class IronCoachRobotIcon extends StatelessWidget {
  const IronCoachRobotIcon({
    super.key,
    this.size = 24,
    this.active = true,
    this.frameColor,
    this.visorColor = AppColors.kiwiLime,
    this.showGlow = true,
    this.winkAmount = 0.0,
  });

  final double size;
  final bool active;
  final Color? frameColor;
  final Color visorColor;
  final bool showGlow;

  /// `0.0` = both optics open, `1.0` = friendly right-optic cyber wink.
  final double winkAmount;

  @override
  Widget build(BuildContext context) {
    final resolvedFrame =
        frameColor ?? (active ? AppColors.kiwiLime : AppColors.secondaryGray);

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size.square(size),
        painter: _IronCoachRobotPainter(
          active: active,
          frameColor: resolvedFrame,
          visorColor: visorColor,
          showGlow: showGlow,
          winkAmount: winkAmount.clamp(0.0, 1.0),
        ),
      ),
    );
  }
}

/// Continuously animated living AI Coach avatar featuring gentle breathing,
/// floating levitation, ambient Kiwi Lime aura pulse, and a periodic friendly
/// wink every few seconds.
class LivingAiCoachAvatar extends StatefulWidget {
  const LivingAiCoachAvatar({
    super.key,
    this.size = 54,
    this.iconSize = 30,
  });

  final double size;
  final double iconSize;

  @override
  State<LivingAiCoachAvatar> createState() => _LivingAiCoachAvatarState();
}

class _LivingAiCoachAvatarState extends State<LivingAiCoachAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final phase = t * 2 * math.pi;
          final breath = 0.5 + 0.5 * math.sin(phase);
          final floatY = -2.2 * math.sin(phase);
          final scale = 1.0 + 0.035 * breath;

          // Friendly periodic wink once every 4s during [0.74, 0.86].
          double winkAmount = 0.0;
          if (t >= 0.74 && t <= 0.86) {
            final winkProgress = ((t - 0.74) / 0.12).clamp(0.0, 1.0);
            winkAmount = math.sin(winkProgress * math.pi);
          }

          final auraAlpha = 0.14 + 0.14 * breath;
          final borderAlpha = 0.48 + 0.34 * breath;

          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Transform.scale(
                  scale: 1.0 + 0.08 * breath,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.size * 0.34),
                      gradient: RadialGradient(
                        colors: [
                          AppColors.kiwiLime.withValues(alpha: auraAlpha),
                          AppColors.kiwiLime.withValues(alpha: auraAlpha * 0.25),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, floatY),
                  child: Transform.scale(
                    scale: scale,
                    child: Container(
                      width: widget.size,
                      height: widget.size,
                      decoration: BoxDecoration(
                        color: AppColors.charcoalElevated,
                        borderRadius: BorderRadius.circular(widget.size * 0.32),
                        border: Border.all(
                          color: AppColors.kiwiLime.withValues(
                            alpha: borderAlpha,
                          ),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.kiwiLime.withValues(
                              alpha: 0.18 + 0.14 * breath,
                            ),
                            blurRadius: 16 + 8 * breath,
                            spreadRadius: -2,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: IronCoachRobotIcon(
                        size: widget.iconSize,
                        active: true,
                        winkAmount: winkAmount,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _IronCoachRobotPainter extends CustomPainter {
  const _IronCoachRobotPainter({
    required this.active,
    required this.frameColor,
    required this.visorColor,
    required this.showGlow,
    required this.winkAmount,
  });

  final bool active;
  final Color frameColor;
  final Color visorColor;
  final bool showGlow;
  final double winkAmount;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    // Side sensor pods (left & right).
    final leftPod = Path()
      ..moveTo(3.4, 9.6)
      ..lineTo(1.8, 10.6)
      ..lineTo(1.8, 14.4)
      ..lineTo(3.4, 15.4)
      ..close();

    final rightPod = Path()
      ..moveTo(20.6, 9.6)
      ..lineTo(22.2, 10.6)
      ..lineTo(22.2, 14.4)
      ..lineTo(20.6, 15.4)
      ..close();

    // Top geometric crown fin.
    final crestPath = Path()
      ..moveTo(9.4, 3.6)
      ..lineTo(10.4, 2.0)
      ..lineTo(13.6, 2.0)
      ..lineTo(14.6, 3.6)
      ..close();

    // Main armored chamfered helmet silhouette.
    final headPath = Path()
      ..moveTo(7.4, 3.8)
      ..lineTo(16.6, 3.8)
      ..lineTo(20.2, 7.2)
      ..lineTo(20.2, 14.6)
      ..lineTo(16.4, 20.6)
      ..lineTo(7.6, 20.6)
      ..lineTo(3.8, 14.6)
      ..lineTo(3.8, 7.2)
      ..close();

    if (active) {
      final fillPaint = Paint()
        ..color = frameColor
        ..style = PaintingStyle.fill;
      canvas.drawPath(leftPod, fillPaint);
      canvas.drawPath(rightPod, fillPaint);
      canvas.drawPath(crestPath, fillPaint);
      canvas.drawPath(headPath, fillPaint);

      // Dark visor recess inside active filled chassis for crisp contrast.
      final visorRecess = Path()
        ..moveTo(5.8, 9.0)
        ..lineTo(18.2, 9.0)
        ..lineTo(17.3, 13.8)
        ..lineTo(6.7, 13.8)
        ..close();

      final recessPaint = Paint()
        ..color = AppColors.nearBlack
        ..style = PaintingStyle.fill;
      canvas.drawPath(visorRecess, recessPaint);

      // Subtle jaw vent accent in dark ink.
      final jawVentPaint = Paint()
        ..color = AppColors.nearBlack
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        const Offset(9.4, 17.1),
        const Offset(14.6, 17.1),
        jawVentPaint,
      );
    } else {
      final strokePaint = Paint()
        ..color = frameColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(leftPod, strokePaint);
      canvas.drawPath(rightPod, strokePaint);
      canvas.drawPath(crestPath, strokePaint);
      canvas.drawPath(headPath, strokePaint);

      // Clean outlined visor frame & jaw vent.
      final visorFrame = Path()
        ..moveTo(6.3, 9.3)
        ..lineTo(17.7, 9.3)
        ..lineTo(17.0, 13.5)
        ..lineTo(7.0, 13.5)
        ..close();
      canvas.drawPath(
        visorFrame,
        Paint()
          ..color = AppColors.nearBlack.withValues(alpha: 0.75)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        visorFrame,
        Paint()
          ..color = frameColor.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.15
          ..strokeJoin = StrokeJoin.round,
      );

      canvas.drawLine(
        const Offset(9.6, 17.1),
        const Offset(14.4, 17.1),
        strokePaint..strokeWidth = 1.35,
      );
    }

    // Glowing angular cyber visor (split tactical optic bar).
    final leftOptic = Path()
      ..moveTo(7.2, 10.4)
      ..lineTo(11.3, 10.8)
      ..lineTo(11.1, 12.4)
      ..lineTo(7.6, 12.4)
      ..close();

    final resolvedVisorColor = active
        ? visorColor
        : visorColor.withValues(alpha: 0.78);

    final visorPaint = Paint()
      ..color = resolvedVisorColor
      ..style = PaintingStyle.fill;
    canvas.drawPath(leftOptic, visorPaint);

    if (winkAmount <= 0.15) {
      final rightOptic = Path()
        ..moveTo(16.8, 10.4)
        ..lineTo(12.7, 10.8)
        ..lineTo(12.9, 12.4)
        ..lineTo(16.4, 12.4)
        ..close();
      canvas.drawPath(rightOptic, visorPaint);
    } else {
      // Friendly curved cyber-wink arc as the right optic closes.
      final arcLift = 0.85 * winkAmount;
      final winkStroke = Paint()
        ..color = resolvedVisorColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.45 - 0.35 * winkAmount
        ..strokeCap = StrokeCap.round;
      final winkPath = Path()
        ..moveTo(12.8, 11.7)
        ..quadraticBezierTo(14.7, 11.7 - arcLift, 16.6, 11.5);
      canvas.drawPath(winkPath, winkStroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IronCoachRobotPainter oldDelegate) {
    return oldDelegate.active != active ||
        oldDelegate.frameColor != frameColor ||
        oldDelegate.visorColor != visorColor ||
        oldDelegate.showGlow != showGlow ||
        oldDelegate.winkAmount != winkAmount;
  }
}
