import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'l10n/generated/app_localizations.dart';
import 'state/app_providers.dart';
import 'state/locale_provider.dart';
import 'ui/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preferences are read once here so every provider below can access settings
  // synchronously instead of rebuilding on an async gate.
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const SolarNexusApp(),
    ),
  );
}

class SolarNexusApp extends ConsumerWidget {
  const SolarNexusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A null locale means "follow the device", so a Tamil phone opens in Tamil.
    final locale = ref.watch(localeProvider);

    return MaterialApp(
      title: 'SolarNexus',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AppShell(),
    );
  }
}
