import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/features/home/presentation/home_coach_centerpiece.dart';
import 'package:iron_coach/features/home/presentation/home_screen.dart';

Finder findNavTab(String label) => find.descendant(
  of: find.byKey(const ValueKey('floating_nav_capsule')),
  matching: find.byTooltip(label),
);

/// Advances finite app transitions while Home's ambient animation keeps ticking.
Future<void> pumpApp(WidgetTester tester) async {
  const frame = Duration(milliseconds: 100);
  final centerpiece = find.byType(
    HomeCoachCenterpieceCard,
    skipOffstage: false,
  );
  var homeFrames = 0;
  final deadline = tester.binding.clock.fromNowBy(const Duration(minutes: 10));
  do {
    await tester.pump(frame);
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
