import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/di/providers.dart';
import 'package:food_app/src/core/l10n/generated/app_localizations.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/cart/data/cart_repository.dart';
import 'package:food_app/src/features/cart/domain/cart.dart';
import 'package:food_app/src/features/cart/presentation/cart_controller.dart';
import 'package:food_app/src/features/orders/presentation/screens/checkout_screen.dart';
import 'package:food_app/src/features/tenant/presentation/tenant_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Предзаказ ко времени и геоподсказки адреса в checkout: интеграционный
/// виджет-тест с реальным CheckoutController/OrdersRepository и
/// FakeHttpClientAdapter. Проверяются: выбор слота → scheduledAt в теле
/// POST /orders (ISO-8601 UTC, окно backend); выбор подсказки →
/// deliveryAddress {text, lat, lon}; ручной ввод адреса → только text.

const ValueKey<String> _chipAsapKey = ValueKey<String>('schedule-chip-asap');
const ValueKey<String> _chipHour1Key = ValueKey<String>('schedule-chip-hour1');

Map<String, dynamic> _tenantJson() => <String, dynamic>{
      'id': 't1',
      'slug': 'demo-shaurma',
      'name': 'Demo Shaurma',
      'status': 'ACTIVE',
      'plan': 'START',
      'settings': <String, dynamic>{
        'colors': <String, dynamic>{
          'primary': '#c2703d',
          'accent': '#f4b04a',
        },
        'workingHours': <Map<String, dynamic>>[],
        'deliveryBaseFeeKopecks': 0,
        'deliveryPerKmKopecks': 5000,
        'minOrderKopecks': 0,
        'currency': 'RUB',
        'timezone': 'Europe/Moscow',
        'acceptsOrders': true,
      },
    };

Map<String, dynamic> _orderJson() => <String, dynamic>{
      'id': 'order-1',
      'orderNumber': 7,
      'status': 'CREATED',
      'orderType': 'DELIVERY',
      'items': <Map<String, dynamic>>[],
      'subtotal': '100.00',
      'discount': '0.00',
      'deliveryFee': '0.00',
      'total': '100.00',
      'version': 1,
      'customerAccessToken': 'guest-token',
    };

FakeHttpClientAdapter _adapter({
  List<Map<String, dynamic>> geoSuggestions = const <Map<String, dynamic>>[],
}) {
  return FakeHttpClientAdapter((options) {
    final path = options.uri.path;
    if (path.endsWith('/tenant/info')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _tenantJson()},
      );
    }
    if (path.endsWith('/geo/autocomplete')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': geoSuggestions},
      );
    }
    if (options.method == 'POST' && path.endsWith('/orders')) {
      return FakeResponse(
        statusCode: 201,
        body: <String, dynamic>{'data': _orderJson()},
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
}

Finder _fieldByLabel(String label) => find.byWidgetPredicate(
      (Widget widget) =>
          widget is TextField && widget.decoration?.labelText == label,
    );

String _seedCartJson() {
  final cart = Cart(
    tenantSlug: 'demo-shaurma',
    lines: <CartLine>[
      CartLine(
        lineId: 'line-1',
        productId: 'p1',
        name: 'Шаурма классическая',
        slug: 'classic',
        quantity: 1,
        unitPriceCents: 10000,
        modifiers: const <CartModifier>[],
      ),
    ],
  );
  return jsonEncode(cart.toJson());
}

class _Harness {
  _Harness(this.tester, this.adapter, this.container);

  final WidgetTester tester;
  final FakeHttpClientAdapter adapter;
  final ProviderContainer container;

  Future<void> loadTenant() async {
    final ready = container
        .read(tenantControllerProvider.notifier)
        .selectBySlug('demo-shaurma');
    await tester.pumpAndSettle();
    await ready;
    expect(
      container.read(tenantControllerProvider).tenant,
      isNotNull,
      reason: 'tenant/info должен загрузиться через адаптер',
    );
  }

  Future<void> pumpCheckout() async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CheckoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> lastOrderBody() {
    final index = adapter.requests.lastIndexWhere(
      (request) =>
          request.method == 'POST' && request.uri.path.endsWith('/orders'),
    );
    expect(index, greaterThanOrEqualTo(0), reason: 'POST /orders не был сделан');
    return jsonDecode(adapter.bodies[index]) as Map<String, dynamic>;
  }
}

Future<_Harness> _harness(
  WidgetTester tester,
  FakeHttpClientAdapter adapter,
) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    CartRepository.keyFor('demo-shaurma'): _seedCartJson(),
  });
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  final tenantContext = TenantContext()..slug = 'demo-shaurma';
  final session = SessionStore(MemorySecureStore());
  final api = ApiClient(session: session, tenant: tenantContext);
  api.dio.httpClientAdapter = adapter;

  final container = ProviderContainer(
    overrides: <Override>[
      prefsProvider.overrideWithValue(prefs),
      secureStoreProvider.overrideWithValue(MemorySecureStore()),
      sessionStoreProvider.overrideWithValue(session),
      apiClientProvider.overrideWithValue(api),
      tenantContextProvider.overrideWithValue(tenantContext),
    ],
  );
  addTearDown(container.dispose);

  container.read(cartControllerProvider.notifier).loadFor('demo-shaurma');
  return _Harness(tester, adapter, container);
}

void main() {
  testWidgets('слот предзаказа: выбор «+1 час» → scheduledAt в теле заказа',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _adapter();
    final harness = await _harness(tester, adapter);
    await harness.pumpCheckout();
    await harness.loadTenant();

    // Блок времени встроен в checkout: asap выбран по умолчанию.
    expect(find.byKey(_chipAsapKey), findsOneWidget);
    expect(find.byKey(_chipHour1Key), findsOneWidget);

    await tester.ensureVisible(find.byKey(_chipHour1Key));
    await tester.tap(find.byKey(_chipHour1Key));
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CheckoutScreen)),
    );
    await tester.enterText(_fieldByLabel(l10n.checkoutNameLabel), 'Иван');
    await tester.enterText(_fieldByLabel(l10n.checkoutPhoneLabel), '+79001234567');
    await tester.pump();

    final placeButton = find.text(l10n.placeOrderButton);
    await tester.ensureVisible(placeButton);
    await tester.tap(placeButton);
    await tester.pumpAndSettle();

    final body = harness.lastOrderBody();
    final scheduledAt = body['scheduledAt'];
    expect(scheduledAt, isA<String>(),
        reason: 'выбранный слот должен уйти как ISO-8601 строка');

    // Момент = now + 1 час (допуск — время выполнения теста).
    final parsed = DateTime.parse(scheduledAt as String).toUtc();
    final expectedMin = DateTime.now().toUtc().add(const Duration(hours: 1))
        .subtract(const Duration(seconds: 30));
    final expectedMax = DateTime.now().toUtc().add(const Duration(hours: 1))
        .add(const Duration(seconds: 30));
    expect(parsed.isAfter(expectedMin) && parsed.isBefore(expectedMax), isTrue,
        reason: 'scheduledAt $parsed вне окна now+1ч');
    // Формат, который принимает backend zod datetime(): UTC с «Z».
    expect(scheduledAt, endsWith('Z'));
  });

  testWidgets('аспо по умолчанию: scheduledAt отсутствует в теле заказа',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _adapter();
    final harness = await _harness(tester, adapter);
    await harness.pumpCheckout();
    await harness.loadTenant();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CheckoutScreen)),
    );
    await tester.enterText(_fieldByLabel(l10n.checkoutNameLabel), 'Иван');
    await tester.enterText(_fieldByLabel(l10n.checkoutPhoneLabel), '+79001234567');
    await tester.pump();

    final placeButton = find.text(l10n.placeOrderButton);
    await tester.ensureVisible(placeButton);
    await tester.tap(placeButton);
    await tester.pumpAndSettle();

    expect(harness.lastOrderBody().containsKey('scheduledAt'), isFalse);
  });

  testWidgets('геоподсказка: выбор подсказки → deliveryAddress с координатами',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final suggestions = <Map<String, dynamic>>[
      <String, dynamic>{
        'label': 'Москва, Тверская улица, 1',
        'lat': 55.7573,
        'lon': 37.6156,
      },
      <String, dynamic>{
        'label': 'Москва, Тверская улица, 5',
        'lat': 55.7580,
        'lon': 37.6160,
      },
    ];
    final adapter = _adapter(geoSuggestions: suggestions);
    final harness = await _harness(tester, adapter);
    await harness.pumpCheckout();
    await harness.loadTenant();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CheckoutScreen)),
    );

    // Канал «Доставка» — появляется поле адреса.
    await tester.tap(find.text(l10n.channelDelivery));
    await tester.pumpAndSettle();
    expect(_fieldByLabel(l10n.checkoutAddressLabel), findsOneWidget);

    // Ввод → дебаунс 350 мс → запрос подсказок.
    await tester.enterText(_fieldByLabel(l10n.checkoutAddressLabel), 'Тверская');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('Москва, Тверская улица, 1'), findsOneWidget);
    expect(find.text('Москва, Тверская улица, 5'), findsOneWidget);
    final geoIndex = adapter.requests.lastIndexWhere(
      (request) => request.uri.path.endsWith('/geo/autocomplete'),
    );
    expect(geoIndex, greaterThanOrEqualTo(0));
    expect(adapter.requests[geoIndex].uri.queryParameters['q'], 'Тверская');

    // Выбор подсказки: текст + координаты в состояние checkout.
    await tester.tap(find.text('Москва, Тверская улица, 5'));
    await tester.pumpAndSettle();

    await tester.enterText(_fieldByLabel(l10n.checkoutNameLabel), 'Иван');
    await tester.enterText(_fieldByLabel(l10n.checkoutPhoneLabel), '+79001234567');
    await tester.pump();

    final placeButton = find.text(l10n.placeOrderButton);
    await tester.ensureVisible(placeButton);
    await tester.tap(placeButton);
    await tester.pumpAndSettle();

    final body = harness.lastOrderBody();
    expect(body['deliveryAddress'], <String, dynamic>{
      'text': 'Москва, Тверская улица, 5',
      'lat': 55.758,
      'lon': 37.616,
    });
  });

  testWidgets('ручной ввод адреса: только text, без координат',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _adapter();
    final harness = await _harness(tester, adapter);
    await harness.pumpCheckout();
    await harness.loadTenant();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CheckoutScreen)),
    );
    await tester.tap(find.text(l10n.channelDelivery));
    await tester.pumpAndSettle();

    await tester.enterText(_fieldByLabel(l10n.checkoutAddressLabel), 'Тверская, 1');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    await tester.enterText(_fieldByLabel(l10n.checkoutNameLabel), 'Иван');
    await tester.enterText(_fieldByLabel(l10n.checkoutPhoneLabel), '+79001234567');
    await tester.pump();

    final placeButton = find.text(l10n.placeOrderButton);
    await tester.ensureVisible(placeButton);
    await tester.tap(placeButton);
    await tester.pumpAndSettle();

    final body = harness.lastOrderBody();
    expect(body['deliveryAddress'], <String, dynamic>{'text': 'Тверская, 1'});
  });
}