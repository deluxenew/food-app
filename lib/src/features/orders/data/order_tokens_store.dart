import '../../../core/storage/prefs_store.dart';

/// Гостевые токены заказов (customerAccessToken из POST /orders),
/// ключ `sp_order_token_<orderId>` — зеркало web-localStorage:
/// гость отслеживает/отменяет/оценивает заказ без аккаунта.
class OrderTokensStore {
  OrderTokensStore(this.store);

  final PrefsStore store;

  static String keyFor(String orderId) => 'sp_order_token_$orderId';

  String? read(String orderId) => store.getString(keyFor(orderId));

  Future<void> save(String orderId, String token) =>
      store.setString(keyFor(orderId), token);
}