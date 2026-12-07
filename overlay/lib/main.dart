import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'brand.dart';
import 'constants.dart';
import './onboardingScreen/onboarding_screen.dart';

ThemeData oliveTheme(Brightness brightness, {bool useGoogleFonts=true}) {
  final dark=brightness==Brightness.dark;
  final scheme=dark
    ? const ColorScheme.dark(primary:primaryColor,onPrimary:Colors.black,secondary:byjusColor,onSecondary:Colors.white,surface:Color(0xFF222222),onSurface:Color(0xFFF5F5F5),background:Color(0xFF121212),onBackground:Color(0xFFF5F5F5))
    : const ColorScheme.light(primary:primaryColor,onPrimary:Colors.black,secondary:byjusColor,onSecondary:Colors.white,surface:Colors.white,onSurface:Color(0xFF171717),background:Colors.white,onBackground:Color(0xFF171717));
  return ThemeData(
    brightness:brightness,
    colorScheme:scheme,
    fontFamily:useGoogleFonts?GoogleFonts.poppins().fontFamily:null,
    scaffoldBackgroundColor:scheme.background,
    cardColor:scheme.surface,
    canvasColor:scheme.surface,
    appBarTheme:AppBarTheme(backgroundColor:scheme.background,foregroundColor:scheme.onBackground,elevation:0),
    textButtonTheme:TextButtonThemeData(style:TextButton.styleFrom(primary:dark?primaryColor:const Color(0xFF384D00))),
    chipTheme:ThemeData(brightness:brightness).chipTheme.copyWith(selectedColor:primaryColor,secondarySelectedColor:primaryColor,secondaryLabelStyle:const TextStyle(color:Colors.black)),
    radioTheme:RadioThemeData(fillColor:MaterialStateProperty.resolveWith((states)=>states.contains(MaterialState.selected)?(dark?primaryColor:const Color(0xFF526600)):null)),
    dividerColor:dark?const Color(0xFF414141):const Color(0xFFE5E5E5),
  );
}
class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key:key);
  @override Widget build(BuildContext context)=>ValueListenableBuilder<ThemeMode>(
    valueListenable:appearance,
    builder:(context,mode,_)=>MaterialApp(
      title:appName,debugShowCheckedModeBanner:false,
      theme:oliveTheme(Brightness.light),darkTheme:oliveTheme(Brightness.dark),themeMode:mode,
      home:const OnboardingScreen(),
    ),
  );
}
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await restoreAppearance();
  runApp(const MyApp());
}
