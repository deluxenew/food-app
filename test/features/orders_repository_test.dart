import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/api_error.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/cart/domain/cart.dart';
import 'package:food_app/src/features/orders/data/order_tokens_store.dart';
import 'package:food_app/src/features/orders/data/orders_repository.dart';
import 'package:food_app/src/features/orders/domain/order.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

ApiClient _api(FakeHttpClientAdapter adapter) {
  final api = ApiClient(
    session: SessionStore(MemorySecureStore()),
    tenant: TenantContext()..slug = 'demo-shaurma',
  );
  api.dio.httpClientAdapter = adapter;
  return api;
}

Future<OrderTokensStore> _tokens([Map<String, Object> initial = const {}]) async {
  SharedPreferences.setMockInitialValues(initial);
  return OrderTokensStore(PrefsStore(await SharedPreferences.getInstance()));
}

Map<String, dynamic> _orderJson({
  String status = 'CREATED',
  int version = 1,
}) =>
    <String, dynamic>{
      'id': 'order-1',
      'orderNumber': 42,
      'status': status,
      'orderType': 'DELIVERY',
      'items': <Map<String, dynamic>>[],
      'subtotal': '500.00',
      'discount': '0.00',
      'deliveryFee': '150.00',
      'total': '650.00',
      'version': version,
      'customerAccessToken': 'guest-token',
    };

const Map<String, dynamic> _forbidden = <String, dynamic>{
  'error': <String, dynamic>{'code': 'FORBIDDEN', 'message': 'Доступ запрещён'},
};

void main() {
  group('OrdersRepository.create', () {
    test('Idempotency-Key, тело заказа и сохранение гостевого токена', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      final cart = Cart(tenantSlug: 'demo-shaurma', lines: <CartLine>[]).addLine(
        productId: 'p1',
        name: 'Шаурма',
        slug: 'classic',
        quantity: 2,
        unitPriceCents: 25000,
        modifiers: const <CartModifier>[
          CartModifier(
            optionId: 'opt-2',
            modifierId: 'mod-1',
            name: 'Большой',
            priceDeltaCents: 5000,
          ),
        ],
        note: 'без лука',
      );

      final order = await repo.create(
        tenantSlug: 'demo-shaurma',
        cart: cart,
        params: const CheckoutParams(
          channel: OrderChannel.delivery,
          customerName: 'Гость',
          customerPhone: '+79001234567',
          deliveryAddress: 'ул. Ленина, 1',
        ),
        idempotencyKey: 'key-1',
      );

      expect(order.number, 42);
      expect(order.status, OrderStatus.created);
      expect(order.totalCents, 65000);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/v1/orders');
      expect(request.headers['Idempotency-Key'], 'key-1');
      expect(request.headers['X-Requested-With'], 'XMLHttpRequest');
      expect(request.headers['Authorization'], isNull);

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body['orderType'], 'DELIVERY');
      expect(body['customerName'], 'Гость');
      expect(body['customerPhone'], '+79001234567');
      expect(body['deliveryAddress'], <String, dynamic>{'text': 'ул. Ленина, 1'});

      final item = (body['items'] as List).single as Map<String, dynamic>;
      expect(item['productId'], 'p1');
      expect(item['quantity'], 2);
      expect(item['comment'], 'без лука');
      expect((item['modifiers'] as List).single, <String, dynamic>{
        'modifierId': 'mod-1',
        'optionId': 'opt-2',
      });

      // Гостевой токен сохранён per-order для трекинга/отмены/оценки.
      expect(tokens.read('order-1'), 'guest-token');
    });
  });

  group('OrdersRepository.getById — цепочка токенов гостя', () {
    test('пробует переданный токен → 403 → без токена → 403 → сохранённый', () async {
      final tokens = await _tokens(<String, Object>{
        'sp_order_token_order-1': 'stored-token',
      });
      final adapter = FakeHttpClientAdapter((options) {
        final token = options.uri.queryParameters['token'];
        if (token == 'bad-token' || token == null) {
          return const FakeResponse(statusCode: 403, body: _forbidden);
        }
        return FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': _orderJson()},
        );
      });
      final repo = OrdersRepository(_api(adapter), tokens);

      final order =
          await repo.getById('demo-shaurma', 'order-1', guestToken: 'bad-token');
      expect(order.id, 'order-1');

      expect(adapter.requests.length, 3);
      expect(adapter.requests[0].uri.queryParameters['token'], 'bad-token');
      expect(adapter.requests[1].uri.queryParameters.containsKey('token'), isFalse);
      expect(adapter.requests[2].uri.queryParameters['token'], 'stored-token');
    });

    test('клиент с JWT — запрос без токена', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final order = await OrdersRepository(_api(adapter), tokens)
          .getById('demo-shaurma', 'order-1');

      expect(order.id, 'order-1');
      expect(adapter.requests.single.uri.queryParameters.containsKey('token'),
          isFalse);
    });

    test('холодный deep-link: X-Tenant-Slug проставляется явно при пустом контексте',
        () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final api = ApiClient(
        session: SessionStore(MemorySecureStore()),
        tenant: TenantContext(), // точка ещё не выбрана — интерцептер пуст
      );
      api.dio.httpClientAdapter = adapter;

      final order = await OrdersRepository(api, tokens)
          .getById('demo-shaurma', 'order-1', guestToken: 'guest-token');

      expect(order.id, 'order-1');
      expect(adapter.requests.single.headers['X-Tenant-Slug'], 'demo-shaurma');
    });
  });

  group('OrdersRepository.listPage', () {
    test('meta-пагинация и фильтр статуса', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': <Map<String, dynamic>>[_orderJson(), _orderJson()],
              'meta': <String, dynamic>{
                'page': 1,
                'pageSize': 20,
                'total': 2,
                'totalPages': 1,
                'hasMore': false,
              },
            },
          ));
      final page = await OrdersRepository(_api(adapter), tokens)
          .listPage('demo-shaurma', status: OrderStatus.created);

      expect(page.orders.length, 2);
      expect(page.page, 1);
      expect(page.total, 2);
      expect(page.totalPages, 1);
      expect(page.hasMore, isFalse);
      expect(adapter.requests.single.uri.queryParameters['status'], 'CREATED');
      expect(adapter.requests.single.uri.queryParameters['page'], '1');
    });

    test('meta отсутствует — фоллбэк по длине страницы', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': <Map<String, dynamic>>[_orderJson()],
            },
          ));
      final page = await OrdersRepository(_api(adapter), tokens)
          .listPage('demo-shaurma');
      expect(page.orders.length, 1);
      expect(page.total, 1);
      expect(page.totalPages, 1);
      expect(page.hasMore, isFalse);
    });
  });

  group('OrdersRepository.updateStatus', () {
    test('PATCH со статусом и version (оптимистичная блокировка)', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': _orderJson(status: 'CONFIRMED', version: 2),
            },
          ));
      final order = await OrdersRepository(_api(adapter), tokens)
          .updateStatus('demo-shaurma', 'order-1', OrderStatus.confirmed, 1);

      expect(order.status, OrderStatus.confirmed);
      expect(order.version, 2);
      final request = adapter.requests.single;
      expect(request.method, 'PATCH');
      expect(request.uri.path, '/api/v1/orders/order-1/status');
      expect(jsonDecode(adapter.bodies.single), <String, dynamic>{
        'status': 'CONFIRMED',
        'version': 1,
      });
    });

    test('409 CONFLICT пробрасывается как DioException', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 409,
            body: <String, dynamic>{
              'error': <String, dynamic>{
                'code': 'CONFLICT',
                'message': 'Заказ изменился',
              },
            },
          ));
      await expectLater(
        OrdersRepository(_api(adapter), tokens)
            .updateStatus('demo-shaurma', 'order-1', OrderStatus.confirmed, 1),
        throwsA(isA<DioException>()),
      );
    });
  });

  group('OrdersRepository.cancelByCustomer', () {
    test('гость: токен в query, version подтягивается из заказа', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) {
        if (options.method == 'POST') {
          return FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': _orderJson(status: 'CANCELLED', version: 4),
            },
          );
        }
        return FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': _orderJson(version: 3)},
        );
      });
      final order = await OrdersRepository(_api(adapter), tokens)
          .cancelByCustomer('demo-shaurma', 'order-1', 'передумал',
              guestToken: 'guest-token');

      expect(order.status, OrderStatus.cancelled);
      expect(adapter.requests.length, 2);

      final post = adapter.requests[1];
      expect(post.method, 'POST');
      expect(post.uri.path, '/api/v1/orders/order-1/cancel-by-customer');
      expect(post.uri.queryParameters['token'], 'guest-token');
      expect(post.headers['X-Tenant-Slug'], 'demo-shaurma');
      expect(jsonDecode(adapter.bodies[1]), <String, dynamic>{
        'reason': 'передумал',
        'version': 3,
      });
    });
  });

  group('OrdersRepository rating', () {
    test('getOrderRating: null, если заказ ещё не оценён', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{'data': <String, dynamic>{}},
          ));
      expect(
        await OrdersRepository(_api(adapter), tokens)
            .getOrderRating('demo-shaurma', 'order-1'),
        isNull,
      );
    });

    test('rateOrder: POST со звёздами', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{'data': <String, dynamic>{'ok': true}},
          ));
      await OrdersRepository(_api(adapter), tokens)
          .rateOrder('demo-shaurma', 'order-1', 5);

      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.uri.path, '/api/v1/tenant/orders/order-1/rating');
      expect(jsonDecode(adapter.bodies.single), <String, dynamic>{'stars': 5});
    });
  });

  group('OrdersRepository.create — промокод', () {
    test('promoCode передаётся в теле заказа', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.create(
        tenantSlug: 'demo-shaurma',
        cart: Cart(tenantSlug: 'demo-shaurma', lines: <CartLine>[]),
        params: const CheckoutParams(
          channel: OrderChannel.pickup,
          customerName: 'Гость',
          customerPhone: '+79001234567',
          promoCode: 'SALE10',
        ),
        idempotencyKey: 'key-promo',
      );

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body['promoCode'], 'SALE10');
      expect(adapter.requests.single.headers['Idempotency-Key'], 'key-promo');
    });

    test('без промокода поле promoCode отсутствует в теле', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.create(
        tenantSlug: 'demo-shaurma',
        cart: Cart(tenantSlug: 'demo-shaurma', lines: <CartLine>[]),
        params: const CheckoutParams(
          channel: OrderChannel.pickup,
          customerName: 'Гость',
          customerPhone: '+79001234567',
        ),
        idempotencyKey: 'key-no-promo',
      );

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body.containsKey('promoCode'), isFalse);
    });
  });

  group('OrdersRepository.validatePromo', () {
    test('POST validate: тело запроса и разбор скидки', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': <String, dynamic>{
                'valid': true,
                'code': 'SALE10',
                'promotionId': 'promo-1',
                'promoCodeId': 'code-1',
                'type': 'PERCENT',
                'discountKopecks': 1000,
              },
            },
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      final quote = await repo.validatePromo(
        code: '  sale10  ',
        subtotalKopecks: 10000,
        deliveryFeeKopecks: 2000,
      );

      expect(quote.valid, isTrue);
      expect(quote.code, 'SALE10');
      expect(quote.promotionId, 'promo-1');
      expect(quote.promoCodeId, 'code-1');
      expect(quote.type, 'PERCENT');
      expect(quote.discountKopecks, 1000);

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/v1/tenant/promotions/validate');
      expect(request.headers['X-Tenant-Slug'], 'demo-shaurma');
      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      // Trim на клиенте; upper-case и окончательный расчёт — на backend.
      expect(body['code'], 'sale10');
      expect(body['subtotalKopecks'], 10000);
      expect(body['deliveryFeeKopecks'], 2000);
    });

    test('422: DioException с русским message конверта', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => const FakeResponse(
            statusCode: 422,
            body: <String, dynamic>{
              'error': <String, dynamic>{
                'code': 'VALIDATION_ERROR',
                'message': 'Промокод недействителен',
              },
            },
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      try {
        await repo.validatePromo(
          code: 'BAD',
          subtotalKopecks: 10000,
          deliveryFeeKopecks: 0,
        );
        fail('validatePromo должен пробросить ошибку 422');
      } on DioException catch (error) {
        final apiError = ApiError.from(error);
        expect(apiError.status, 422);
        expect(apiError.message, 'Промокод недействителен');
      }
    });
  });

  group('OrdersRepository.create — предзаказ и координаты', () {
    test('scheduledAt уходит в теле как ISO-8601 (UTC)', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.create(
        tenantSlug: 'demo-shaurma',
        cart: Cart(tenantSlug: 'demo-shaurma', lines: <CartLine>[]),
        params: CheckoutParams(
          channel: OrderChannel.pickup,
          customerName: 'Гость',
          customerPhone: '+79001234567',
          scheduledAt: DateTime.utc(2027, 1, 5, 15, 30),
        ),
        idempotencyKey: 'key-scheduled',
      );

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body['scheduledAt'], '2027-01-05T15:30:00.000Z');
    });

    test('без scheduledAt поле отсутствует (= заказ сейчас)', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.create(
        tenantSlug: 'demo-shaurma',
        cart: Cart(tenantSlug: 'demo-shaurma', lines: <CartLine>[]),
        params: const CheckoutParams(
          channel: OrderChannel.pickup,
          customerName: 'Гость',
          customerPhone: '+79001234567',
        ),
        idempotencyKey: 'key-asap',
      );

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body.containsKey('scheduledAt'), isFalse);
    });

    test('координаты доставки из геоподсказки идут в deliveryAddress', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.create(
        tenantSlug: 'demo-shaurma',
        cart: Cart(tenantSlug: 'demo-shaurma', lines: <CartLine>[]),
        params: const CheckoutParams(
          channel: OrderChannel.delivery,
          customerName: 'Гость',
          customerPhone: '+79001234567',
          deliveryAddress: 'Москва, Тверская, 1',
          deliveryLat: 55.7573,
          deliveryLon: 37.6156,
        ),
        idempotencyKey: 'key-geo',
      );

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body['deliveryAddress'], <String, dynamic>{
        'text': 'Москва, Тверская, 1',
        'lat': 55.7573,
        'lon': 37.6156,
      });
    });

    test('адрес без координат: только text (базовый тариф)', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': _orderJson()},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.create(
        tenantSlug: 'demo-shaurma',
        cart: Cart(tenantSlug: 'demo-shaurma', lines: <CartLine>[]),
        params: const CheckoutParams(
          channel: OrderChannel.delivery,
          customerName: 'Гость',
          customerPhone: '+79001234567',
          deliveryAddress: 'ул. Ленина, 1',
        ),
        idempotencyKey: 'key-text-only',
      );

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body['deliveryAddress'], <String, dynamic>{'text': 'ул. Ленина, 1'});
    });
  });

  group('OrdersRepository.autocompleteAddress', () {
    test('GET /geo/autocomplete: q, limit и разбор подсказок', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'label': 'Москва, Тверская улица, 1',
                  'lat': 55.7573,
                  'lon': 37.6156,
                },
                // Некорректная запись — пропускается, не роняет список.
                <String, dynamic>{'label': 'Без координат'},
              ],
            },
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      final suggestions = await repo.autocompleteAddress(query: 'Тверская');

      expect(adapter.requests.single.method, 'GET');
      expect(adapter.requests.single.uri.path, '/api/v1/geo/autocomplete');
      expect(adapter.requests.single.uri.queryParameters['q'], 'Тверская');
      expect(adapter.requests.single.uri.queryParameters['limit'], '5');

      expect(suggestions, hasLength(1));
      expect(suggestions.single.label, 'Москва, Тверская улица, 1');
      expect(suggestions.single.lat, 55.7573);
      expect(suggestions.single.lon, 37.6156);
    });

    test('пустой ответ (короткий запрос/оффлайн) — пустой список', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{'data': <Map<String, dynamic>>[]},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      expect(await repo.autocompleteAddress(query: 'т'), isEmpty);
    });
  });

  group('OrdersRepository.submitOrderReview', () {
    test('POST /tenant/reviews: рейтинг, текст, имя и явный токен гостя', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{
              'data': <String, dynamic>{'id': 'review-1', 'rating': 5},
            },
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.submitOrderReview(
        'demo-shaurma',
        'order-1',
        rating: 5,
        text: 'Всё отлично!',
        customerName: 'Иван',
        guestToken: 'guest-token',
      );

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/v1/tenant/reviews');
      expect(request.headers['X-Tenant-Slug'], 'demo-shaurma');
      expect(jsonDecode(adapter.bodies.single), <String, dynamic>{
        'orderId': 'order-1',
        'rating': 5,
        'text': 'Всё отлично!',
        'customerName': 'Иван',
        'orderAccessToken': 'guest-token',
      });
    });

    test('гостевой токен без аргумента берётся из сохранённого per-order', () async {
      final tokens = await _tokens(<String, Object>{
        'sp_order_token_order-1': 'saved-token',
      });
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': <String, dynamic>{'id': 'review-1'}},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.submitOrderReview('demo-shaurma', 'order-1', rating: 4);

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body['orderAccessToken'], 'saved-token');
      expect(body.containsKey('text'), isFalse);
      expect(body.containsKey('customerName'), isFalse);
    });

    test('заказ без токена (клиент с JWT): orderAccessToken отсутствует', () async {
      final tokens = await _tokens();
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 201,
            body: <String, dynamic>{'data': <String, dynamic>{'id': 'review-1'}},
          ));
      final repo = OrdersRepository(_api(adapter), tokens);

      await repo.submitOrderReview('demo-shaurma', 'order-1', rating: 3);

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body.containsKey('orderAccessToken'), isFalse);
      expect(body['rating'], 3);
    });
  });
}