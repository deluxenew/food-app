import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/theme/app_theme.dart';
import 'package:food_app/src/core/theme/smooth_page_transitions.dart';

/// Единый плавный переход экранов (PageTransitionsTheme).
void main() {
  group('AppTheme.pageTransitionsTheme', () {
    test('light и dark задают Smooth для desktop/android', () {
      for (final theme in <ThemeData>[
        AppTheme.light(AppTheme.defaultPrimary),
        AppTheme.dark(AppTheme.defaultPrimary),
      ]) {
        final builders = theme.pageTransitionsTheme.builders;
        expect(builders[TargetPlatform.windows],
            isA<SmoothPageTransitionsBuilder>());
        expect(builders[TargetPlatform.android],
            isA<SmoothPageTransitionsBuilder>());
        expect(builders[TargetPlatform.linux],
            isA<SmoothPageTransitionsBuilder>());
      }
    });

    test('для Apple сохранён нативный Cupertino-переход', () {
      final builders =
          AppTheme.light(AppTheme.defaultPrimary).pageTransitionsTheme.builders;
      expect(builders[TargetPlatform.iOS], isA<CupertinoPageTransitionsBuilder>());
      expect(
          builders[TargetPlatform.macOS], isA<CupertinoPageTransitionsBuilder>());
    });
  });

  testWidgets('push-экрана: плавный fade/slide переход завершается и открывает экран',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppTheme.defaultPrimary),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const Scaffold(body: Center(child: Text('SecondPage'))),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pump(); // старт route-анимации
    await tester.pump(const Duration(milliseconds: 120));

    // Переход действительно обёрнут в fade.
    expect(find.byType(FadeTransition), findsWidgets);

    await tester.pumpAndSettle();
    expect(find.text('SecondPage'), findsOneWidget);
  });
}
