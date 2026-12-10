import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/data/models/exercise.dart';
import 'package:iron_coach/data/repositories/guest_catalog_data.dart';
import 'package:iron_coach/features/workouts/application/exercise_favorites_provider.dart';
import 'package:iron_coach/features/workouts/application/workouts_providers.dart';
import 'package:iron_coach/features/workouts/presentation/exercise_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'offline exercise catalog supports Arabic and English names and search',
    () {
      for (final exercise in GuestCatalogData.exerciseDetails) {
        expect(exercise.nameAr, isNotEmpty);
        expect(exercise.hasLocalizedInstructions(true), isTrue);
      }

      final arabic = GuestCatalogData.searchExercises(q: 'سكوات');
      final english = GuestCatalogData.searchExercises(q: 'Barbell Squat');
      expect(arabic.single.id, english.single.id);
      expect(arabic.single.localizedName(true), 'سكوات بالبار');
      expect(arabic.single.localizedName(false), 'Barbell Squat');
    },
  );

  test('workout name cache retains both names across older payloads', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(exerciseNameCacheProvider.notifier);
    notifier.seedExercises(const [
      Exercise(
        id: 1,
        name: 'Plank',
        nameAr: 'بلانك',
        muscleGroup: 'abdominals',
      ),
    ]);
    notifier.seedExercises(const [
      Exercise(id: 1, name: 'Plank', muscleGroup: 'abdominals'),
    ]);
    final names = container.read(exerciseNameCacheProvider)[1]!;
    expect(names.localizedName(true), 'بلانك');
    expect(names.localizedName(false), 'Plank');
  });

  testWidgets('exercise detail renders Arabic RTL and English fallback LTR', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    const step = 'حافظ على جسمك مستقيمًا.';
    const arabicName = 'بلانك على الساعدين';
    const englishName = 'Plank';
    const englishStep = 'Keep your body straight.';
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        favoriteExerciseIdsProvider.overrideWithValue(<int>{}),
        exerciseProgressProvider(1).overrideWith((ref) async => []),
        exerciseDetailProvider(1).overrideWith(
          (ref) async => ExerciseDetail.fromJson({
            'id': 1,
            'name': englishName,
            'name_ar': arabicName,
            'muscle_group': 'abdominals',
            'instructions': [englishStep],
            'instructions_ar': [step],
          }),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('ar'),
          supportedLocales: [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: ExerciseDetailScreen(exerciseId: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final text in [arabicName, step]) {
      final match = find.text(text);
      expect(match, findsOneWidget);
      expect(Directionality.of(tester.element(match)), TextDirection.rtl);
    }

    await container.read(localeProvider.notifier).setLocale(const Locale('en'));
    await tester.pumpAndSettle();
    for (final text in [englishName, englishStep]) {
      final match = find.text(text);
      expect(match, findsOneWidget);
      expect(Directionality.of(tester.element(match)), TextDirection.ltr);
    }
    const legacy = ExerciseDetail(
      id: 1,
      name: englishName,
      muscleGroup: 'abdominals',
    );
    expect(legacy.localizedName(true), englishName);
    expect(legacy.hasLocalizedInstructions(true), isFalse);
  });
}
