import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/features/cart/domain/cart.dart';

const _modifiers = <CartModifier>[
  CartModifier(optionId: 'opt-1', modifierId: 'mod-1', name: 'Размер: большой', priceDeltaCents: 5000),
];

void main() {
  group('Cart.addLine — слияние позиций', () {
    test('одинаковый товар сливается, количество суммируется', () {
      final cart = Cart(tenantSlug: 'demo', lines: <CartLine>[])
          .addLine(
            productId: 'p1',
            name: 'Шаурма',
            slug: 'shawarma',
            quantity: 1,
            unitPriceCents: 25000,
            modifiers: _modifiers,
          )
          .addLine(
            productId: 'p1',
            name: 'Шаурма',
            slug: 'shawarma',
            quantity: 2,
            unitPriceCents: 25000,
            modifiers: _modifiers,
          );
      expect(cart.lines.length, 1);
      expect(cart.lines.single.quantity, 3);
    });

    test('разные модификаторы → разные позиции', () {
      final cart = Cart(tenantSlug: 'demo', lines: <CartLine>[])
          .addLine(
            productId: 'p1',
            name: 'Шаурма',
            slug: 'shawarma',
            quantity: 1,
            unitPriceCents: 25000,
            modifiers: _modifiers,
          )
          .addLine(
            productId: 'p1',
            name: 'Шаурма',
            slug: 'shawarma',
            quantity: 1,
            unitPriceCents: 20000,
            modifiers: <CartModifier>[],
          );
      expect(cart.lines.length, 2);
    });

    test('разная заметка → разные позиции', () {
      final cart = Cart(tenantSlug: 'demo', lines: <CartLine>[])
          .addLine(
            productId: 'p1',
            name: 'Шаурма',
            slug: 'shawarma',
            quantity: 1,
            unitPriceCents: 25000,
            modifiers: <CartModifier>[],
            note: 'без лука',
          )
          .addLine(
            productId: 'p1',
            name: 'Шаурма',
            slug: 'shawarma',
            quantity: 1,
            unitPriceCents: 25000,
            modifiers: <CartModifier>[],
            note: 'острое',
          );
      expect(cart.lines.length, 2);
    });
  });

  group('Cart.setQuantity', () {
    test('quantity <= 0 удаляет позицию', () {
      final cart = Cart(tenantSlug: 'demo', lines: <CartLine>[])
          .addLine(
            productId: 'p1',
            name: 'Шаурма',
            slug: 'shawarma',
            quantity: 2,
            unitPriceCents: 25000,
            modifiers: <CartModifier>[],
          );
      final lineId = cart.lines.single.lineId;
      expect(cart.setQuantity(lineId, 0).lines, isEmpty);
      expect(cart.setQuantity(lineId, 5).lines.single.quantity, 5);
    });
  });

  group('Cart суммы', () {
    test('subtotal и itemCount', () {
      final cart = Cart(tenantSlug: 'demo', lines: <CartLine>[])
          .addLine(
            productId: 'p1',
            name: 'A',
            slug: 'a',
            quantity: 2,
            unitPriceCents: 25050,
            modifiers: <CartModifier>[],
          )
          .addLine(
            productId: 'p2',
            name: 'B',
            slug: 'b',
            quantity: 1,
            unitPriceCents: 9900,
            modifiers: <CartModifier>[],
          );
      expect(cart.itemCount, 3);
      expect(cart.subtotalCents, 25050 * 2 + 9900);
    });
  });

  group('Cart json roundtrip', () {
    test('сохранение/загрузка без потерь', () {
      final cart = Cart(tenantSlug: 'demo', lines: <CartLine>[])
          .addLine(
            productId: 'p1',
            name: 'Шаурма',
            slug: 'shawarma',
            quantity: 2,
            unitPriceCents: 30000,
            modifiers: _modifiers,
            note: 'без огурцов',
          );
      final restored = Cart.fromJson(cart.toJson());
      expect(restored.tenantSlug, 'demo');
      expect(restored.lines.single.quantity, 2);
      expect(restored.lines.single.unitPriceCents, 30000);
      expect(restored.lines.single.modifiers.single.priceDeltaCents, 5000);
      expect(restored.lines.single.note, 'без огурцов');
      expect(restored.subtotalCents, cart.subtotalCents);
    });
  });
}