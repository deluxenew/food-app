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
import 'package:food_app/src/features/orders/presentation/screens/order_track_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Отзыв о выполненном заказе на трекинге: звёзды + текст уходят через
/// POST /tenant/reviews (гостевой токен заказа), после успеха — «спасибо».
/// Интеграционный виджет-тест с реальным OrderTrackController/OrdersRepository.

Map<String, dynamic> _completedOrderJson() => <String, dynamic>{
      'id': 'order-1',
      'orderNumber': 42,
      'status': 'COMPLETED',
      'orderType': 'TAKEAWAY',
      'items': <Map<String, dynamic>>[],
      'subtotal': '500.00',
      'discount': '0.00',
      'deliveryFee': '0.00',
      'total': '500.00',
      'version': 1,
      'customerName': 'Иван',
      'customerPhone': '+79001234567',
      'customerAccessToken': 'guest-token',
    };

FakeHttpClientAdapter _adapter() {
  return FakeHttpClientAdapter((options) {
    final path = options.uri.path;
    if (path == '/api/v1/orders/order-1') {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _completedOrderJson()},
      );
    }
    if (path == '/api/v1/tenant/orders/order-1/rating') {
      // Старый флоу оценок: отзыв ещё не оставлен.
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': <String, dynamic>{}},
      );
    }
    if (path == '/api/v1/tenant/reviews' && options.method == 'POST') {
      return FakeResponse(
        statusCode: 201,
        body: <String, dynamic>{
          'data': <String, dynamic>{'id': 'review-1', 'rating': 4},
        },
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

Future<ProviderContainer> _container(FakeHttpClientAdapter adapter) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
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
  return container;
}

void main() {
  testWidgets('отзыв с текстом: POST /tenant/reviews с токеном гостя',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _adapter();
    final container = await _container(adapter);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const OrderTrackScreen(
            orderId: 'order-1',
            tenantSlug: 'demo-shaurma',
            guestToken: 'guest-token',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(OrderTrackScreen)),
    );

    // Карточка отзыва на выполненном заказе: звёзды (5 по умолчанию) + текст.
    expect(find.text(l10n.rateOrderTitle), findsOneWidget);
    expect(_fieldByLabel(l10n.reviewTextLabel), findsOneWidget);

    await tester.enterText(_fieldByLabel(l10n.reviewTextLabel), 'Всё отлично!');
    await tester.pump();

    final submitButton = find.text(l10n.rateSubmitButton);
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    // Отзыв ушёл через новый эндпоинт: orderId, рейтинг, текст, имя, токен.
    final reviewIndex = adapter.requests.lastIndexWhere(
      (request) =>
          request.method == 'POST' && request.uri.path == '/api/v1/tenant/reviews',
    );
    expect(reviewIndex, greaterThanOrEqualTo(0),
        reason: 'POST /tenant/reviews не был сделан');
    expect(jsonDecode(adapter.bodies[reviewIndex]), <String, dynamic>{
      'orderId': 'order-1',
      'rating': 5,
      'text': 'Всё отлично!',
      'customerName': 'Иван',
      'orderAccessToken': 'guest-token',
    });

    // Успех: карточка заменена благодарностью, повторной отправки нет.
    expect(find.text(l10n.ratingThanks), findsOneWidget);
    expect(find.text(l10n.rateOrderTitle), findsNothing);
  });

  testWidgets('отзыв без текста: поле text не отправляется',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final adapter = _adapter();
    final container = await _container(adapter);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const OrderTrackScreen(
            orderId: 'order-1',
            tenantSlug: 'demo-shaurma',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = AppLocalizations.of(
      tester.element(find.byType(OrderTrackScreen)),
    );

    final submitButton = find.text(l10n.rateSubmitButton);
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    final reviewIndex = adapter.requests.lastIndexWhere(
      (request) =>
          request.method == 'POST' && request.uri.path == '/api/v1/tenant/reviews',
    );
    expect(reviewIndex, greaterThanOrEqualTo(0));
    final body = jsonDecode(adapter.bodies[reviewIndex]) as Map<String, dynamic>;
    expect(body.containsKey('text'), isFalse);
    expect(body.containsKey('orderAccessToken'), isFalse,
        reason: 'нет гостевого токена — заказ с JWT/сохранённым токеном');
    expect(body['rating'], 5);
  });
}