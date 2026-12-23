import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/app.dart';
import 'src/core/di/providers.dart';
import 'src/core/storage/prefs_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      // Prefs асинхронны — готовый экземпляр передаём в граф через override.
      overrides: <Override>[
        prefsProvider.overrideWithValue(PrefsStore(prefs)),
      ],
      child: const FoodApp(),
    ),
  );
}