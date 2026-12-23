import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/network/api_error.dart';
import '../../../core/utils/uuid.dart';
import '../../cart/domain/cart.dart';
import '../data/orders_repository.dart';
import '../data/saved_orders_store.dart';
import '../domain/order.dart';

class CheckoutState {
  const CheckoutState({
    this.channel = OrderChannel.pickup,
    this.name = '',
    this.phone = '',
    this.address = '',
    this.note = '',
    this.submitting = false,
    this.error,
    this.placedOrder,
  });

  final OrderChannel channel;
  final String name;
  final String phone;
  final String address;
  final String note;
  final bool submitting;
  final String? error;

  /// Заказ после успешного оформления (экран успеха → трекинг).
  final Order? placedOrder;

  bool get canSubmit => !submitting;

  CheckoutState copyWith({
    OrderChannel? channel,
    String? name,
    String? phone,
    String? address,
    String? note,
    bool? submitting,
    String? error,
    Order? placedOrder,
  }) {
    return CheckoutState(
      channel: channel ?? this.channel,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      note: note ?? this.note,
      submitting: submitting ?? this.submitting,
      error: error,
      placedOrder: placedOrder ?? this.placedOrder,
    );
  }
}

class CheckoutController extends StateNotifier<CheckoutState> {
  CheckoutController(this.repository, this.savedOrders)
      : super(const CheckoutState());

  final OrdersRepository repository;
  final SavedOrdersStore savedOrders;

  /// Idempotency-Key одной попытки оформления: при ретрае сети с той же
  /// корзиной backend вернёт тот же заказ, а не дубль. Сбрасывается после
  /// успеха (resetAttempt) — новая попытка получает новый ключ.
  String? _idempotencyKey;

  void setChannel(OrderChannel channel) {
    state = state.copyWith(channel: channel);
  }

  void setName(String value) => state = state.copyWith(name: value);
  void setPhone(String value) => state = state.copyWith(phone: value);
  void setAddress(String value) => state = state.copyWith(address: value);
  void setNote(String value) => state = state.copyWith(note: value);

  /// Обязательные поля: имя + телефон; при доставке — адрес.
  bool get fieldsValid {
    if (state.name.trim().isEmpty || state.phone.trim().isEmpty) {
      return false;
    }
    if (state.channel == OrderChannel.delivery && state.address.trim().isEmpty) {
      return false;
    }
    return true;
  }

  Future<Order> placeOrder({
    required String tenantSlug,
    required Cart cart,
  }) async {
    state = state.copyWith(submitting: true, error: null);
    try {
      final key = _idempotencyKey ??= uuidV4();
      final order = await repository.create(
        tenantSlug: tenantSlug,
        cart: cart,
        params: CheckoutParams(
          channel: state.channel,
          customerName: state.name.trim(),
          customerPhone: state.phone.trim(),
          deliveryAddress: state.address.trim(),
          note: state.note.trim(),
        ),
        idempotencyKey: key,
      );
      await savedOrders.append(SavedOrder(
        id: order.id,
        number: order.number,
        tenantSlug: tenantSlug,
        createdAt: order.createdAt,
        totalCents: order.totalCents,
        guestToken: order.customerAccessToken,
      ));
      _idempotencyKey = null;
      state = state.copyWith(submitting: false, placedOrder: order);
      return order;
    } catch (error) {
      state = state.copyWith(submitting: false, error: ApiError.from(error).message);
      rethrow;
    }
  }

  /// Попытка завершена (успех) — следующая попытка получит новый ключ.
  void resetAttempt() => _idempotencyKey = null;
}

final checkoutControllerProvider =
    StateNotifierProvider<CheckoutController, CheckoutState>((ref) {
  return CheckoutController(
    ref.watch(ordersRepositoryProvider),
    ref.watch(savedOrdersStoreProvider),
  );
});