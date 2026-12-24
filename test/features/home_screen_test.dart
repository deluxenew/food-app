import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/di/providers.dart';
import 'package:food_app/src/core/l10n/generated/app_localizations.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/core/utils/money.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/tenant/presentation/screens/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Главная витрины: hero-брендинг, статус, инфо-полоса, категории,
/// популярное и переход в модалку товара. Детерминизм: `workingHours: []`
/// → 24/7 → «Открыто»/«Круглосуточно» вне зависимости от времени прогона.

Map<String, dynamic> _tenantJson({required bool acceptsOrders}) =>
    <String, dynamic>{
      'id': 't1',
      'slug': 'demo-shaurma',
      'name': 'Demo Shaurma',
      'status': 'ACTIVE',
      'plan': 'START',
      'settings': <String, dynamic>{
        'colors': <String, dynamic>{'primary': '#c2703d', 'accent': '#f4b04a'},
        'workingHours': <Map<String, dynamic>>[],
        'deliveryBaseFeeKopecks': 0,
        'deliveryPerKmKopecks': 5000,
        'minOrderKopecks': 30000,
        'currency': 'RUB',
        'timezone': 'Europe/Moscow',
        'acceptsOrders': acceptsOrders,
      },
    };

const List<Map<String, dynamic>> _menuJson = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'cat-1',
    'name': 'Шаурма',
    'slug': 'shawarma',
    'sortOrder': 1,
    'products': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'p1',
        'name': 'Шаурма классическая',
        'slug': 'classic',
        'description': 'Курица, овощи, соус',
        'price': '250.00',
        'preparationTimeMin': 5,
      },
    ],
  },
  <String, dynamic>{
    'id': 'cat-2',
    'name': 'Напитки',
    'slug': 'drinks',
    'sortOrder': 2,
    'products': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'p3',
        'name': 'Кола',
        'slug': 'cola',
        'price': '100.00',
        'preparationTimeMin': 2,
      },
    ],
  },
];

Future<Widget> buildHome({required bool acceptsOrders}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  final adapter = FakeHttpClientAdapter((options) {
    final path = options.uri.path;
    if (path.endsWith('/tenant/info')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{
          'data': _tenantJson(acceptsOrders: acceptsOrders),
        },
      );
    }
    if (path.endsWith('/menu')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _menuJson},
      );
    }
    return FakeResponse(
      statusCode: 404,
      body: <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'NOT_FOUND',
          'message': 'Не найдено: $path',
        },
      },
    );
  });
  final context = TenantContext()..slug = 'demo-shaurma';
  final api = ApiClient(
    session: SessionStore(MemorySecureStore()),
    tenant: context,
  );
  api.dio.httpClientAdapter = adapter;

  return ProviderScope(
    overrides: <Override>[
      prefsProvider.overrideWithValue(prefs),
      apiClientProvider.overrideWithValue(api),
      tenantContextProvider.overrideWithValue(context),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Как в шелле: Scaffold даёт Material-анcestor и экранирует отступы.
      home: Scaffold(body: SafeArea(child: const HomeScreen())),
    ),
  );
}

void main() {
  testWidgets('Главная: hero-брендинг, «Открыто», инфо-полоса, категории и популярное',
      (WidgetTester tester) async {
    await tester.pumpWidget(await buildHome(acceptsOrders: true));
    await tester.pumpAndSettle();

    // Hero: название точки, статус 24/7 и теглайн, CTA.
    expect(find.text('Demo Shaurma'), findsOneWidget);
    expect(find.text('Открыто'), findsOneWidget);
    expect(find.text('Открыть меню'), findsOneWidget);
    // Инфо-полоса: мин. заказ, бесплатная доставка, круглосуточно.
    expect(find.text(Money.format(30000)), findsOneWidget);
    expect(find.text('Бесплатно'), findsOneWidget);
    expect(find.text('Круглосуточно'), findsOneWidget);
    // Категории и популярное (товары без фото → плейсхолдер).
    expect(find.text('Шаурма'), findsOneWidget);
    expect(find.text('Напитки'), findsOneWidget);
    expect(find.text('Шаурма классическая'), findsOneWidget);
    expect(find.text(Money.format(25000)), findsOneWidget);
  });

  testWidgets('Тап по популярному товару открывает модалку товара',
      (WidgetTester tester) async {
    await tester.pumpWidget(await buildHome(acceptsOrders: true));
    await tester.pumpAndSettle();

    // Товар может быть ниже вьюпорта — скроллим к нему перед тапом.
    await tester.ensureVisible(find.text('Шаурма классическая'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Шаурма классическая'));
    await tester.pumpAndSettle();

    expect(find.text('Добавить в корзину'), findsOneWidget);
  });

  testWidgets('acceptsOrders=false → пилюля «Закрыто»', (WidgetTester tester) async {
    await tester.pumpWidget(await buildHome(acceptsOrders: false));
    await tester.pumpAndSettle();

    expect(find.text('Закрыто'), findsOneWidget);
    expect(find.text('Открыто'), findsNothing);
  });
}