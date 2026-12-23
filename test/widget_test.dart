import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/l10n/generated/app_localizations.dart';
import 'package:food_app/src/features/menu/presentation/screens/splash_screen.dart';
import 'package:food_app/src/features/orders/domain/order.dart';
import 'package:food_app/src/widgets/status_chip.dart';

void main() {
  testWidgets('Splash: индикатор загрузки и название приложения',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SplashScreen(),
    ));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.restaurant), findsOneWidget);
    expect(find.text('Шаурма'), findsOneWidget);
  });

  testWidgets('OrderStatusChip: русский лейбл статуса заказа',
      (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: OrderStatusChip(status: OrderStatus.cooking)),
    ));

    expect(find.text('Готовится'), findsOneWidget);
  });
}