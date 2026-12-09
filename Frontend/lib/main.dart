import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/routing/app_router.dart';
import 'core/settings/app_settings_provider.dart';
import 'core/storage/local_storage_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/constants.dart';

/// Application entry point. Initializes bindings and local storage before booting [DermaCareApp].
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (e) {
    // Allow startup to continue with the default in-memory LocalStorageService fallback.
    debugPrint('Could not initialize SharedPreferences: $e');
  }

  runApp(
    ProviderScope(
      overrides: [
        // Override the default in-memory storage only when persistent SharedPreferences succeeded.
        if (prefs != null)
          localStorageServiceProvider.overrideWithValue(
            LocalStorageService(prefs),
          ),
      ],
      child: const DermaCareApp(),
    ),
  );
}

/// Root application widget
class DermaCareApp extends ConsumerWidget {
  const DermaCareApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final darkMode = ref.watch(
      appSettingsProvider.select((settings) => settings.darkMode),
    );

    return MaterialApp.router(
      title: AppInfo.appName,
      debugShowCheckedModeBanner: false,

      // Theme configuration
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: darkMode ? ThemeMode.dark : ThemeMode.light,
      // Routing configuration
      routerConfig: router,

      // Localization (future: add support for Nepali)
      // locale: const Locale('en', 'NP'),
    );
  }
}
