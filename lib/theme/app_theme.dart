import 'package:flutter/material.dart';

import '../models/sleep_models.dart';

/// Palet "Ninabumi": langit malam, hutan yang teduh, cahaya bulan, dan tanah.
class NbColors {
  static const night = Color(0xFF0B1626); // langit malam
  static const nightSoft = Color(0xFF13243A);
  static const card = Color(0xFF182C44);
  static const forest = Color(0xFF6FB39A); // hijau lumut
  static const forestDeep = Color(0xFF2F5D50);
  static const moon = Color(0xFFF3D9A4); // cahaya bulan
  static const clay = Color(0xFFD08F6E); // tanah liat
  static const sky = Color(0xFF8FB8DE); // biru fajar
  static const text = Color(0xFFE9EEF2);
  static const textDim = Color(0xFF9AAABB);

  static Color stage(SleepStage s) => switch (s) {
        SleepStage.awake => clay,
        SleepStage.light => sky,
        SleepStage.deep => const Color(0xFF3E6FB0),
        SleepStage.rem => forest,
      };

  static Color score(int score) {
    if (score >= 85) return forest;
    if (score >= 70) return sky;
    if (score >= 50) return moon;
    return clay;
  }
}

class NbTheme {
  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: NbColors.forest,
      brightness: Brightness.dark,
    ).copyWith(
      primary: NbColors.forest,
      secondary: NbColors.moon,
      tertiary: NbColors.clay,
      surface: NbColors.night,
      onSurface: NbColors.text,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: NbColors.night,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: NbColors.text,
      ),
      cardTheme: CardThemeData(
        color: NbColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: NbColors.nightSoft,
        indicatorColor: NbColors.forestDeep,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, color: NbColors.text),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: NbColors.forest,
          foregroundColor: NbColors.night,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18)),
          textStyle:
              const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? NbColors.moon : null),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? NbColors.forestDeep : null),
      ),
    );
  }
}
