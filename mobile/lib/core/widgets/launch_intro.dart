import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../services/sound_service.dart';
import 'iron_logo.dart';

/// Keeps routing and session recovery running behind the cold-start film.
class LaunchIntro extends StatefulWidget {
  const LaunchIntro({super.key});

  @override
  State<LaunchIntro> createState() => _LaunchIntroState();
}

class _LaunchIntroState extends State<LaunchIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _film;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _film = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _done) return;
      SoundService.instance.play(IronSound.intro);
      _film.forward().then((_) {
        if (mounted) setState(() => _done = true);
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _done = true;
  }

  @override
  void dispose() {
    _film.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return const SizedBox.shrink();
    return Positioned.fill(
      child: BlockSemantics(
        child: AbsorbPointer(
          child: AnimatedBuilder(
            animation: _film,
            // Preserve the original 1600 ms keyframes at two-thirds speed.
            builder: (context, child) => IntroFrame(ms: _film.value * 1600),
          ),
        ),
      ),
    );
  }
}

class IntroFrame extends StatelessWidget {
  const IntroFrame({super.key, required this.ms});
  final double ms;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity:
        1 - Curves.easeInOut.transform(((ms - 1390) / 210).clamp(0.0, 1.0)),
    child: ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = math.min(360.0, box.biggest.shortestSide * .71);
          return Center(
            child: CustomPaint(
              size: Size.square(side),
              painter: IronMarkPainter(ms: ms, title: true, glow: true),
            ),
          );
        },
      ),
    ),
  );
}
