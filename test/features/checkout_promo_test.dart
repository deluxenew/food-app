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
import 'package:food_app/src/core/utils/money.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/cart/data/cart_repository.dart';
import 'package:food_app/src/features/cart/domain/cart.dart';
import 'package:food_app/src/features/cart/presentation/cart_controller.dart';
import 'package:food_app/src/features/orders/presentation/screens/checkout_screen.dart';
import 'package:food_app/src/features/tenant/presentation/tenant_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Промокод в checkout: интеграционный виджет-тест с реальным
/// CheckoutController/OrdersRepository и FakeHttpClientAdapter.
/// Проверяются: валидная проверка → строка скидки и пересчёт итога,
/// промокод в теле POST /orders; ошибка 422 → русское сообщение;
/// удаление промокода → возврат к вводу и заказ без promoCode.

const ValueKey<String> _promoInputKey = ValueKey<String>('promo-code-input');
const ValueKey<String> _applyKey = ValueKey<String>('promo-apply-button');
const ValueKey<String> _appliedTileKey =
    ValueKey<String>('promo-applied-tile');
const ValueKey<String> _removeKey = ValueKey<String>('promo-remove-button');
const ValueKey<String> _errorKey = ValueKey<String>('promo-error-text');
const ValueKey<String> _discountKey =
    ValueKey<String>('checkout-discount-value');
const ValueKey<String> _totalKey = ValueKey<String>('checkout-total-value');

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

Map<String, dynamic> _quoteJson() => <String, dynamic>{
      'valid': true,
      'code': 'SALE10',
      'promotionId': 'promo-1',
      'promoCodeId': 'code-1',
      'type': 'PERCENT',
      'discountKopecks': 1000,
    };

Map<String, dynamic> _orderJson() => <String, dynamic>{
      'id': 'order-1',
      'orderNumber': 7,
      'status': 'CREATED',
      'orderType': 'TAKEAWAY',
      'items': <Map<String, dynamic>>[],
      'subtotal': '100.00',
      'discount': '10.00',
      'deliveryFee': '0.00',
      'total': '90.00',
      'version': 1,
      'customerAccessToken': 'guest-token',
    };

FakeHttpClientAdapter _adapter({required FakeResponse validateResponse}) {
  return FakeHttpClientAdapter((options) {
    final path = options.uri.path;
    if (path.endsWith('/tenant/info')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _tenantJson()},
      );
    }
    if (path.endsWith('/tenant/promotions/validate')) {
      return validateResponse;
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

/// Корзина с одной шаурмой 100,00 ₽ — JSON для мока SharedPreferences.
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

  /// Точка подгружается ПОСЛЕ первого pump: dio-вызовы в widget-тесте
  /// должны прогоняться через pumpAndSettle (как в courier/home тестах),
  /// прямой await HTTP до pump вешает fake-async зону.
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

  /// Тело последнего POST /orders (запросы и тела в adapter выровнены
  /// по индексу).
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
  // Корзина точки уже «сохранена» на устройстве: CartController.loadFor
  // поднимет её синхронно при первом pump (без async-записи до pump).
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

  // Синхронная загрузка корзины из prefs в состояние контроллера.
  container
      .read(cartControllerProvider.notifier)
      .loadFor('demo-shaurma');

  return _Harness(tester, adapter, container);
}

void main() {
  testWidgets('валидный промокод: скидка видна, promoCode уходит в заказ',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _adapter(
      validateResponse: FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _quoteJson()},
      ),
    );
    final harness = await _harness(tester, adapter);
    await harness.pumpCheckout();
    await harness.loadTenant();

    // Блок промокода встроен в checkout.
    expect(find.byKey(_promoInputKey), findsOneWidget);
    expect(find.byKey(_applyKey), findsOneWidget);

    await tester.enterText(find.byKey(_promoInputKey), 'SALE10');
    await tester.pump(); // включить кнопку после ввода
    await tester.ensureVisible(find.byKey(_applyKey));
    await tester.tap(find.byKey(_applyKey));
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(CheckoutScreen)),
    );

    // Применённый код + строка скидки из ответа validate (1000 коп. = 10 ₽).
    expect(
      find.text(l10n.promoAppliedLine('SALE10', Money.format(1000))),
      findsOneWidget,
    );
    expect(find.byKey(_discountKey), findsOneWidget);
    expect(find.text('−${Money.format(1000)}'), findsOneWidget);

    // Локальная оценка итога: 100,00 − 10,00 = 90,00 ₽ (самовывоз, доставка 0).
    final totalText = tester.widget<Text>(find.byKey(_totalKey));
    expect(totalText.data, Money.format(9000));

    // Запрос validate: суммы и путь, tenant-заголовок ставит интерсептор.
    final validateIndex = adapter.requests.indexWhere(
      (request) => request.uri.path.endsWith('/promotions/validate'),
    );
    expect(validateIndex, greaterThanOrEqualTo(0));
    final validateBody =
        jsonDecode(adapter.bodies[validateIndex]) as Map<String, dynamic>;
    expect(validateBody['code'], 'SALE10');
    expect(validateBody['subtotalKopecks'], 10000);
    expect(validateBody['deliveryFeeKopecks'], 0);
    expect(
      adapter.requests[validateIndex].headers['X-Tenant-Slug'],
      'demo-shaurma',
    );

    // Контакты и оформление заказа.
    await tester.enterText(_fieldByLabel('Ваше имя'), 'Иван');
    await tester.enterText(_fieldByLabel('Телефон'), '+79001234567');
    await tester.pump();

    final placeButton = find.text(l10n.placeOrderButton);
    await tester.ensureVisible(placeButton);
    await tester.tap(placeButton);
    await tester.pumpAndSettle();

    final orderBody = harness.lastOrderBody();
    expect(orderBody['promoCode'], 'SALE10');
    expect(orderBody['customerName'], 'Иван');
    expect(orderBody['customerPhone'], '+79001234567');

    // Idempotency-Key не сломан промо-функциональностью.
    final orderRequest = adapter.requests.lastWhere(
      (request) =>
          request.method == 'POST' && request.uri.path.endsWith('/orders'),
    );
    expect(orderRequest.headers['Idempotency-Key'], isNotNull);
  });

  testWidgets('невалидный промокод: русская ошибка 422 и никакой скидки',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _adapter(
      validateResponse: const FakeResponse(
        statusCode: 422,
        body: <String, dynamic>{
          'error': <String, dynamic>{
            'code': 'VALIDATION_ERROR',
            'message': 'Промокод недействителен',
          },
        },
      ),
    );
    final harness = await _harness(tester, adapter);
    await harness.pumpCheckout();
    await harness.loadTenant();

    await tester.enterText(find.byKey(_promoInputKey), 'BADCODE');
    await tester.pump();
    await tester.ensureVisible(find.byKey(_applyKey));
    await tester.tap(find.byKey(_applyKey));
    await tester.pumpAndSettle();

    // Сообщение backend показано прямо в блоке; падения нет.
    expect(find.byKey(_errorKey), findsOneWidget);
    expect(find.text('Промокод недействителен'), findsOneWidget);
    expect(find.byKey(_appliedTileKey), findsNothing);
    expect(find.byKey(_discountKey), findsNothing);
    expect(find.byKey(_promoInputKey), findsOneWidget);

    // Итог остался исходным — 100,00 ₽.
    final totalText = tester.widget<Text>(find.byKey(_totalKey));
    expect(totalText.data, Money.format(10000));

    // Заказ без промокода всё ещё оформляется.
    final l10n = AppLocalizations.of(
      tester.element(find.byType(CheckoutScreen)),
    );
    await tester.enterText(_fieldByLabel('Ваше имя'), 'Пётр');
    await tester.enterText(_fieldByLabel('Телефон'), '+79009998877');
    await tester.pump();
    final placeButton = find.text(l10n.placeOrderButton);
    await tester.ensureVisible(placeButton);
    await tester.tap(placeButton);
    await tester.pumpAndSettle();

    final orderBody = harness.lastOrderBody();
    expect(orderBody.containsKey('promoCode'), isFalse);
  });

  testWidgets('кнопка удаления сбрасывает промокод: итог и заказ без него',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _adapter(
      validateResponse: FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _quoteJson()},
      ),
    );
    final harness = await _harness(tester, adapter);
    await harness.pumpCheckout();
    await harness.loadTenant();

    await tester.enterText(find.byKey(_promoInputKey), 'SALE10');
    await tester.pump();
    await tester.ensureVisible(find.byKey(_applyKey));
    await tester.tap(find.byKey(_applyKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_appliedTileKey), findsOneWidget);

    await tester.tap(find.byKey(_removeKey));
    await tester.pumpAndSettle();

    // Блок снова в режиме ввода, скидка и пересчёт исчезли.
    expect(find.byKey(_appliedTileKey), findsNothing);
    expect(find.byKey(_removeKey), findsNothing);
    expect(find.byKey(_promoInputKey), findsOneWidget);
    expect(find.byKey(_discountKey), findsNothing);
    final totalText = tester.widget<Text>(find.byKey(_totalKey));
    expect(totalText.data, Money.format(10000));

    // После удаления заказ уходит без promoCode.
    final l10n = AppLocalizations.of(
      tester.element(find.byType(CheckoutScreen)),
    );
    await tester.enterText(_fieldByLabel('Ваше имя'), 'Анна');
    await tester.enterText(_fieldByLabel('Телефон'), '+79005554433');
    await tester.pump();
    final placeButton = find.text(l10n.placeOrderButton);
    await tester.ensureVisible(placeButton);
    await tester.tap(placeButton);
    await tester.pumpAndSettle();

    final orderBody = harness.lastOrderBody();
    expect(orderBody.containsKey('promoCode'), isFalse);
  });
}
