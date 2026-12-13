import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

const oliveSeed = Color(0xFF557A12);
const oliveAccent = Color(0xFFBCEB57);

ThemeData buildOliveTheme(Brightness brightness, {bool useGoogleFonts = true}) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: oliveSeed,
    brightness: brightness,
    primary: dark ? const Color(0xFFB9DE72) : const Color(0xFF456800),
    secondary: dark ? const Color(0xFFC1CBAC) : const Color(0xFF59624A),
    surface: dark ? const Color(0xFF11150F) : const Color(0xFFF9FAF4),
  );
  final base = ThemeData(brightness: brightness, useMaterial3: true, colorScheme: scheme);
  final type = useGoogleFonts
      ? GoogleFonts.manropeTextTheme(base.textTheme)
      : base.textTheme;
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    canvasColor: scheme.surface,
    textTheme: type.copyWith(
      displayLarge: type.displayLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -2.6, height: .96),
      displayMedium: type.displayMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.8, height: 1),
      headlineLarge: type.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.9),
      headlineMedium: type.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.6),
      titleLarge: type.titleLarge?.copyWith(fontWeight: FontWeight.w750, letterSpacing: -.25),
      titleMedium: type.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      labelLarge: type.labelLarge?.copyWith(fontWeight: FontWeight.w750),
      bodyLarge: type.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: type.bodyMedium?.copyWith(height: 1.42),
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      titleTextStyle: type.titleLarge?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w800),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => type.labelMedium?.copyWith(
        color: states.contains(WidgetState.selected) ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w650,
      )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
        color: states.contains(WidgetState.selected) ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        size: 24,
      )),
    ),
    navigationRailTheme: NavigationRailThemeData(
      elevation: 0,
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.primaryContainer,
      selectedIconTheme: IconThemeData(color: scheme.onPrimaryContainer),
      selectedLabelTextStyle: type.labelLarge?.copyWith(color: scheme.onPrimaryContainer),
      unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      unselectedLabelTextStyle: type.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .65)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(
      minimumSize: const Size(64, 54),
      elevation: 0,
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      disabledBackgroundColor: scheme.onSurface.withValues(alpha: .12),
      disabledForegroundColor: scheme.onSurface.withValues(alpha: .38),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: type.labelLarge?.copyWith(fontWeight: FontWeight.w800),
    )),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      minimumSize: const Size(64, 54),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: type.labelLarge?.copyWith(fontWeight: FontWeight.w800),
    )),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
      minimumSize: const Size(64, 52),
      foregroundColor: scheme.onSurface,
      side: BorderSide(color: scheme.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: type.labelLarge?.copyWith(fontWeight: FontWeight.w750),
    )),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      foregroundColor: scheme.primary,
      textStyle: type.labelLarge?.copyWith(fontWeight: FontWeight.w750),
    )),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      shape: const CircleBorder(),
    )),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: dark ? .55 : .7),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide(color: scheme.outlineVariant.withValues(alpha: .7))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide(color: scheme.primary, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide(color: scheme.error)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
      labelStyle: type.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      hintStyle: type.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.outlineVariant),
      backgroundColor: scheme.surfaceContainer,
      selectedColor: scheme.secondaryContainer,
      labelStyle: type.labelMedium?.copyWith(fontWeight: FontWeight.w700),
      secondaryLabelStyle: type.labelMedium?.copyWith(color: scheme.onSecondaryContainer, fontWeight: FontWeight.w800),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: type.bodyMedium?.copyWith(color: scheme.onInverseSurface),
      shape: rounded,
      insetPadding: const EdgeInsets.all(16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      modalBackgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      showDragHandle: true,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: .65), thickness: 1),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    splashFactory: InkSparkle.splashFactory,
  );
}
