import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/i18n.dart';
import 'core/settings.dart';
import 'core/theme.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(SarfApp(settings: await AppSettings.load()));
}

class SarfApp extends StatelessWidget {
  const SarfApp({super.key, required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (_, __) => MaterialApp(
      title: 'Sarf AI',
      debugShowCheckedModeBanner: false,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      locale: Locale(settings.language),
      supportedLocales: const [Locale('uz'), Locale('ru'), Locale('en')],
      localizationsDelegates: const [I18nDelegate(), ...GlobalMaterialLocalizations.delegates],
      home: settings.onboardingSeen ? HomeScreen(settings: settings) : WelcomeScreen(settings: settings),
    ),
  );
}
