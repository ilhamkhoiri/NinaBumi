import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/sleep_models.dart';

/// Palet Desain "Nocturne Serenity" untuk Ninabumi
/// Atmospheric Dark-Mode Minimalism & Luminous Glassmorphism.
class NbColors {
  // Surface & Background
  static const surface = Color(0xFF0B1227);
  static const surfaceLowest = Color(0xFF060D22);
  static const surfaceLow = Color(0xFF141B30);
  static const surfaceContainer = Color(0xFF181F34);
  static const surfaceHigh = Color(0xFF22293F);
  static const surfaceHighest = Color(0xFF2D344A);
  static const surfaceBright = Color(0xFF32384F);

  // Glassmorphism tokens
  static const glass = Color(0x73252F50); // rgba(37, 47, 80, 0.45)
  static const glassElevated = Color(0xCC252F50); // rgba(37, 47, 80, 0.80)
  static const glassBorder = Color(0x1F9CAFFF); // rgba(156, 175, 255, 0.12)
  static const glowLavender = Color(0x409CAFFF); // rgba(156, 175, 255, 0.25)
  static const glowMint = Color(0x33B5D8D2); // rgba(181, 216, 210, 0.20)

  // Brand Accents
  static const primary = Color(0xFF9CAFFF); // Lavender Aura
  static const primaryLight = Color(0xFFC2CCFF);
  static const onPrimary = Color(0xFF10172C);
  static const secondary = Color(0xFFBBC5EE);
  static const secondaryContainer = Color(0xFF3B4568);
  static const tertiary = Color(0xFFB3D6D0); // Bioluminescent Mint
  static const onTertiary = Color(0xFF153632);
  static const softPurple = Color(0xFFC6B8F5);
  static const warmCream = Color(0xFFF1E9DD);

  // Typography & Status
  static const onSurface = Color(0xFFDBE1FF);
  static const onSurfaceVariant = Color(0xFFC5C5D2);
  static const outline = Color(0xFF8F909C);
  static const outlineVariant = Color(0xFF454651);
  static const statusFair = Color(0xFFE8B86D); // Warm Amber
  static const statusAttention = Color(0xFFE57373); // Soft Coral

  // Backward-compatible aliases
  static const night = surface;
  static const nightSoft = surfaceLow;
  static const card = surfaceContainer;
  static const forest = tertiary;
  static const forestDeep = Color(0xFF2B4B47);
  static const moon = warmCream;
  static const clay = statusFair;
  static const sky = primary;
  static const text = onSurface;
  static const textDim = onSurfaceVariant;

  static Color stage(SleepStage s) => switch (s) {
        SleepStage.awake => statusFair,
        SleepStage.rem => tertiary,
        SleepStage.light => primary,
        SleepStage.deep => const Color(0xFF5C6FC8),
      };

  static Color score(int score) {
    if (score >= 85) return tertiary;
    if (score >= 70) return primary;
    if (score >= 50) return statusFair;
    return statusAttention;
  }
}

class NbTheme {
  /// Diaktifkan saat Widget Testing agar tidak memicu unduhan HTTP font.
  static bool useSystemFontsForTesting = false;

  /// Helper tipografi judul Plus Jakarta Sans yang aman pada saat runtime maupun Widget Test.
  static TextStyle heading({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    double? letterSpacing,
  }) {
    if (useSystemFontsForTesting) {
      return TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static ThemeData dark() {
    final baseText = useSystemFontsForTesting
        ? ThemeData.dark().textTheme
        : GoogleFonts.interTextTheme(ThemeData.dark().textTheme);
    final headingFont = useSystemFontsForTesting
        ? const TextStyle()
        : GoogleFonts.plusJakartaSans();

    final textTheme = baseText.copyWith(
      displayLarge: headingFont.copyWith(
          fontSize: 48,
          fontWeight: FontWeight.w800,
          color: NbColors.onSurface,
          letterSpacing: -1.2),
      displayMedium: headingFont.copyWith(
          fontSize: 36,
          fontWeight: FontWeight.w700,
          color: NbColors.onSurface,
          letterSpacing: -0.7),
      headlineLarge: headingFont.copyWith(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: NbColors.onSurface,
          letterSpacing: -0.6),
      headlineMedium: headingFont.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: NbColors.onSurface,
          letterSpacing: -0.4),
      headlineSmall: headingFont.copyWith(
          fontSize: 20, fontWeight: FontWeight.w600, color: NbColors.onSurface),
      titleLarge: headingFont.copyWith(
          fontSize: 18, fontWeight: FontWeight.w600, color: NbColors.onSurface),
      titleMedium: headingFont.copyWith(
          fontSize: 15, fontWeight: FontWeight.w600, color: NbColors.onSurface),
      titleSmall: headingFont.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: NbColors.onSurfaceVariant),
      bodyLarge: baseText.bodyLarge?.copyWith(
          fontSize: 16, color: NbColors.onSurface, height: 1.5),
      bodyMedium: baseText.bodyMedium?.copyWith(
          fontSize: 14, color: NbColors.onSurface, height: 1.45),
      bodySmall: baseText.bodySmall?.copyWith(
          fontSize: 12, color: NbColors.onSurfaceVariant, height: 1.4),
      labelLarge: headingFont.copyWith(
          fontSize: 15, fontWeight: FontWeight.w600, color: NbColors.onPrimary),
      labelMedium: headingFont.copyWith(
          fontSize: 13, fontWeight: FontWeight.w500, color: NbColors.onSurface),
      labelSmall: headingFont.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: NbColors.onSurfaceVariant),
    );

    final scheme = const ColorScheme.dark(
      primary: NbColors.primary,
      onPrimary: NbColors.onPrimary,
      primaryContainer: NbColors.primaryLight,
      secondary: NbColors.secondary,
      onSecondary: Color(0xFF252F50),
      secondaryContainer: NbColors.secondaryContainer,
      tertiary: NbColors.tertiary,
      onTertiary: NbColors.onTertiary,
      surface: NbColors.surface,
      onSurface: NbColors.onSurface,
      onSurfaceVariant: NbColors.onSurfaceVariant,
      outline: NbColors.outline,
      outlineVariant: NbColors.outlineVariant,
      error: NbColors.statusAttention,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: NbColors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: NbColors.onSurface,
        titleTextStyle: headingFont.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: NbColors.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: NbColors.surfaceContainer.withValues(alpha: 0.72),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: NbColors.glassBorder, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: NbColors.surfaceLowest.withValues(alpha: 0.94),
        indicatorColor: NbColors.primary.withValues(alpha: 0.18),
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return headingFont.copyWith(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? NbColors.primary : NbColors.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? NbColors.primary : NbColors.onSurfaceVariant,
            size: 23,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: NbColors.primary,
          foregroundColor: NbColors.onPrimary,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: headingFont.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: NbColors.primary,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          side: BorderSide(color: NbColors.primary.withValues(alpha: 0.35)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: headingFont.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NbColors.surfaceLow.withValues(alpha: 0.85),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle:
            TextStyle(color: NbColors.onSurfaceVariant.withValues(alpha: 0.5)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: NbColors.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: NbColors.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: NbColors.primary, width: 1.4),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? Colors.white
                : NbColors.onSurfaceVariant),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? NbColors.primary
                : NbColors.surfaceHighest),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: NbColors.primary,
        inactiveTrackColor: NbColors.surfaceHighest,
        thumbColor: NbColors.warmCream,
        overlayColor: NbColors.primary.withValues(alpha: 0.2),
        trackHeight: 6,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: NbColors.surfaceHigh,
        selectedColor: NbColors.primary,
        secondarySelectedColor: NbColors.primary,
        labelStyle: headingFont.copyWith(
            fontSize: 12, color: NbColors.onSurfaceVariant),
        secondaryLabelStyle: headingFont.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: NbColors.onPrimary),
        shape: const StadiumBorder(
          side: BorderSide(color: NbColors.glassBorder),
        ),
      ),
    );
  }
}
