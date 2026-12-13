import 'package:flutter/material.dart';

import 'app_shell.dart';
import 'app_theme.dart';
import 'brand.dart';
import 'onboardingScreen/onboarding_screen.dart';
import 'sathi.dart';

ThemeData oliveTheme(Brightness brightness, {bool useGoogleFonts = true}) =>
    buildOliveTheme(brightness, useGoogleFonts: useGoogleFonts);

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: appearance,
        builder: (context, mode, _) => MaterialApp(
          title: appName,
          debugShowCheckedModeBanner: false,
          theme: oliveTheme(Brightness.light),
          darkTheme: oliveTheme(Brightness.dark),
          themeMode: mode,
          home: store.profile['Setup complete'] == true
              ? const OliveAppShell()
              : const OnboardingScreen(),
        ),
      );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await restoreAppearance();
  await store.load();
  if (store.profile['Setup complete'] == true) store.refresh();
  runApp(const MyApp());
}
