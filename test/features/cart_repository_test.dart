import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/features/cart/data/cart_repository.dart';
import 'package:food_app/src/features/cart/domain/cart.dart';
import 'package:shared_preferences/shared_preferences.dart';

Cart _cartWith(String tenantSlug, String productId) =>
    Cart(tenantSlug: tenantSlug, lines: <CartLine>[]).addLine(
      productId: productId,
      name: 'Товар $productId',
      slug: 'product-$productId',
      quantity: 1,
      unitPriceCents: 25000,
      modifiers: const <CartModifier>[],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CartRepository', () {
    late PrefsStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      store = PrefsStore(await SharedPreferences.getInstance());
    });

    test('save → load: roundtrip без потерь (модификаторы, заметка)', () async {
      final repo = CartRepository(store);
      final cart = Cart(tenantSlug: 'demo', lines: <CartLine>[]).addLine(
        productId: 'p1',
        name: 'Шаурма',
        slug: 'classic',
        quantity: 2,
        unitPriceCents: 30000,
        modifiers: const <CartModifier>[
          CartModifier(
            optionId: 'opt-1',
            modifierId: 'mod-1',
            name: 'Большой',
            priceDeltaCents: 5000,
          ),
        ],
        note: 'без огурцов',
      );
      await repo.save(cart);

      final loaded = repo.load('demo');
      expect(loaded.tenantSlug, 'demo');
      expect(loaded.lines.single.quantity, 2);
      expect(loaded.lines.single.unitPriceCents, 30000);
      expect(loaded.lines.single.modifiers.single.priceDeltaCents, 5000);
      expect(loaded.lines.single.note, 'без огурцов');
      expect(loaded.subtotalCents, 60000);
    });

    test('ключ per-tenant: корзины разных точек не смешиваются', () async {
      final repo = CartRepository(store);
      await repo.save(_cartWith('alpha', 'pa'));
      await repo.save(_cartWith('beta', 'pb'));

      expect(repo.load('alpha').lines.single.productId, 'pa');
      expect(repo.load('beta').lines.single.productId, 'pb');
      expect(store.getString('cart.alpha'), isNotNull);
      expect(store.getString('cart.beta'), isNotNull);
    });

    test('повреждённые данные → пустая корзина (старт с нуля)', () async {
      await store.setString('cart.demo', 'not-json{');
      expect(CartRepository(store).load('demo').lines, isEmpty);
    });

    test('чужой tenantSlug в записи → пустая корзина', () async {
      await store.setString(
        'cart.demo',
        jsonEncode(<String, dynamic>{
          'tenantSlug': 'other-shop',
          'lines': <dynamic>[],
        }),
      );
      expect(CartRepository(store).load('demo').lines, isEmpty);
    });

    test('clear удаляет корзину точки', () async {
      final repo = CartRepository(store);
      await repo.save(_cartWith('demo', 'p1'));
      await repo.clear('demo');

      expect(repo.load('demo').isEmpty, isTrue);
      expect(store.getString('cart.demo'), isNull);
    });
  });
}