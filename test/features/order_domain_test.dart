import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/features/orders/domain/order.dart';
import 'package:food_app/src/core/utils/money.dart';

Map<String, dynamic> _orderJson() => <String, dynamic>{
      'id': 'order-1',
      'orderNumber': 42,
      'status': 'COOKING',
      'orderType': 'DELIVERY',
      'items': <Map<String, dynamic>>[
        <String, dynamic>{
          'productId': 'p1',
          'name': 'Шаурма',
          'quantity': 2,
          'unitPrice': '250.00',
          'comment': 'без лука',
        },
      ],
      'subtotal': '500.00',
      'discount': '0.00',
      'deliveryFee': '150.00',
      'total': '650.00',
      'version': 3,
      'createdAt': '2026-12-23T10:00:00.000Z',
      'customerAccessToken': 'guest-token',
      'customerName': 'Гость',
      'customerPhone': '+79001234567',
      'deliveryAddress': <String, dynamic>{'text': 'ул. Ленина, 1'},
    };

void main() {
  group('Order.fromJson', () {
    test('рубли-строки → копейки, deliveryAddress JSONB → текст', () {
      final order = Order.fromJson(_orderJson(), tenantSlug: 'demo');
      expect(order.number, 42);
      expect(order.status, OrderStatus.cooking);
      expect(order.channel, OrderChannel.delivery);
      expect(order.items.single.unitPriceCents, 25000);
      expect(order.items.single.lineTotalCents, 50000);
      expect(order.items.single.note, 'без лука');
      expect(order.subtotalCents, 50000);
      expect(order.deliveryFeeCents, 15000);
      expect(order.totalCents, 65000);
      expect(order.version, 3);
      expect(order.customerAccessToken, 'guest-token');
      expect(order.deliveryAddress, 'ул. Ленина, 1');
    });

    test('T07: scheduledAt/tableId/tableLabel/promoCode парсятся из ответа', () {
      final json = _orderJson()
        ..['scheduledAt'] = '2026-12-23T12:00:00.000Z'
        ..['tableId'] = 'tbl-1'
        ..['tableLabel'] = 'Стол 7'
        ..['promoCode'] = 'SHAWARMA10';
      final order = Order.fromJson(json, tenantSlug: 'demo');
      expect(order.scheduledAt, '2026-12-23T12:00:00.000Z');
      expect(order.tableId, 'tbl-1');
      expect(order.tableLabel, 'Стол 7');
      expect(order.promoCode, 'SHAWARMA10');
    });

    test('T07: старый backend без полей → null (не роняет парсинг)', () {
      final order = Order.fromJson(_orderJson(), tenantSlug: 'demo');
      expect(order.scheduledAt, isNull);
      expect(order.tableId, isNull);
      expect(order.tableLabel, isNull);
      expect(order.promoCode, isNull);
    });

    test('пустой/битый json не роняет парсинг', () {
      final order = Order.fromJson(<String, dynamic>{}, tenantSlug: 'demo');
      expect(order.number, 0);
      expect(order.status, OrderStatus.created);
      expect(order.totalCents, 0);
      expect(order.items, isEmpty);
    });
  });

  group('OrderStatus.nextStatus (transition-машина)', () {
    test('самовывоз: READY → COMPLETED', () {
      expect(OrderStatus.created.nextStatus(isDelivery: false), OrderStatus.confirmed);
      expect(OrderStatus.confirmed.nextStatus(isDelivery: false), OrderStatus.cooking);
      expect(OrderStatus.cooking.nextStatus(isDelivery: false), OrderStatus.ready);
      expect(OrderStatus.ready.nextStatus(isDelivery: false), OrderStatus.completed);
    });

    test('доставка: READY → DELIVERING → COMPLETED', () {
      expect(OrderStatus.ready.nextStatus(isDelivery: true), OrderStatus.delivering);
      expect(OrderStatus.delivering.nextStatus(isDelivery: true), OrderStatus.completed);
    });

    test('терминалы → null', () {
      expect(OrderStatus.completed.nextStatus(isDelivery: false), isNull);
      expect(OrderStatus.cancelled.nextStatus(isDelivery: false), isNull);
    });

    test('isActive: активная цепочка до READY включительно + delivering', () {
      expect(OrderStatus.created.isActive, isTrue);
      expect(OrderStatus.ready.isActive, isTrue);
      expect(OrderStatus.delivering.isActive, isTrue);
      expect(OrderStatus.completed.isActive, isFalse);
      expect(OrderStatus.cancelled.isActive, isFalse);
      expect(OrderStatus.completed.cancellableByCustomer, isFalse);
    });
  });

  group('addressTextFrom', () {
    test('строка, map с text, null', () {
      expect(addressTextFrom('ул. Ленина'), 'ул. Ленина');
      expect(addressTextFrom(<String, dynamic>{'text': 'пр. Мира'}), 'пр. Мира');
      expect(addressTextFrom(null), isNull);
      expect(addressTextFrom(<String, dynamic>{'lat': 55.0}), isNull);
    });
  });

  group('Money в контексте заказа', () {
    test('сумма позиций совпадает с subtotal', () {
      final order = Order.fromJson(_orderJson(), tenantSlug: 'demo');
      final itemsSum =
          order.items.fold(0, (sum, item) => sum + item.lineTotalCents);
      expect(itemsSum, order.subtotalCents);
      expect(Money.format(order.totalCents), contains('650'));
    });
  });
}