import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/l10n/content_direction.dart';
import 'package:iron_coach/core/l10n/numeric_input.dart';
import 'package:iron_coach/core/theme/app_colors.dart';
import 'package:iron_coach/core/widgets/iron_loader.dart';

void main() {
  test('mixed catalog names follow the first letter, not the app locale', () {
    expect(contentDirection('100 g • بيض'), TextDirection.ltr);
    expect(contentDirection('٢ × تمر (Dates)'), TextDirection.rtl);
    expect(contentDirection('٢٥٫٠'), isNull);
  });
  test('Arabic decimal input keeps cursor position', () {
    const value = TextEditingValue(
      text: '٧۲٫٥',
      selection: TextSelection.collapsed(offset: 4),
    );
    final result = const NumericInput().formatEditUpdate(
      TextEditingValue.empty,
      value,
    );
    expect(result.text, '72.5');
    expect(result.selection, value.selection);
  });

  test('secondary text remains readable on all card surfaces', () {
    for (final surface in [
      AppColors.nearBlack,
      AppColors.charcoal,
      AppColors.charcoalElevated,
    ]) {
      expect(
        (AppColors.secondaryGray.computeLuminance() + .05) /
            (surface.computeLuminance() + .05),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('placeholder supports intrinsic height in scrolling lists', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: IronLoader(skeleton: true, message: 'Loading'),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
  });
}
