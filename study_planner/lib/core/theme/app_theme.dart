import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData light({bool useGoogleFonts = true}) => _buildTheme(
        brightness: Brightness.light,
        soft: SoftColors.light,
        useGoogleFonts: useGoogleFonts,
      );

  static ThemeData dark({bool useGoogleFonts = true}) => _buildTheme(
        brightness: Brightness.dark,
        soft: SoftColors.dark,
        useGoogleFonts: useGoogleFonts,
      );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required SoftColors soft,
    required bool useGoogleFonts,
  }) {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: soft.primary,
      brightness: brightness,
      primary: soft.primary,
      secondary: soft.secondary,
      surface: soft.surface,
    );

    final baseTextTheme = ThemeData(brightness: brightness, useMaterial3: true).textTheme;
    final poppinsTextTheme = useGoogleFonts
        ? GoogleFonts.poppinsTextTheme(baseTextTheme).apply(
            bodyColor: soft.textPrimary,
            displayColor: soft.textPrimary,
          )
        : baseTextTheme.apply(
            bodyColor: soft.textPrimary,
            displayColor: soft.textPrimary,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: baseScheme,
      scaffoldBackgroundColor: soft.background,
      textTheme: poppinsTextTheme.copyWith(
        headlineMedium: poppinsTextTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4),
        headlineSmall: poppinsTextTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
        titleLarge: poppinsTextTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: poppinsTextTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: soft.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: soft.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: soft.surfaceAlt,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: soft.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: soft.primary, width: 1.6),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      extensions: [soft],
    );
  }
}
