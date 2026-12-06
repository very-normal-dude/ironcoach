import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:iron_coach/core/config/api_config.dart';
import 'package:iron_coach/core/l10n/locale_provider.dart';
import 'package:iron_coach/core/network/api_client.dart';
import 'package:iron_coach/core/network/token_storage.dart';
import 'package:iron_coach/core/theme/app_colors.dart';
import 'package:iron_coach/core/theme/app_theme.dart';
import 'package:iron_coach/core/widgets/iron_button.dart';
import 'package:iron_coach/core/widgets/iron_card.dart';
import 'package:iron_coach/core/widgets/iron_coach_robot_icon.dart';
import 'package:iron_coach/core/widgets/iron_logo.dart';
import 'package:iron_coach/core/widgets/iron_profile_avatar.dart';
import 'package:iron_coach/data/models/ai_coach.dart';
import 'package:iron_coach/data/repositories/local_chat_history_repository.dart';
import 'package:iron_coach/features/coach/presentation/coach_screen.dart';
import 'package:iron_coach/features/home/presentation/home_screen.dart';
import 'package:iron_coach/features/profile/application/profile_avatar_provider.dart';
import 'package:iron_coach/main.dart';

import 'support/pump_app.dart';

/// Valid 1x1 PNG bytes for testing `Image.memory` without asset mocks.
final Uint8List _kSamplePngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNoaGgAAAMEAYFL09IQAAAAAElFTkSuQmCC',
);

// The codec and repaint-boundary capture complete on the engine's event loop.
Future<void> _waitForImageWork(WidgetTester tester, Finder ready) async {
  final elapsed = Stopwatch()..start();
  while (ready.evaluate().isEmpty && elapsed.elapsed < const Duration(seconds: 3)) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(ready, findsWidgets);
}

class _FakeAvatarImagePicker implements AvatarImagePicker {
  _FakeAvatarImagePicker(this.bytesToReturn);

  Uint8List? bytesToReturn;

  @override
  Future<Uint8List?> pickImageBytes() async => bytesToReturn;
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
}

ResponseBody _json(Object? body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

Map<String, dynamic> _authUserJson() => <String, dynamic>{
      'id': 1,
      'email': 'athlete@ironcoach.app',
      'weight_kg': 82.0,
      'height_cm': 180.0,
      'age': 26,
      'goal': 'build_muscle',
    };

Map<String, dynamic> _emptyDayMealsJson() => <String, dynamic>{
      'date': '2026-12-02',
      'totals': <String, dynamic>{
        'calories': 0.0,
        'protein_g': 0.0,
        'carbs_g': 0.0,
        'fat_g': 0.0,
      },
      'entries': <dynamic>[],
    };

List<Map<String, dynamic>> _sampleFoods() => <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 1,
        'name': 'Chicken breast, cooked',
        'name_ar': 'صدر دجاج مطبوخ',
        'calories': 165.0,
        'protein_g': 31.0,
        'carbs_g': 0.0,
        'fat_g': 3.6,
        'source': 'usda_foundation',
      },
      <String, dynamic>{
        'id': 2,
        'name': 'Oats, rolled',
        'name_ar': 'شوفان',
        'calories': 389.0,
        'protein_g': 16.9,
        'carbs_g': 66.3,
        'fat_g': 6.9,
        'source': 'usda_sr_legacy',
      },
      <String, dynamic>{
        'id': 3,
        'name': 'Homemade Protein Bowl',
        'name_ar': 'وعاء بروتين منزلي',
        'calories': 420.0,
        'protein_g': 38.0,
        'carbs_g': 42.0,
        'fat_g': 11.0,
        'source': 'user',
      },
    ];

Future<void> _pumpApp(
  WidgetTester tester, {
  required SharedPreferences prefs,
  required _FakeAdapter adapter,
  String token = 'tok_phase7a',
  AvatarImagePicker? imagePicker,
}) async {
  final storage = InMemoryTokenStorage(token);
  final dio = Dio(BaseOptions(baseUrl: 'http://127.0.0.1:8000'));
  dio.httpClientAdapter = adapter;
  final client = ApiClient(tokenStorage: storage, dio: dio);

  // Model an app restart by tearing down the previous router first.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        tokenStorageProvider.overrideWithValue(storage),
        apiClientProvider.overrideWithValue(client),
        if (imagePicker != null)
          avatarImagePickerProvider.overrideWithValue(imagePicker),
      ],
      child: const IronCoachApp(),
    ),
  );
  await pumpApp(tester);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  tearDown(() {
    ApiConfig.setBaseUrlOverride(null);
  });

  testWidgets(
      'Curved floating bottom nav bar, IronCoachRobotIcon, and softer radii render cleanly',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': 'en',
      'iron_coach_display_name': 'Nour',
    });
    final prefs = await SharedPreferences.getInstance();
    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpApp(tester, prefs: prefs, adapter: adapter);

    // Floating curved capsule bottom nav bar (radius 30 within 28-32px).
    final capsuleFinder = find.byKey(const ValueKey<String>('floating_nav_capsule'));
    expect(capsuleFinder, findsOneWidget);
    final capsule = tester.widget<Container>(capsuleFinder);
    final decoration = capsule.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(30));
    expect(decoration.boxShadow, isNotEmpty);
    expect(decoration.border, isNotNull);

    // Scroll HomeScreen to bring the AI Coach quick-action card into view.
    await tester.scrollUntilVisible(
      find.text('Smart advice & coach chat'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(HomeScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await pumpApp(tester);

    // IronCoachRobotIcon is used in both the bottom nav bar and Home AI Coach card.
    expect(
      find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byType(IronCoachRobotIcon),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: capsuleFinder,
        matching: find.byType(IronCoachRobotIcon),
      ),
      findsOneWidget,
    );

    // Navigate to AI Coach tab and verify robot icon in Coach header.
    await tester.tap(find.text('AI Coach').last);
    await pumpApp(tester);
    expect(
      find.descendant(
        of: find.byType(CoachScreen),
        matching: find.byType(IronCoachRobotIcon),
      ),
      findsWidgets,
    );

    // Global softer radii (20-26px) on theme & core primitives.
    final theme = AppTheme.darkTheme;
    final cardShape = theme.cardTheme.shape! as RoundedRectangleBorder;
    expect(
      (cardShape.borderRadius as BorderRadius).topLeft.x,
      inInclusiveRange(20.0, 26.0),
    );
    const defaultCard = IronCard(child: SizedBox.shrink());
    expect(defaultCard.borderRadius, inInclusiveRange(20.0, 26.0));
    expect(
      IronButton(label: 'Go', onPressed: () {}).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets(
      'Profile avatar upload persists base64 in shared_preferences, displays on Home, and supports removal',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': 'en',
      'iron_coach_display_name': 'Nour',
    });
    final prefs = await SharedPreferences.getInstance();
    final fakePicker = _FakeAvatarImagePicker(_kSamplePngBytes);
    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpApp(
      tester,
      prefs: prefs,
      adapter: adapter,
      imagePicker: fakePicker,
    );

    // Unset avatar falls back cleanly to profile icon inside Home header avatar.
    expect(
      find.descendant(
        of: find.byType(IronProfileAvatar),
        matching: find.byIcon(Icons.person_outline_rounded),
      ),
      findsOneWidget,
    );

    // Open Profile and upload photo.
    await tester.tap(find.byTooltip('Profile'));
    await pumpApp(tester);

    expect(find.text('Add Photo'), findsOneWidget);
    await tester.tap(find.text('Add Photo'));
    await tester.pump();
    expect(find.text('Frame Profile Photo'), findsOneWidget);
    final decodedPreview = find.descendant(
      of: find.byType(InteractiveViewer),
      matching: find.byWidgetPredicate((widget) => widget is RawImage && widget.image != null),
    );
    await _waitForImageWork(tester, decodedPreview);
    await tester.tap(find.text('Confirm'));
    await _waitForImageWork(tester, find.text('Profile photo updated').hitTestable());
    await pumpApp(tester);

    expect(find.text('Profile photo updated').hitTestable(), findsWidgets);
    expect(find.text('Change Photo'), findsOneWidget);
    expect(find.text('Remove Photo'), findsOneWidget);
    final saved = prefs.getString(ProfileAvatarNotifier.avatarPrefsKey);
    expect(saved, isNotNull);
    final dimensions = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(base64Decode(saved!));
      final frame = await codec.getNextFrame();
      final size = Size(frame.image.width.toDouble(), frame.image.height.toDouble());
      frame.image.dispose();
      codec.dispose();
      return size;
    });
    expect(dimensions, const Size(330, 330));

    // Return to Home -> circular avatar shows Image.memory inside #C7FF35 ring.
    await tester.pageBack();
    await pumpApp(tester);
    expect(
      find.descendant(
        of: find.descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(IronProfileAvatar),
        ),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );

    // Rebuild app with persisted SharedPreferences -> avatar still displays on Home.
    await _pumpApp(
      tester,
      prefs: prefs,
      adapter: adapter,
      imagePicker: fakePicker,
    );
    expect(
      find.descendant(
        of: find.descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(IronProfileAvatar),
        ),
        matching: find.byType(Image),
      ),
      findsOneWidget,
    );

    // Remove photo from Profile -> falls back cleanly on Home.
    await tester.tap(find.byTooltip('Profile'));
    await pumpApp(tester);
    await tester.tap(find.text('Remove Photo'));
    await pumpApp(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpApp(tester);
    expect(prefs.getString(ProfileAvatarNotifier.avatarPrefsKey), isNull);

    await tester.pageBack();
    await pumpApp(tester);
    expect(
      find.descendant(
        of: find.byType(IronProfileAvatar),
        matching: find.byIcon(Icons.person_outline_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
      'Welcome screen renders IronLogo centerpiece and 3 highlight pills in AR and EN',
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
    await pumpApp(tester);

    expect(find.byType(IronLogo), findsOneWidget);
    expect(find.text('+876 تمرين'), findsOneWidget);
    expect(find.text('8,061 غذاء'), findsOneWidget);
    expect(find.text('مدرب ذكي و1RM'), findsOneWidget);

    // Toggle to English
    await tester.tap(find.text('AR'));
    await pumpApp(tester);

    expect(find.byType(IronLogo), findsOneWidget);
    expect(find.text('876+ Exercises'), findsOneWidget);
    expect(find.text('8,061 Foods'), findsOneWidget);
    expect(find.text('AI Coach & 1RM'), findsOneWidget);
  });

  testWidgets(
      'Nutrition food cards hide USDA badges, keep user badge, and fix active filter chip contrast',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': 'en',
      'iron_coach_display_name': 'Nour',
    });
    final prefs = await SharedPreferences.getInstance();
    final foods = _sampleFoods();

    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/stats/nutrition') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/foods') return _json(foods);
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpApp(tester, prefs: prefs, adapter: adapter);

    await tester.tap(find.text('Nutrition').last);
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Browse Foods'));
    await pumpApp(tester);

    // Food cards render items, hide USDA badges, and keep user custom food badge.
    expect(find.text('Chicken breast, cooked'), findsOneWidget);
    expect(find.text('Oats, rolled'), findsOneWidget);
    expect(find.text('Homemade Protein Bowl'), findsOneWidget);
    expect(find.text('USDA Foundation'), findsNothing);
    expect(find.text('USDA SR Legacy'), findsNothing);
    expect(find.text('My Food'), findsOneWidget);

    // Active filter chip "Frequent & All" uses crisp dark #080A07 on #C7FF35.
    final activeChipText = tester.widget<Text>(find.text('Frequent & All'));
    expect(activeChipText.style?.color, AppColors.nearBlack);

    final activeChipFinder = find
        .ancestor(
          of: find.text('Frequent & All'),
          matching: find.byType(AnimatedContainer),
        )
        .first;
    final activeChipContainer = tester.widget<AnimatedContainer>(activeChipFinder);
    final activeDecoration = activeChipContainer.decoration! as BoxDecoration;
    expect(activeDecoration.color, AppColors.kiwiLime);

    final activeChipIcon = tester.widget<Icon>(
      find.descendant(
        of: activeChipFinder,
        matching: find.byIcon(Icons.check_rounded),
      ),
    );
    expect(activeChipIcon.color, AppColors.nearBlack);
  });

  test('LocalChatHistoryRepository persists, orders, scopes, and deletes sessions', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalChatHistoryRepository(prefs: prefs);

    final firstTitle = ChatSession.titleFromFirstMessage(
      '   How should I structure my upper/lower split for strength?   ',
    );
    expect(firstTitle.length, lessThanOrEqualTo(40));
    expect(firstTitle.endsWith('…'), isTrue);

    final s1 = ChatSession(
      id: 's1',
      title: 'Protein target?',
      updatedAt: DateTime.utc(2026, 12, 1, 10),
      turns: const [
        ChatSessionMessage(role: 'user', content: 'Protein target?'),
        ChatSessionMessage(
          role: 'assistant',
          content: 'Aim for 160g daily.',
          isMock: true,
        ),
      ],
    );
    final s2 = ChatSession(
      id: 's2',
      title: 'Squat progression',
      updatedAt: DateTime.utc(2026, 12, 2, 12),
      turns: const [
        ChatSessionMessage(role: 'user', content: 'Squat progression'),
      ],
    );

    await repo.saveSession(s1, userScope: '1');
    await repo.saveSession(s2, userScope: '1');

    final listed = await repo.listSessions(userScope: '1');
    expect(listed.map((s) => s.id).toList(), <String>['s2', 's1']);
    expect(await repo.listSessions(userScope: '2'), isEmpty);

    await repo.setActiveSessionId('s1', userScope: '1');
    expect(await repo.getActiveSessionId(userScope: '1'), 's1');

    await repo.deleteSession('s1', userScope: '1');
    final afterDelete = await repo.listSessions(userScope: '1');
    expect(afterDelete.map((s) => s.id).toList(), <String>['s2']);
    expect(await repo.getActiveSessionId(userScope: '1'), '');
  });

  testWidgets(
      'AI Coach supports New Chat, Chat History switching, continuing, and deletion in EN and AR',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'iron_coach_locale': 'en',
      'iron_coach_display_name': 'Nour',
    });
    final prefs = await SharedPreferences.getInstance();

    final adapter = _FakeAdapter((options) async {
      if (options.path == '/auth/me') return _json(_authUserJson());
      if (options.path == '/meals') return _json(_emptyDayMealsJson());
      if (options.path == '/stats/activity') return _json(<dynamic>[]);
      if (options.path == '/workouts') return _json(<dynamic>[]);
      if (options.path == '/chat' && options.method == 'POST') {
        final msg = (options.data as Map<String, dynamic>)['message'] as String;
        return _json(<String, dynamic>{
          'reply': 'Reply to: $msg',
          'is_mock': false,
        });
      }
      return _json(<String, dynamic>{'detail': 'Not found'}, statusCode: 404);
    });

    await _pumpApp(tester, prefs: prefs, adapter: adapter);

    await tester.tap(find.text('AI Coach').last);
    await pumpApp(tester);
    await tester.tap(find.text('Chat'));
    await pumpApp(tester);

    // Send first message -> creates session 1.
    await tester.enterText(
      find.byType(TextField).first,
      'How much protein daily?',
    );
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Send'));
    await pumpApp(tester);
    expect(find.text('Reply to: How much protein daily?'), findsOneWidget);

    // Tap New Chat -> clears active thread while keeping session 1 saved.
    await tester.tap(find.text('New Chat'));
    await pumpApp(tester);
    expect(find.text('Ask Your AI Coach'), findsOneWidget);

    // Send message in session 2.
    await tester.enterText(find.byType(TextField).first, 'Best leg split?');
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Send'));
    await pumpApp(tester);
    expect(find.text('Reply to: Best leg split?'), findsOneWidget);

    // Open Chat History bottom sheet -> both sessions visible.
    await tester.tap(find.text('Chat History'));
    await pumpApp(tester);
    expect(find.text('How much protein daily?'), findsWidgets);
    expect(find.text('Best leg split?'), findsWidgets);
    expect(find.text('Active'), findsOneWidget);

    // Switch to session 1 and continue it.
    await tester.tap(find.text('How much protein daily?').last);
    await pumpApp(tester);
    expect(find.text('Reply to: How much protein daily?'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'And carbs?');
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Send'));
    await pumpApp(tester);
    expect(find.text('Reply to: And carbs?'), findsOneWidget);

    // Open Chat History and delete session 2 ("Best leg split?").
    await tester.tap(find.text('Chat History'));
    await pumpApp(tester);
    final deleteButtons = find.byTooltip('Delete conversation');
    expect(deleteButtons, findsNWidgets(2));
    // Session 1 was just updated so it's first; session 2 is second.
    await tester.tap(deleteButtons.at(1));
    await pumpApp(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await pumpApp(tester);
    expect(find.text('Best leg split?'), findsNothing);
    expect(find.text('How much protein daily?'), findsWidgets);

    // Close sheet and verify Arabic labels when running in AR locale.
    await tester.tapAt(const Offset(10, 10));
    await pumpApp(tester);

    await prefs.setString('iron_coach_locale', 'ar');
    await _pumpApp(tester, prefs: prefs, adapter: adapter);
    await tester.tap(find.text('المدرب الذكي').last);
    await pumpApp(tester);
    await tester.tap(find.text('المحادثة'));
    await pumpApp(tester);

    expect(find.text('محادثة جديدة'), findsOneWidget);
    expect(find.text('سجل المحادثات'), findsOneWidget);
    expect(find.text('Reply to: And carbs?'), findsOneWidget);

    await tester.tap(find.text('سجل المحادثات'));
    await pumpApp(tester);
    expect(find.text('الحالية'), findsOneWidget);
    expect(find.text('How much protein daily?'), findsWidgets);
  });
}
