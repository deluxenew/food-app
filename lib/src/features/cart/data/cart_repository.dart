import '../../../core/storage/prefs_store.dart';
import '../domain/cart.dart';

/// Персист корзин per-tenant: ключ `cart.<slug>` (зеркало web-стора
/// `stores/cart.ts` — переключение точки не теряет корзины).
class CartRepository {
  CartRepository(this.store);

  final PrefsStore store;

  static String keyFor(String tenantSlug) => 'cart.$tenantSlug';

  /// Пустая корзина точки; повреждённые данные → пустая (старт с нуля).
  Cart load(String tenantSlug) {
    final json = store.getJson(keyFor(tenantSlug));
    if (json == null) {
      return Cart(tenantSlug: tenantSlug, lines: <CartLine>[]);
    }
    final cart = Cart.fromJson(json);
    // Чужой slug в записи (повреждение) — не считаем корзиной этой точки.
    if (cart.tenantSlug != tenantSlug) {
      return Cart(tenantSlug: tenantSlug, lines: <CartLine>[]);
    }
    return cart;
  }

  Future<void> save(Cart cart) =>
      store.setJson(keyFor(cart.tenantSlug), cart.toJson());

  Future<void> clear(String tenantSlug) => store.remove(keyFor(tenantSlug));
}