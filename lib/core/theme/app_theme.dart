import 'package:flutter/material.dart';

class _InstantPageTransitionsBuilder extends PageTransitionsBuilder {
  const _InstantPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}

/// Темы оформления: обычная (для iPad / Windows) и строгая E-Ink (для Digma Pro Moon 8).
abstract final class AppTheme {
  static const Color eInkBackground = Color(0xFFFFFFFF);
  static const Color eInkForeground = Color(0xFF000000);
  static const Color eInkDarkSquare = Color(0xFFD0D0D0);
  static const Color eInkMidGray = Color(0xFFEAEAEA);

  static const Color standardPrimary = Color(0xFF1F4E5F);
  static const Color standardBackground = Color(0xFFF6F4EE);
  static const Color standardSurface = Color(0xFFFFFFFF);
  static const Color standardBorder = Color(0xFFD6D0C4);

  static ThemeData build({required bool eInkMode}) {
    return eInkMode ? _eInk() : _standard();
  }

  static ThemeData _eInk() {
    const black = eInkForeground;
    const white = eInkBackground;
    const border2px = BorderSide(color: black, width: 2);
    const radius = BorderRadius.all(Radius.circular(8));

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: white,
      canvasColor: white,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      colorScheme: const ColorScheme.light(
        primary: black,
        onPrimary: white,
        secondary: black,
        onSecondary: white,
        surface: white,
        onSurface: black,
        error: black,
        onError: white,
        outline: black,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: _InstantPageTransitionsBuilder(),
          TargetPlatform.iOS: _InstantPageTransitionsBuilder(),
          TargetPlatform.windows: _InstantPageTransitionsBuilder(),
          TargetPlatform.macOS: _InstantPageTransitionsBuilder(),
          TargetPlatform.linux: _InstantPageTransitionsBuilder(),
        },
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: white,
        foregroundColor: black,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: black, width: 2)),
        titleTextStyle: TextStyle(
          color: black,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: const CardThemeData(
        color: white,
        elevation: 0,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: border2px,
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: white,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: border2px,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: black,
        thickness: 2,
        space: 2,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: black,
          foregroundColor: white,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const RoundedRectangleBorder(
            borderRadius: radius,
            side: border2px,
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: black,
          foregroundColor: white,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const RoundedRectangleBorder(
            borderRadius: radius,
            side: border2px,
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: white,
          foregroundColor: black,
          elevation: 0,
          shadowColor: Colors.transparent,
          side: border2px,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: const RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: black,
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: white,
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: border2px,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: border2px,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: black, width: 3),
        ),
        labelStyle: TextStyle(color: black, fontWeight: FontWeight.w600),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected) ? white : black;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected) ? black : white;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(black),
        trackOutlineWidth: const WidgetStatePropertyAll(2),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: black,
        contentTextStyle: TextStyle(
          color: white,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        elevation: 0,
        behavior: SnackBarBehavior.floating,
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: black,
        inactiveTrackColor: eInkDarkSquare,
        thumbColor: black,
        overlayColor: Colors.transparent,
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          color: black,
          fontWeight: FontWeight.w800,
        ),
        titleLarge: TextStyle(
          color: black,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: TextStyle(
          color: black,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(
          color: black,
          fontWeight: FontWeight.w500,
        ),
        bodyMedium: TextStyle(
          color: black,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  static ThemeData _standard() {
    const radius = BorderRadius.all(Radius.circular(12));
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: standardBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: standardPrimary,
        surface: standardSurface,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: standardSurface,
        foregroundColor: Color(0xFF1A1F24),
        elevation: 0,
        scrolledUnderElevation: 1,
        shape: Border(
          bottom: BorderSide(color: standardBorder, width: 1),
        ),
      ),
      cardTheme: const CardThemeData(
        color: standardSurface,
        elevation: 1,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: standardBorder, width: 1),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: standardSurface,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: const RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: standardSurface,
        border: OutlineInputBorder(borderRadius: radius),
      ),
    );
  }
}
