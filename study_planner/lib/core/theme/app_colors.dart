import 'package:flutter/material.dart';

class SoftColors extends ThemeExtension<SoftColors> {
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color lightShadow;
  final Color darkShadow;
  final Color primary;
  final Color secondary;
  final Color accentAmber;
  final Color accentRose;
  final Color textPrimary;
  final Color textMuted;
  final Color glassTint;
  final Color borderSubtle;

  const SoftColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.lightShadow,
    required this.darkShadow,
    required this.primary,
    required this.secondary,
    required this.accentAmber,
    required this.accentRose,
    required this.textPrimary,
    required this.textMuted,
    required this.glassTint,
    required this.borderSubtle,
  });

  static const light = SoftColors(
    background: Color(0xFFEFF3FA),
    surface: Color(0xFFF4F7FC),
    surfaceAlt: Color(0xFFE6ECF7),
    lightShadow: Color(0xFFFFFFFF),
    darkShadow: Color(0xFFCCD4E3),
    primary: Color(0xFF4F46E5),
    secondary: Color(0xFF0D9488),
    accentAmber: Color(0xFFF59E0B),
    accentRose: Color(0xFFE11D48),
    textPrimary: Color(0xFF182032),
    textMuted: Color(0xFF64748B),
    glassTint: Color(0xB3FFFFFF),
    borderSubtle: Color(0x80FFFFFF),
  );

  static const dark = SoftColors(
    background: Color(0xFF151821),
    surface: Color(0xFF1D2230),
    surfaceAlt: Color(0xFF252B3B),
    lightShadow: Color(0xFF282F42),
    darkShadow: Color(0xFF0B0D13),
    primary: Color(0xFF818CF8),
    secondary: Color(0xFF2DD4BF),
    accentAmber: Color(0xFFFBBF24),
    accentRose: Color(0xFFFB7185),
    textPrimary: Color(0xFFF1F5F9),
    textMuted: Color(0xFF94A3B8),
    glassTint: Color(0x991E2433),
    borderSubtle: Color(0x33FFFFFF),
  );

  List<BoxShadow> raisedShadows({double blur = 16, double offset = 6}) => [
        BoxShadow(
          color: lightShadow,
          offset: Offset(-offset, -offset),
          blurRadius: blur,
        ),
        BoxShadow(
          color: darkShadow,
          offset: Offset(offset, offset),
          blurRadius: blur,
        ),
      ];

  List<BoxShadow> pressedShadows() => [
        BoxShadow(
          color: darkShadow.withValues(alpha: 0.65),
          offset: const Offset(2, 2),
          blurRadius: 6,
        ),
        BoxShadow(
          color: lightShadow.withValues(alpha: 0.7),
          offset: const Offset(-2, -2),
          blurRadius: 6,
        ),
      ];

  @override
  SoftColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? lightShadow,
    Color? darkShadow,
    Color? primary,
    Color? secondary,
    Color? accentAmber,
    Color? accentRose,
    Color? textPrimary,
    Color? textMuted,
    Color? glassTint,
    Color? borderSubtle,
  }) {
    return SoftColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      lightShadow: lightShadow ?? this.lightShadow,
      darkShadow: darkShadow ?? this.darkShadow,
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      accentAmber: accentAmber ?? this.accentAmber,
      accentRose: accentRose ?? this.accentRose,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      glassTint: glassTint ?? this.glassTint,
      borderSubtle: borderSubtle ?? this.borderSubtle,
    );
  }

  @override
  SoftColors lerp(SoftColors? other, double t) {
    if (other is! SoftColors) return this;
    return SoftColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      lightShadow: Color.lerp(lightShadow, other.lightShadow, t)!,
      darkShadow: Color.lerp(darkShadow, other.darkShadow, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      accentAmber: Color.lerp(accentAmber, other.accentAmber, t)!,
      accentRose: Color.lerp(accentRose, other.accentRose, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      glassTint: Color.lerp(glassTint, other.glassTint, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
    );
  }
}

extension SoftContextExt on BuildContext {
  SoftColors get soft => Theme.of(this).extension<SoftColors>() ?? SoftColors.light;
}
