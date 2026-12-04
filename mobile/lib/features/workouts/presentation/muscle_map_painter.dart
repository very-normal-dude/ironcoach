import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'muscle_map_data.dart';
import 'muscle_svg_paths.dart';

enum _MuscleHighlightLevel { none, secondary, primary }

/// Renders the realistic Front or Back anatomical SVG muscle diagram styled
/// for the Iron Coach dark theme (`#1E231E` / `#2A302A` / `#3A423A` / `#C7FF35`).
///
/// Supports single-muscle selection via [selectedMuscle] or multi-muscle
/// highlighting via [primaryMuscles] (bright `#C7FF35`) and
/// [secondaryMuscles] (softer tinted green).
class MuscleMapPainter extends CustomPainter {
  const MuscleMapPainter({
    required this.isBackView,
    this.selectedMuscle,
    this.primaryMuscles = const <BodyMuscleGroup>{},
    this.secondaryMuscles = const <BodyMuscleGroup>{},
  });

  final bool isBackView;
  final BodyMuscleGroup? selectedMuscle;
  final Set<BodyMuscleGroup> primaryMuscles;
  final Set<BodyMuscleGroup> secondaryMuscles;

  static ({double scale, Offset offset}) _layoutTransform(Size size) {
    final scale = math.min(
      size.width / kMuscleSvgWidth,
      size.height / kMuscleSvgHeight,
    );
    final dx = (size.width - kMuscleSvgWidth * scale) * 0.5;
    final dy = (size.height - kMuscleSvgHeight * scale) * 0.5;
    return (scale: scale, offset: Offset(dx, dy));
  }

  /// Exact vector hit-test against the Front or Back anatomical SVG muscle paths.
  static BodyMuscleGroup? hitTestMuscle(
    Offset localPos,
    Size size, {
    required bool isBackView,
  }) {
    final layout = _layoutTransform(size);
    if (layout.scale <= 0) return null;

    final svgPt = Offset(
      (localPos.dx - layout.offset.dx) / layout.scale,
      (localPos.dy - layout.offset.dy) / layout.scale,
    );

    final groups = isBackView
        ? MuscleSvgAtlas.backMuscles
        : MuscleSvgAtlas.frontMuscles;

    // 1. Exact path containment check.
    for (final entry in groups) {
      for (final path in entry.paths) {
        if (path.contains(svgPt)) {
          return entry.group;
        }
      }
    }

    // 2. Small touch-tolerance ring (~10 SVG units) for slender muscles.
    const offsets = <Offset>[
      Offset(-9, 0),
      Offset(9, 0),
      Offset(0, -9),
      Offset(0, 9),
    ];
    for (final entry in groups) {
      for (final path in entry.paths) {
        for (final delta in offsets) {
          if (path.contains(svgPt + delta)) {
            return entry.group;
          }
        }
      }
    }

    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final layout = _layoutTransform(size);

    canvas.save();
    canvas.translate(layout.offset.dx, layout.offset.dy);
    canvas.scale(layout.scale, layout.scale);

    // Subtle Kiwi Lime floor aura under the feet
    final stageCenter = const Offset(150, 545);
    canvas.drawOval(
      Rect.fromCenter(center: stageCenter, width: 170, height: 22),
      Paint()
        ..shader = ui.Gradient.radial(
          stageCenter,
          85,
          <Color>[
            AppColors.kiwiLime.withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ),
    );

    // Dark anatomical body silhouette fill + crisp outline
    final bodyShader = ui.Gradient.linear(
      const Offset(150, 20),
      const Offset(150, 545),
      const <Color>[Color(0xFF2A302A), Color(0xFF1E231E), Color(0xFF171B17)],
      const <double>[0.0, 0.55, 1.0],
    );
    final silhouetteFill = Paint()
      ..shader = bodyShader
      ..style = PaintingStyle.fill;
    final silhouetteStroke = Paint()
      ..color = const Color(0xFF3A423A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(MuscleSvgAtlas.bodySilhouettePath, silhouetteFill);
    canvas.drawPath(MuscleSvgAtlas.bodySilhouettePath, silhouetteStroke);

    canvas.drawPath(MuscleSvgAtlas.headPath, silhouetteFill);
    canvas.drawPath(MuscleSvgAtlas.headPath, silhouetteStroke);

    // Fine anatomical contour lines (clavicles/sternum or spine/knee creases)
    final detailPaint = Paint()
      ..color = const Color(0xFF3A423A).withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round;
    final details = isBackView
        ? MuscleSvgAtlas.backDetailLines
        : MuscleSvgAtlas.frontDetailLines;
    for (final line in details) {
      canvas.drawPath(line, detailPaint);
    }

    // Muscle groups (unselected first, secondary next, primary last so glow sits cleanly on top)
    final effectivePrimary = <BodyMuscleGroup>{
      if (selectedMuscle != null) selectedMuscle!,
      ...primaryMuscles,
    };
    final effectiveSecondary = secondaryMuscles.difference(effectivePrimary);

    final muscles = isBackView
        ? MuscleSvgAtlas.backMuscles
        : MuscleSvgAtlas.frontMuscles;

    for (final entry in muscles) {
      if (effectivePrimary.contains(entry.group) ||
          effectiveSecondary.contains(entry.group)) {
        continue;
      }
      _paintMusclePaths(
        canvas,
        entry.paths,
        level: _MuscleHighlightLevel.none,
      );
    }
    for (final entry in muscles) {
      if (!effectiveSecondary.contains(entry.group)) continue;
      _paintMusclePaths(
        canvas,
        entry.paths,
        level: _MuscleHighlightLevel.secondary,
      );
    }
    for (final entry in muscles) {
      if (!effectivePrimary.contains(entry.group)) continue;
      _paintMusclePaths(
        canvas,
        entry.paths,
        level: _MuscleHighlightLevel.primary,
      );
    }

    canvas.restore();
  }

  void _paintMusclePaths(
    Canvas canvas,
    List<Path> paths, {
    required _MuscleHighlightLevel level,
  }) {
    switch (level) {
      case _MuscleHighlightLevel.none:
        final fill = Paint()
          ..shader = ui.Gradient.linear(
            const Offset(150, 90),
            const Offset(150, 500),
            const <Color>[Color(0xFF2A312A), Color(0xFF202620)],
          )
          ..style = PaintingStyle.fill;
        final stroke = Paint()
          ..color = const Color(0xFF3A423A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25
          ..strokeJoin = StrokeJoin.round;

        for (final p in paths) {
          canvas.drawPath(p, fill);
          canvas.drawPath(p, stroke);
        }
      case _MuscleHighlightLevel.secondary:
        // Softer tinted green for secondary / supporting muscles
        final softGlowPaint = Paint()
          ..color = AppColors.kiwiLime.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4.2
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

        final secondaryFill = Paint()
          ..shader = ui.Gradient.linear(
            const Offset(150, 90),
            const Offset(150, 500),
            <Color>[
              AppColors.kiwiLime.withValues(alpha: 0.36),
              const Color(0xFF6B8F16).withValues(alpha: 0.30),
            ],
          )
          ..style = PaintingStyle.fill;

        final secondaryStroke = Paint()
          ..color = AppColors.kiwiLime.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..strokeJoin = StrokeJoin.round;

        for (final p in paths) {
          canvas.drawPath(p, softGlowPaint);
          canvas.drawPath(p, secondaryFill);
          canvas.drawPath(p, secondaryStroke);
        }
      case _MuscleHighlightLevel.primary:
        // Glowing Kiwi Lime primary highlight
        final glowPaint = Paint()
          ..color = AppColors.kiwiLime.withValues(alpha: 0.36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

        final selectedFill = Paint()
          ..shader = ui.Gradient.linear(
            const Offset(150, 90),
            const Offset(150, 500),
            const <Color>[AppColors.kiwiLime, Color(0xFF9AD419)],
          )
          ..style = PaintingStyle.fill;

        final selectedStroke = Paint()
          ..color = const Color(0xFFE7FF9E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round;

        for (final p in paths) {
          canvas.drawPath(p, glowPaint);
          canvas.drawPath(p, selectedFill);
          canvas.drawPath(p, selectedStroke);
        }
    }
  }

  @override
  bool shouldRepaint(covariant MuscleMapPainter oldDelegate) {
    return oldDelegate.isBackView != isBackView ||
        oldDelegate.selectedMuscle != selectedMuscle ||
        !setEquals(oldDelegate.primaryMuscles, primaryMuscles) ||
        !setEquals(oldDelegate.secondaryMuscles, secondaryMuscles);
  }
}
