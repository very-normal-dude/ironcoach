import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/l10n/app_strings.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/core/theme/app_colors.dart';
import 'package:iron_coach/core/widgets/iron_button.dart';
import 'package:iron_coach/core/widgets/iron_card.dart';
import 'package:iron_coach/core/widgets/iron_loader.dart';
import 'package:iron_coach/core/widgets/iron_text_field.dart';
import 'package:iron_coach/main.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Provider overload has a localized retry message', () {
    const detail = 'The AI provider returned an error (HTTP 503).';
    expect(
      AppStrings.forLocale(const Locale('ar'))
          .errorForStatus(502, serverDetail: detail),
      'مزوّد الذكاء الاصطناعي غير متاح مؤقتاً. حاول بعد قليل.',
    );
    expect(
      AppStrings.forLocale(const Locale('en'))
          .errorForStatus(502, serverDetail: detail),
      'The AI provider is temporarily unavailable. Try again shortly.',
    );
  });

  testWidgets('IronCoachApp defaults to Arabic RTL on Welcome and toggles to English LTR',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
        ],
        child: const IronCoachApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('IRON COACH'), findsOneWidget);
    expect(find.text('ابدأ الآن'), findsOneWidget);
    expect(find.text('لدي حساب بالفعل'), findsOneWidget);

    final initialDirectionality = tester.widget<Directionality>(
      find.byType(Directionality).first,
    );
    expect(initialDirectionality.textDirection, TextDirection.rtl);

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.theme?.scaffoldBackgroundColor, AppColors.nearBlack);
    expect(materialApp.theme?.colorScheme.primary, AppColors.kiwiLime);
    expect(materialApp.theme?.colorScheme.surface, AppColors.charcoal);

    await tester.tap(find.text('AR'));
    await tester.pumpAndSettle();

    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
    expect(prefs.getString('iron_coach_locale'), 'en');
  });

  testWidgets('Core UI primitives render and respond to interaction',
      (WidgetTester tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.nearBlack,
          body: Column(
            children: [
              IronCard(
                onTap: () => tapped = true,
                child: const Text('Card Content'),
              ),
              IronButton(
                label: 'Primary Action',
                onPressed: () => tapped = true,
              ),
              const IronButton(
                label: 'Loading Action',
                isLoading: true,
              ),
              const IronTextField(
                label: 'Email',
                hint: 'user@example.com',
              ),
              const IronLoader(message: 'Syncing'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Card Content'), findsOneWidget);
    expect(find.text('Primary Action'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Syncing'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));

    await tester.tap(find.text('Primary Action'));
    expect(tapped, isTrue);
  });
}
