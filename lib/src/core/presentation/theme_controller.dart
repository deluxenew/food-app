import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../di/providers.dart';
import '../storage/prefs_store.dart';

/// Режим темы: system/light/dark, персист в prefs (`theme_mode`).
class ThemeController extends StateNotifier<ThemeMode> {
  ThemeController(this.prefs) : super(_read(prefs));

  final PrefsStore prefs;

  static const String _key = 'theme_mode';

  static ThemeMode _read(PrefsStore prefs) {
    return switch (prefs.getString(_key)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await prefs.setString(_key, mode.name);
  }
}

final themeControllerProvider =
    StateNotifierProvider<ThemeController, ThemeMode>((ref) {
  return ThemeController(ref.watch(prefsProvider));
});