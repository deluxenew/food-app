import 'package:flutter/material.dart';

import 'smooth_page_transitions.dart';

/// Material 3 + брендинг тенанта (primary/accent из `/tenant/info`).
/// Seed-цвет схемы — primary тенанта; дефолты — токены web-фронта.
class AppTheme {
  const AppTheme._();

  static const Color defaultPrimary = Color(0xFFC2703D); // #c2703d
  static const Color defaultAccent = Color(0xFFF4B04A); // #f4b04a

  static ThemeData light(Color seed) => _build(seed, Brightness.light);

  static ThemeData dark(Color seed) => _build(seed, Brightness.dark);

  static ThemeData _build(Color seed, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
      ),
      visualDensity: VisualDensity.adaptivePlatformDensity,
      // Единые плавные переходы экранов на всех платформах; для Apple
      // сохраняем нативный Cupertino (включая iOS edge-swipe).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: SmoothPageTransitionsBuilder(),
          TargetPlatform.windows: SmoothPageTransitionsBuilder(),
          TargetPlatform.linux: SmoothPageTransitionsBuilder(),
          TargetPlatform.fuchsia: SmoothPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  /// `'#c2703d'` → Color; null/некорректный формат → fallback.
  static Color parseColor(String? hex, Color fallback) {
    if (hex == null) {
      return fallback;
    }
    var value = hex.trim();
    if (value.startsWith('#')) {
      value = value.substring(1);
    }
    if (value.length == 6) {
      value = 'ff$value';
    }
    if (value.length != 8) {
      return fallback;
    }
    final parsed = int.tryParse(value, radix: 16);
    return parsed == null ? fallback : Color(parsed);
  }
}
