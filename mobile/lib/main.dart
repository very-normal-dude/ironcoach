import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/api_base_url_provider.dart';
import 'core/config/api_config.dart';
import 'core/l10n/locale_provider.dart';
import 'core/router/app_router.dart';
import 'core/services/sound_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/launch_intro.dart';
import 'data/repositories/local_settings_repository.dart';
import 'features/home/presentation/home_walkthrough_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  ApiConfig.setBaseUrlOverride(prefs.getString(ApiBaseUrlNotifier.storageKey));
  final initialSettings = LocalSettingsRepository(prefs: prefs).loadSync();
  SoundService.instance.initFromPrefs(prefs);
  if (initialSettings != null) {
    SoundService.instance.syncEnabled(
      initialSettings.soundEffectsEnabled,
      typing: initialSettings.typingSoundEnabled,
    );
  }
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const IronCoachApp(showIntro: true),
    ),
  );
}

class IronCoachApp extends ConsumerWidget {
  const IronCoachApp({super.key, this.showIntro = false});
  final bool showIntro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'IRON COACH',
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: ThemeMode.dark,
      theme: AppTheme.darkTheme,
      darkTheme: AppTheme.darkTheme,
      routerConfig: router,
      builder: (context, child) {
        return Stack(
          children: [
            ?child,
            const AppWalkthroughOverlay(),
            if (showIntro) const LaunchIntro(),
          ],
        );
      },
    );
  }
}
