import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../data/cart_repository.dart';
import '../domain/cart.dart';

/// Корзина текущей точки. При смене точки — перезагрузка per-tenant
/// записи (корзины не смешиваются, как на web).
class CartController extends StateNotifier<Cart> {
  CartController(this.repository)
      : super(Cart(tenantSlug: '', lines: <CartLine>[]));

  final CartRepository repository;

  void loadFor(String tenantSlug) {
    if (state.tenantSlug == tenantSlug && state.lines.isNotEmpty) {
      return;
    }
    if (state.tenantSlug != tenantSlug) {
      state = repository.load(tenantSlug);
    }
  }

  Future<void> addLine({
    required String productId,
    required String name,
    required String slug,
    required int quantity,
    required int unitPriceCents,
    required List<CartModifier> modifiers,
    String? imageUrl,
    String? note,
  }) async {
    state = state.addLine(
      productId: productId,
      name: name,
      slug: slug,
      quantity: quantity,
      unitPriceCents: unitPriceCents,
      modifiers: modifiers,
      imageUrl: imageUrl,
      note: note,
    );
    await repository.save(state);
  }

  Future<void> setQuantity(String lineId, int quantity) async {
    state = state.setQuantity(lineId, quantity);
    await repository.save(state);
  }

  Future<void> setNote(String? note) async {
    state = state.copyWith(note: note);
    await repository.save(state);
  }

  Future<void> clear() async {
    state = state.clearLines();
    await repository.clear(state.tenantSlug);
  }
}

final cartControllerProvider =
    StateNotifierProvider<CartController, Cart>((ref) {
  return CartController(ref.watch(cartRepositoryProvider));
});