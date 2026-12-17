import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The same artwork drives the launcher, small in-app marks and launch film.
class IronLogo extends StatelessWidget {
  const IronLogo({super.key, this.size = 96, this.showGlow = true});
  final double size;
  final bool showGlow;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(size),
      painter: IronMarkPainter(glow: showGlow),
    ),
  );
}

class IronMarkPainter extends CustomPainter {
  const IronMarkPainter({
    this.ms = 1350,
    this.glow = false,
    this.title = false,
  });
  final double ms;
  final bool glow;
  final bool title;

  double phase(double a, double b) => ((ms - a) / (b - a)).clamp(0.0, 1.0);
  double ease(double a, double b) => Curves.easeOutCubic.transform(phase(a, b));
  static const lime = Color(0xffcbff34);
  static final upper = Path()
    ..moveTo(2138, 848)
    ..lineTo(1846, 833)
    ..cubicTo(1684, 580, 1280, 740, 1334, 1040)
    ..cubicTo(1351, 1166, 1469, 1282, 1647, 1248)
    ..quadraticBezierTo(1534, 1339, 1410, 1382)
    ..cubicTo(940, 1170, 1115, 562, 1564, 562)
    ..lineTo(1780, 562)
    ..cubicTo(1995, 562, 2014, 708, 2138, 848)
    ..close();
  static final lower = Path()
    ..moveTo(858, 1586)
    ..quadraticBezierTo(1520, 1500, 1833, 1125)
    ..lineTo(2128, 1125)
    ..cubicTo(1930, 1420, 1895, 1428, 1575, 1428)
    ..cubicTo(1488, 1428, 1298, 1566, 858, 1586)
    ..close();
  static final leftLeaf = Path()
    ..moveTo(1600, 518)
    ..quadraticBezierTo(1578, 429, 1494, 375)
    ..quadraticBezierTo(1550, 425, 1582, 518)
    ..cubicTo(1450, 480, 1440, 381, 1425, 292)
    ..quadraticBezierTo(1612, 338, 1600, 518)
    ..close();
  static final rightLeaf = Path()
    ..moveTo(1624, 518)
    ..quadraticBezierTo(1665, 375, 1850, 283)
    ..quadraticBezierTo(1703, 380, 1652, 521)
    ..cubicTo(1860, 475, 1917, 351, 1926, 168)
    ..cubicTo(1836, 254, 1582, 232, 1624, 518)
    ..close();

  void light(Canvas c, Offset at, double radius, double opacity) {
    if (opacity <= 0) return;
    c.drawCircle(
      at,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            (radius > 500 ? lime : Colors.white).withValues(alpha: opacity),
            lime.withValues(alpha: opacity * .62),
            lime.withValues(alpha: 0),
          ],
          stops: const [0, .12, 1],
        ).createShader(Rect.fromCircle(center: at, radius: radius)),
    );
  }

  void green(
    Canvas c,
    Path path,
    double from,
    double to, {
    Offset? pivot,
    double spin = 0,
  }) {
    final p = ease(from, to);
    if (p == 0) return;
    final box = path.getBounds();
    c.save();
    if (pivot != null) {
      c.translate(pivot.dx, pivot.dy);
      c.rotate(spin * (1 - p));
      c.scale(p);
      c.translate(-pivot.dx, -pivot.dy);
    } else if (p < 1) {
      // Follow the curl of the C instead of scaling the whole mark.
      const center = Offset(1590, 992);
      final theta = path == upper ? -.18 : 2.55;
      final delta = path == upper ? -4.32 : -2.42;
      c.clipPath(
        Path()
          ..moveTo(center.dx, center.dy)
          ..arcTo(
            Rect.fromCircle(center: center, radius: 1250),
            theta,
            delta * p,
            false,
          )
          ..close(),
      );
    }
    c.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xfff6ff94),
            lime,
            Color(0xffb5ed02),
            Color(0xff659700),
          ],
          stops: [0, .34, .74, 1],
        ).createShader(box),
    );
    c.clipPath(path);
    c.drawPath(
      path.shift(const Offset(2, 7)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xaaffffc5), Color(0x00ffffff), Color(0x65faff71)],
        ).createShader(box),
    );
    c.restore();
  }

  void steel(Canvas c, Rect box, double corner) {
    final r = RRect.fromRectAndRadius(box, Radius.circular(corner));
    c.drawRRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xff65666b),
            Color(0xfffdfdfd),
            Color(0xffd6d7da),
            Color(0xff78797c),
            Color(0xff242528),
            Color(0xff4d4d50),
            Color(0xffebebeb),
          ],
          stops: [0, .17, .37, .49, .68, .83, 1],
        ).createShader(box),
    );
    c.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0x44ffffff), Color(0xb0ffffff)],
        ).createShader(box),
    );
    c.save();
    c.clipRRect(r);
    final gleam = phase(525, 880);
    if (gleam > 0 && gleam < 1) {
      final x = gleam * 740 - 370;
      c.drawRect(
        box,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x00ffffff), Color(0xbbffffff), Color(0x00ffffff)],
          ).createShader(Rect.fromLTWH(x - 86, box.top, 172, box.height)),
      );
    }
    c.drawOval(
      Rect.fromCenter(
        center: box.topCenter,
        width: box.width * 1.07,
        height: 24,
      ),
      Paint()..color = const Color(0xaaffffff),
    );
    c.drawOval(
      Rect.fromCenter(
        center: box.bottomCenter,
        width: box.width * 1.12,
        height: 18,
      ),
      Paint()..color = const Color(0x77000000),
    );
    c.restore();
  }

  void dumbbell(Canvas c) {
    final rod = ease(155, 420);
    if (rod == 0) return;
    c.save();
    c.translate(911, 970);
    c.rotate(-.32 * (1 - rod));
    steel(
      c,
      Rect.fromCenter(center: Offset.zero, width: 192 * rod, height: 490 * rod),
      6,
    );
    for (final sign in [-1, 1]) {
      c.save();
      c.scale(1, sign.toDouble());
      for (final inner in [true, false]) {
        final p = inner ? ease(238, 512) : ease(300, 554);
        if (p == 0) continue;
        final y = (inner ? 334 : 467) + 750 * (1 - p);
        c.save();
        c.translate(0, y);
        c.scale(p, p);
        steel(
          c,
          Rect.fromCenter(
            center: Offset.zero,
            width: inner ? 480 : 342,
            height: inner ? 116 : 102,
          ),
          24,
        );
        c.restore();
      }
      c.restore();
    }
    c.restore();
  }

  void orbit(Canvas c) {
    final p = phase(0, 820);
    if (p == 0 || p == 1) return;
    final a = Curves.easeInOutCubic.transform(p) * 5.1 - 3.9;
    const center = Offset(1390, 930);
    final box = Rect.fromCircle(center: center, radius: 912);
    for (final shift in [0.0, math.pi]) {
      final opacity = math.sin(math.pi * p) * (shift == 0 ? 1 : .38);
      for (int i = 0; i < 42; i++) {
        c.drawArc(
          box,
          a + shift - i * .047,
          .05,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 + 12 * (1 - i / 42)
            ..color = lime.withValues(alpha: opacity * (1 - i / 42)),
        );
      }
      final head = center + Offset.fromDirection(a + shift, 912);
      light(c, head, 175, opacity);
      c.drawCircle(
        head,
        10,
        Paint()..color = Colors.white.withValues(alpha: opacity),
      );
    }
  }

  @override
  void paint(Canvas c, Size size) {
    c.save();
    final scale = size.shortestSide / (title ? 2200 : 1660);
    c.translate(size.width / 2, size.height / 2);
    c.scale(scale);
    c.translate(-1390, title ? -1150 : -885);
    if (glow) {
      light(
        c,
        const Offset(1450, 900),
        1020,
        title ? .13 * ease(200, 580) : .085,
      );
    }
    if (title) orbit(c);
    final hit = phase(520, 760);
    if (title && hit > 0 && hit < 1) {
      for (final y in [590.0, 1350.0]) {
        light(c, Offset(910, y), 310, math.pow(1 - hit, 3).toDouble());
      }
    }
    dumbbell(c);
    green(c, upper, 490, 1020);
    green(c, lower, 690, 1100);
    green(c, leftLeaf, 800, 1020, pivot: const Offset(1600, 518), spin: .65);
    green(c, rightLeaf, 852, 1090, pivot: const Offset(1624, 518), spin: -.61);
    if (title) {
      final reveal = ease(904, 1200);
      if (reveal > 0) {
        c.save();
        c.translate(1390, 1650 + 88 * (1 - reveal));
        c.clipRect(Rect.fromLTWH(-990, 0, 1980, 450 * reveal));
        _wordmark(c);
        c.restore();
      }
      final shine = phase(1000, 1360);
      if (shine > 0 && shine < 1) {
        final x = 410 + shine * 2030;
        light(c, Offset(x, 1648), 128, math.sin(shine * math.pi) * .78);
        c.drawRect(
          Rect.fromLTWH(x - 290, 1645, 580, 6),
          Paint()
            ..shader = const LinearGradient(
              colors: [Colors.transparent, Colors.white, Colors.transparent],
            ).createShader(Rect.fromLTWH(x - 290, 1645, 580, 6)),
        );
      }
    }
    c.restore();
  }

  // Outlined lettering keeps the italic lockup identical across locales.
  void _wordmark(Canvas c) {
    c.save();
    c.skew(-.32, 0);
    c.translate(44, 0);
    final letters = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTWH(-730, 0, 100, 264))
      ..moveTo(-518, 264)
      ..lineTo(-518, 0)
      ..lineTo(-265, 0)
      ..quadraticBezierTo(-164, 0, -164, 86)
      ..quadraticBezierTo(-164, 165, -255, 175)
      ..lineTo(-131, 264)
      ..lineTo(-264, 264)
      ..lineTo(-380, 177)
      ..lineTo(-421, 177)
      ..lineTo(-421, 264)
      ..close()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-421, 58, 157, 61),
          const Radius.circular(17),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-64, 0, 358, 264),
          const Radius.circular(78),
        ),
      )
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(32, 61, 165, 142),
          const Radius.circular(24),
        ),
      )
      ..moveTo(377, 264)
      ..lineTo(377, 0)
      ..lineTo(475, 0)
      ..lineTo(645, 157)
      ..lineTo(645, 0)
      ..lineTo(736, 0)
      ..lineTo(736, 264)
      ..lineTo(637, 264)
      ..lineTo(468, 106)
      ..lineTo(468, 264)
      ..close();
    c.drawPath(
      letters,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xffeeeeee), Color(0xffbcbcc1)],
        ).createShader(letters.getBounds()),
    );
    c.restore();
    c.save();
    c.translate(0, 2034 - 1650);
    c.skew(-.28, 0);
    final ink = Paint()
      ..color = lime
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeJoin = StrokeJoin.round;
    for (final x in [-500.0, 250.0]) {
      c.drawPath(
        Path()
          ..moveTo(x + 48, -43)
          ..lineTo(x - 24, -43)
          ..quadraticBezierTo(x - 45, -43, x - 45, -20)
          ..lineTo(x - 45, 20)
          ..quadraticBezierTo(x - 45, 43, x - 24, 43)
          ..lineTo(x + 48, 43),
        ink,
      );
    }
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-295, -43, 90, 86),
        const Radius.circular(19),
      ),
      ink,
    );
    c.drawPath(
      Path()
        ..moveTo(-53, 51)
        ..lineTo(-6, -43)
        ..lineTo(7, -43)
        ..lineTo(53, 51)
        ..moveTo(-34, 16)
        ..lineTo(34, 16)
        ..moveTo(455, -52)
        ..lineTo(455, 52)
        ..moveTo(545, -52)
        ..lineTo(545, 52)
        ..moveTo(455, 0)
        ..lineTo(545, 0),
      ink,
    );
    for (final side in [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(side * 643, -7)
          ..lineTo(side * 945, 0)
          ..lineTo(side * 643, 7)
          ..close(),
        Paint()..color = lime,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(IronMarkPainter old) =>
      ms != old.ms || title != old.title || glow != old.glow;
}
