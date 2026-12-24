import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/di/providers.dart';
import 'package:food_app/src/core/l10n/generated/app_localizations.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/core/utils/money.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/delivery/presentation/screens/courier_screen.dart';

import '../fakes/fake_http_adapter.dart';

/// Кабинет курьера: лента заданий, «Принять», цепочка статусов
/// ASSIGNED → PICKED_UP → DELIVERING → DELIVERED, блок заработка.

Map<String, dynamic> _taskJson({String status = 'WAITING'}) => <String, dynamic>{
      'deliveryId': 'd1',
      'id': 'd1',
      'orderId': 'o1',
      'status': status,
      'customerName': 'Иван',
      'customerPhone': '+7 900 000-00-00',
      'fee': '200.00',
      'tariff': '200.00',
      'amount': '750.00',
      'deliveryAddressText': 'ул. Ленина, 1',
      'lat': 55.75,
      'lon': 37.62,
      'createdAt': '2026-12-24T10:00:00.000Z',
    };

Map<String, dynamic> _earningsJson() => <String, dynamic>{
      'deliveriesCount': 3,
      'totalTariff': '600.00',
      'totalTips': '50.00',
      'total': '650.00',
      'period': <String, dynamic>{'from': '2026-11-25', 'to': '2026-12-24'},
    };

Widget _app(ApiClient api) {
  return ProviderScope(
    overrides: <Override>[
      apiClientProvider.overrideWithValue(api),
      tenantContextProvider.overrideWithValue(TenantContext()..slug = 'demo-shaurma'),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Как в шелле: Scaffold даёт Material-анcestor и экранирует отступы.
      home: Scaffold(body: SafeArea(child: const CourierScreen())),
    ),
  );
}

ApiClient _api(FakeHttpClientAdapter adapter) {
  final api = ApiClient(
    session: SessionStore(MemorySecureStore()),
    tenant: TenantContext()..slug = 'demo-shaurma',
  );
  api.dio.httpClientAdapter = adapter;
  return api;
}

/// Адаптер с состоянием: лента отдаёт текущий [status]; accept/PATCH
/// детерминированно продвигают цепочку (без моков).
FakeHttpClientAdapter _chainAdapter({
  required String Function() statusOf,
  required void Function(String) setStatus,
  bool emptyFeed = false,
}) {
  return FakeHttpClientAdapter((options) {
    final path = options.uri.path;
    if (path.endsWith('/courier/earnings')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _earningsJson()},
      );
    }
    if (path.endsWith('/courier/delivery')) {
      final tasks = emptyFeed
          ? <Map<String, dynamic>>[]
          : <Map<String, dynamic>>[_taskJson(status: statusOf())];
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': tasks},
      );
    }
    if (options.method == 'POST' && path.endsWith('/accept')) {
      setStatus('ASSIGNED');
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _taskJson(status: statusOf())},
      );
    }
    if (options.method == 'PATCH' && path.endsWith('/status')) {
      // Цепочка детерминирована: ASSIGNED→PICKED_UP→DELIVERING→DELIVERED.
      const chain = <String>['ASSIGNED', 'PICKED_UP', 'DELIVERING', 'DELIVERED'];
      final next = chain[chain.indexOf(statusOf()) + 1];
      setStatus(next);
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _taskJson(status: next)},
      );
    }
    return FakeResponse(
      statusCode: 404,
      body: <String, dynamic>{
        'error': <String, dynamic>{'code': 'NOT_FOUND', 'message': 'Не найдено'},
      },
    );
  });
}

void main() {
  testWidgets('Лента: свободное задание, карточка и блок заработка',
      (WidgetTester tester) async {
    var status = 'WAITING';
    final adapter = _chainAdapter(
      statusOf: () => status,
      setStatus: (next) => status = next,
    );
    await tester.pumpWidget(_app(_api(adapter)));
    await tester.pumpAndSettle();

    // Карточка задания: чип, адрес, суммы, клиент.
    expect(find.text('Ожидает курьера'), findsOneWidget);
    expect(find.text('ул. Ленина, 1'), findsOneWidget);
    expect(
      find.text('Сумма заказа: ${Money.format(75000)} · Тариф: ${Money.format(20000)}'),
      findsOneWidget,
    );
    expect(find.text('Клиент: Иван'), findsOneWidget);
    expect(find.text('+7 900 000-00-00'), findsOneWidget);
    expect(find.text('Принять'), findsOneWidget);

    // Блок заработка: агрегат и период (ISO-даты → dd.MM.yyyy).
    expect(find.text('Заработок'), findsOneWidget);
    expect(
      find.text('Доставок: 3 · Тарифы: ${Money.format(60000)} · Чаевые: ${Money.format(5000)}'),
      findsOneWidget,
    );
    expect(find.text('Итого: ${Money.format(65000)}'), findsOneWidget);
    expect(find.textContaining('Период: 25.11.2026 — 24.12.2026'), findsOneWidget);
  });

  testWidgets('Цепочка: Принять → Забрал заказ → В пути → Доставлен',
      (WidgetTester tester) async {
    var status = 'WAITING';
    final adapter = _chainAdapter(
      statusOf: () => status,
      setStatus: (next) => status = next,
    );
    await tester.pumpWidget(_app(_api(adapter)));
    await tester.pumpAndSettle();

    // WAITING → accept (POST /courier/delivery/:id/accept).
    await tester.tap(find.text('Принять'));
    await tester.pumpAndSettle();
    expect(find.text('Назначено'), findsOneWidget);
    expect(find.text('Ожидает курьера'), findsNothing);

    // ASSIGNED → PICKED_UP (PATCH /tenant/delivery/:id/status).
    await tester.tap(find.text('Забрал заказ'));
    await tester.pumpAndSettle();
    expect(find.text('Забрано'), findsOneWidget);
    expect(find.text('В пути'), findsOneWidget); // кнопка следующего шага

    // PICKED_UP → DELIVERING.
    await tester.tap(find.text('В пути'));
    await tester.pumpAndSettle();
    expect(find.text('Доставлен'), findsOneWidget);

    // DELIVERING → DELIVERED: терминал, кнопок больше нет.
    await tester.tap(find.text('Доставлен'));
    await tester.pumpAndSettle();
    expect(find.text('Доставлено'), findsOneWidget);
    expect(find.text('Принять'), findsNothing);

    // Факт запросов: один POST accept и три PATCH статуса.
    expect(
      adapter.requests.where((r) => r.method == 'POST' && r.uri.path.endsWith('/accept')).length,
      1,
    );
    expect(
      adapter.requests.where((r) => r.method == 'PATCH' && r.uri.path.endsWith('/status')).length,
      3,
    );
  });

  testWidgets('Пустая лента: «Заданий пока нет», заработок виден',
      (WidgetTester tester) async {
    var status = 'WAITING';
    final adapter = _chainAdapter(
      statusOf: () => status,
      setStatus: (next) => status = next,
      emptyFeed: true,
    );
    await tester.pumpWidget(_app(_api(adapter)));
    await tester.pumpAndSettle();

    expect(find.text('Заданий пока нет'), findsOneWidget);
    // Блок заработка всё равно показывается.
    expect(find.text('Заработок'), findsOneWidget);
  });

  testWidgets('Ошибка загрузки: сообщение и кнопка «Повторить»',
      (WidgetTester tester) async {
    final adapter = FakeHttpClientAdapter((options) => FakeResponse(
          statusCode: 500,
          body: <String, dynamic>{
            'error': <String, dynamic>{
              'code': 'INTERNAL_ERROR',
              'message': 'Внутренняя ошибка',
            },
          },
        ));
    await tester.pumpWidget(_app(_api(adapter)));
    await tester.pumpAndSettle();

    expect(find.text('Внутренняя ошибка'), findsOneWidget);
    expect(find.text('Повторить'), findsOneWidget);
  });
}