import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/l10n/app_strings.dart';
import 'package:iron_coach/data/models/ai_coach.dart';
import 'package:iron_coach/features/coach/application/coach_providers.dart';
import 'package:iron_coach/features/home/presentation/home_coach_centerpiece.dart';
import 'package:iron_coach/features/home/presentation/home_plan_widgets.dart';

void main() {
  for (final language in ['ar', 'en']) {
    final strings = AppStrings.forLocale(Locale(language));
    Widget shell(Widget child) => MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: strings.isArabic
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: SizedBox(
            width: 300,
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    );

    testWidgets('Home opens coach and expands daily actions in $language', (
      tester,
    ) async {
      var opened = false;
      const rec = DailyRecommendation(
        date: '2026-12-17',
        timezone: 'UTC',
        source: 'rules',
        kind: DailyRecommendationKind.logMeal,
        title: 'Meal',
        recommendation: 'وجبة اليوم • Meal',
      );
      DailyRecommendation? chosen;
      await tester.pumpWidget(
        shell(
          HomeCoachCenterpieceCard(
            strings: strings,
            isGuest: false,
            summary: null,
            todayTemplate: null,
            adviceState: const CoachAdviceState(),
            dailyRecommendation: rec,
            onOpenCoach: () => opened = true,
            onTrainingAction: () {},
            onNutritionAction: () {},
            onDailyRecommendationAction: (item) => chosen = item,
          ),
        ),
      );
      expect(tester.widget<Text>(find.text(rec.recommendation)).maxLines, 2);
      expect(find.text(strings.dailyRecActionLogMeal), findsNothing);
      await tester.tap(find.byTooltip(strings.homeCoachOpenCta));
      expect(opened, isTrue);
      await tester.tap(find.text(strings.homeRecommendationsTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.dailyRecActionLogMeal));
      expect(chosen, same(rec));
      await tester.ensureVisible(find.text(strings.hideCoachDetails));
      await tester.tap(find.text(strings.hideCoachDetails));
      await tester.pumpAndSettle();
      expect(find.text(strings.dailyRecActionLogMeal), findsNothing);
    });

    testWidgets(
      'An unfinished session offers resume on a rest day in $language',
      (tester) async {
        var resumed = false;
        await tester.pumpWidget(
          shell(
            TodayPlanCard(
              strings: strings,
              todayTemplate: null,
              resume: true,
              onStartQuickLog: () => resumed = true,
              onChooseDifferent: () {},
            ),
          ),
        );
        expect(find.text(strings.todayRestDayTitle), findsNothing);
        await tester.tap(find.text(strings.resumeActiveSessionCta));
        expect(resumed, isTrue);
      },
    );
  }
}
