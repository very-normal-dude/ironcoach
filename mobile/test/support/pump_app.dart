import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/features/coach/presentation/coach_screen.dart';
import 'package:iron_coach/features/home/presentation/home_coach_centerpiece.dart';
import 'package:iron_coach/features/home/presentation/home_screen.dart';

Finder findNavTab(String label) => find.descendant(
  of: find.byKey(const ValueKey('floating_nav_capsule')),
  matching: find.byTooltip(label),
);

/// Advance finite transitions, including asynchronous chat stream cleanup.
Future<void> pumpApp(WidgetTester tester) async {
  const frame = Duration(milliseconds: 100);
  final centerpiece = find.byType(
    HomeCoachCenterpieceCard,
    skipOffstage: false,
  );
  var homeFrames = 0;
  var frames = 0;
  final deadline = tester.binding.clock.fromNowBy(const Duration(minutes: 10));
  do {
    await tester.pump(frame);
    // Stream subscription cancellation can complete on the real event loop.
    // Yield during long animations so the sending indicator can stop.
    if (++frames % 10 == 0 && tester.binding.hasScheduledFrame &&
        find.byType(CoachScreen).evaluate().isNotEmpty) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }
    // Allow half a second of frames on Home for route and overlay transitions.
    // The following finder or assertion still has to observe the expected UI.
    if (centerpiece.evaluate().any(
      (element) => TickerMode.valuesOf(element).enabled,
    )) {
      if (++homeFrames == 5) return;
    } else {
      homeFrames = 0;
    }
    if (tester.binding.clock.now().isAfter(deadline)) {
      throw TestFailure('App did not settle outside the animated Home screen.');
    }
  } while (tester.binding.hasScheduledFrame);
}

Future<void> scrollHomeTo(
  WidgetTester tester,
  Finder target, {
  double delta = 220,
}) async {
  final scrollable = find
      .descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(target, delta, scrollable: scrollable);
  await pumpApp(tester);
}
