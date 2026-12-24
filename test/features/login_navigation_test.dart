import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/app.dart';
import 'package:food_app/src/core/di/providers.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/router/app_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Регрессия навигации после входа: смена сессии пересчитывает guard-редиректы
/// (refresh в FoodApp), tenantSlug пользователя проставляется в контекст,
/// и курьер попадает прямо в кабинет (без экрана выбора витрины).

Map<String, dynamic> _tenantJson() => <String, dynamic>{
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
        'acceptsOrders': true,
      },
    };

Map<String, dynamic> _courierUserJson() => <String, dynamic>{
      'id': 'u-courier',
      'name': 'Курьер Demo',
      'email': 'courier@demo.local',
      'role': 'COURIER',
      'hasPassword': true,
      'tenantSlug': 'demo-shaurma',
    };

Map<String, dynamic> _earningsJson() => <String, dynamic>{
      'deliveriesCount': 0,
      'totalTariff': '0.00',
      'totalTips': '0.00',
      'total': '0.00',
      'period': <String, dynamic>{'from': '2026-11-25', 'to': '2026-12-24'},
    };

void main() {
  testWidgets('Вход курьера ведёт в кабинет: guard + контекст точки',
      (WidgetTester tester) async {
    // Ahem-шрифт тест-раннера шире реального: сегмент-кнопки входа
    // переполняют 420px-ограничение. Уменьшаем текст (артефакт теста;
    // в браузере вёрстка помещается — подтверждено визуально).
    tester.binding.platformDispatcher.textScaleFactorTestValue = 0.7;
    addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = PrefsStore(await SharedPreferences.getInstance());
    final adapter = FakeHttpClientAdapter((options) {
      final path = options.uri.path;
      if (options.method == 'POST' && path.endsWith('/auth/login')) {
        return FakeResponse(
          statusCode: 201,
          body: <String, dynamic>{
            'data': <String, dynamic>{
              'accessToken': 'tok',
              'user': _courierUserJson(),
            },
          },
        );
      }
      if (path.endsWith('/tenant/info')) {
        return FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': _tenantJson()},
        );
      }
      if (path.endsWith('/courier/delivery')) {
        return FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': <Map<String, dynamic>>[]},
        );
      }
      if (path.endsWith('/courier/earnings')) {
        return FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': _earningsJson()},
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
    final session = SessionStore(MemorySecureStore());
    final context = TenantContext();
    final api = ApiClient(session: session, tenant: context);
    api.dio.httpClientAdapter = adapter;

    final container = ProviderContainer(overrides: <Override>[
      prefsProvider.overrideWithValue(prefs),
      // Секретное хранилище — in-memory (платформенный secure storage в VM недоступен).
      secureStoreProvider.overrideWithValue(MemorySecureStore()),
      sessionStoreProvider.overrideWithValue(session),
      apiClientProvider.overrideWithValue(api),
      tenantContextProvider.overrideWithValue(context),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const FoodApp(),
    ));
    await tester.pumpAndSettle(); // bootstrap гостя + refresh guard → выбор витрины

    container.read(routerProvider).go('/login');
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'courier@demo.local');
    await tester.enterText(fields.at(1), 'ChangeMe123!');
    await tester.tap(find.text('Войти'));
    await tester.pumpAndSettle();

    // Кабинет курьера открыт: пустая лента, экран выбора витрины пройден.
    expect(find.text('Кабинет курьера'), findsOneWidget);
    expect(find.text('Заданий пока нет'), findsOneWidget);

    // tenantSlug проставлен в контекст; запросы ленты идут с X-Tenant-Slug.
    expect(container.read(tenantContextProvider).slug, 'demo-shaurma');
    final feedRequest = adapter.requests.firstWhere(
      (request) => request.uri.path.endsWith('/courier/delivery'),
    );
    expect(feedRequest.headers['X-Tenant-Slug'], 'demo-shaurma');
  });
}