import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/network/api_error.dart';
import '../../../core/utils/uuid.dart';
import '../../cart/domain/cart.dart';
import '../data/orders_repository.dart';
import '../data/saved_orders_store.dart';
import '../domain/order.dart';

/// Статус блока промокода в checkout.
enum PromoStatus { idle, loading, applied, error }

/// Состояние промокода: после успеха храним канонический код и скидку
/// (копейки) для локальной оценки итога. Ошибка валидации (422) хранит
/// русское сообщение backend для показа в блоке промокода.
class PromoState {
  const PromoState({
    this.status = PromoStatus.idle,
    this.appliedCode,
    this.discountKopecks = 0,
    this.errorMessage,
  });

  final PromoStatus status;

  /// Канонический код из успешного ответа validate.
  final String? appliedCode;
  final int discountKopecks;
  final String? errorMessage;

  bool get isApplied =>
      status == PromoStatus.applied &&
      appliedCode != null &&
      appliedCode!.isNotEmpty;
}

class CheckoutState {
  const CheckoutState({
    this.channel = OrderChannel.pickup,
    this.name = '',
    this.phone = '',
    this.address = '',
    this.addressLat,
    this.addressLon,
    this.note = '',
    this.submitting = false,
    this.error,
    this.placedOrder,
    this.promo = const PromoState(),
    this.scheduledAt,
  });

  final OrderChannel channel;
  final String name;
  final String phone;
  final String address;

  /// Координаты адреса из геоподсказки (null — адрес введён вручную).
  final double? addressLat;
  final double? addressLon;
  final String note;
  final bool submitting;
  final String? error;

  /// Заказ после успешного оформления (экран успеха → трекинг).
  final Order? placedOrder;

  /// Промокод и локальная оценка скидки.
  final PromoState promo;

  /// Предзаказ ко времени; null = «как можно скорее».
  final DateTime? scheduledAt;

  bool get canSubmit => !submitting;

  CheckoutState copyWith({
    OrderChannel? channel,
    String? name,
    String? phone,
    String? address,
    double? addressLat,
    double? addressLon,
    String? note,
    bool? submitting,
    String? error,
    Order? placedOrder,
    PromoState? promo,
    DateTime? scheduledAt,
    bool clearScheduled = false,
    bool clearAddressCoords = false,
  }) {
    return CheckoutState(
      channel: channel ?? this.channel,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      addressLat: clearAddressCoords ? null : (addressLat ?? this.addressLat),
      addressLon: clearAddressCoords ? null : (addressLon ?? this.addressLon),
      note: note ?? this.note,
      submitting: submitting ?? this.submitting,
      error: error,
      placedOrder: placedOrder ?? this.placedOrder,
      promo: promo ?? this.promo,
      scheduledAt: clearScheduled ? null : (scheduledAt ?? this.scheduledAt),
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

  /// Ручной ввод адреса: координаты сбрасываются (текст больше не совпадает
  /// с выбранной подсказкой). Выбор из подсказки ставит текст + координаты.
  void setAddress(String value) => state = state.copyWith(
        address: value,
        clearAddressCoords: true,
      );
  void setNote(String value) => state = state.copyWith(note: value);

  /// Время предзаказа: null — «как можно скорее» (scheduledAt отсутствует).
  void setScheduledAt(DateTime? value) {
    state = value == null
        ? state.copyWith(clearScheduled: true)
        : state.copyWith(scheduledAt: value);
  }

  /// Координаты адреса из геоподсказки; null — адрес введён вручную.
  void setAddressCoords({double? lat, double? lon}) {
    state = lat == null || lon == null
        ? state.copyWith(clearAddressCoords: true)
        : state.copyWith(addressLat: lat, addressLon: lon);
  }

  /// Проверка промокода через backend. Суммы — текущая оценка экрана
  /// (подытог корзины и известная базовая плата за доставку); для заказа
  /// backend пересчитает скидку сам. Ошибку 422 не пробрасываем в UI-эффект:
  /// она лежит в [PromoState.errorMessage] и показывается прямо в блоке.
  Future<void> applyPromo({
    required String code,
    required int subtotalKopecks,
    required int deliveryFeeKopecks,
  }) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty || state.promo.status == PromoStatus.loading) {
      return;
    }
    state = state.copyWith(
      promo: const PromoState(status: PromoStatus.loading),
    );
    try {
      final quote = await repository.validatePromo(
        code: trimmed,
        subtotalKopecks: subtotalKopecks,
        deliveryFeeKopecks: deliveryFeeKopecks,
      );
      state = state.copyWith(
        promo: PromoState(
          status: PromoStatus.applied,
          appliedCode: quote.code,
          discountKopecks: quote.discountKopecks,
        ),
      );
    } catch (error) {
      state = state.copyWith(
        promo: PromoState(
          status: PromoStatus.error,
          errorMessage: ApiError.from(error).message,
        ),
      );
    }
  }

  /// Снять применённый промокод и вернуться к режиму ввода.
  void removePromo() {
    if (state.promo.status == PromoStatus.loading) {
      return;
    }
    state = state.copyWith(promo: const PromoState());
  }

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
          deliveryLat: state.addressLat,
          deliveryLon: state.addressLon,
          note: state.note.trim(),
          promoCode: state.promo.appliedCode,
          scheduledAt: state.scheduledAt,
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
      // Промокод уже использован в созданном заказе — сбрасываем блок,
      // чтобы повторный вход в checkout не показывал устаревшую скидку.
      state = state.copyWith(
        submitting: false,
        placedOrder: order,
        promo: const PromoState(),
      );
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