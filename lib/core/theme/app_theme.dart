import 'package:flutter/material.dart';

import '../settings/app_settings.dart';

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

/// Темы оформления: спокойный цветной режим (color) и строгий монохром E-Ink (Square Chess).
abstract final class AppTheme {
  // E-Ink строгая палитра
  static const Color eInkBackground = Color(0xFFFFFFFF);
  static const Color eInkForeground = Color(0xFF000000);
  static const Color eInkDarkSquare = Color(0xFFD0D0D0);
  static const Color eInkMidGray = Color(0xFFEAEAEA);

  // Цветной тактильный режим (плоский, без градиентов и неона)
  static const Color standardPrimary = Color(0xFF2B5B4E);
  static const Color standardBackground = Color(0xFFF4F3EF);
  static const Color standardSurface = Color(0xFFFFFFFF);
  static const Color standardBorder = Color(0xFFD2CEC4);

  // Эталонные игровые палитры
  static const Color lichessLight = Color(0xFFF0D9B5);
  static const Color lichessDark = Color(0xFFB58863);
  static const Color lichessLastMove = Color(0x99CDD26A);
  static const Color lichessMoveDot = Color(0x994D6E2E);

  static const Color battleshipPaper = Color(0xFFF8F9FA);
  static const Color battleshipGridLine = Color(0xFFD0E0F0);
  static const Color battleshipShipStroke = Color(0xFF1565C0);
  static const Color battleshipShipFill = Color(0xFFBBDEFB);
  static const Color battleshipHitRed = Color(0xFFD32F2F);

  static const Color cardTableGreen = Color(0xFF2E6B47);
  static const Color pokerTableGreen = Color(0xFF1F5C3E);

  static ThemeData build({
    AppThemeMode? themeMode,
    bool? eInkMode,
  }) {
    final isEInk = themeMode != null
        ? themeMode == AppThemeMode.eink
        : (eInkMode ?? false);
    return isEInk ? _eInk() : _color();
  }

  static ThemeData _eInk() {
    const black = eInkForeground;
    const white = eInkBackground;
    const border2px = BorderSide(color: black, width: 2);
    const radius = BorderRadius.all(Radius.circular(6));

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
          fontSize: 18,
          fontWeight: FontWeight.w800,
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
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: const RoundedRectangleBorder(
            borderRadius: radius,
            side: border2px,
          ),
          textStyle: const TextStyle(
            fontSize: 15,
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
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: const RoundedRectangleBorder(
            borderRadius: radius,
            side: border2px,
          ),
          textStyle: const TextStyle(
            fontSize: 15,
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: const RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
            fontSize: 15,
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
        labelStyle: TextStyle(color: black, fontWeight: FontWeight.w700),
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
          fontWeight: FontWeight.w700,
        ),
        elevation: 0,
        behavior: SnackBarBehavior.floating,
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: black,
        inactiveTrackColor: white,
        thumbColor: black,
        overlayColor: Colors.transparent,
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(color: black, fontWeight: FontWeight.w800),
        titleLarge: TextStyle(color: black, fontWeight: FontWeight.w800),
        titleMedium: TextStyle(color: black, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(color: black, fontWeight: FontWeight.w500),
        bodyMedium: TextStyle(color: black, fontWeight: FontWeight.w500),
      ),
    );
  }

  static ThemeData _color() {
    const radius = BorderRadius.all(Radius.circular(10));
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
        scrolledUnderElevation: 0,
        shape: Border(
          bottom: BorderSide(color: standardBorder, width: 1),
        ),
      ),
      cardTheme: const CardThemeData(
        color: standardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: standardBorder, width: 1),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: standardSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: standardBorder, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: const RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: const RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(
            fontSize: 15,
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
