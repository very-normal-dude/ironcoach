import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/services/sound_service.dart';
import 'package:iron_coach/core/widgets/launch_intro.dart';

void main() {
  Widget launch({bool reduced = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: const Directionality(
      textDirection: TextDirection.rtl,
      child: Stack(children: [SizedBox.expand(), LaunchIntro()]),
    ),
  );

  testWidgets('cold start plays once over the running app even when muted', (
    tester,
  ) async {
    final sounds = SoundService.instance;
    await sounds.setEnabled(false);
    addTearDown(() => sounds.setEnabled(true));
    await tester.pumpWidget(launch());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 825));
    expect(
      tester.widget<IntroFrame>(find.byType(IntroFrame)).ms,
      closeTo(550, 1),
    );
    await tester.pumpWidget(launch());
    await tester.pump(const Duration(milliseconds: 1565));
    expect(find.byType(IntroFrame), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(find.byType(IntroFrame), findsNothing);
    await tester.pumpWidget(launch());
    expect(find.byType(IntroFrame), findsNothing);
  });

  testWidgets('reduced motion bypasses the launch overlay immediately', (
    tester,
  ) async {
    await tester.pumpWidget(launch(reduced: true));
    expect(find.byType(IntroFrame), findsNothing);
  });
}
