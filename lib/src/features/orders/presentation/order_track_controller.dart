import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/network/api_error.dart';
import '../data/orders_repository.dart';
import '../domain/order.dart';

/// Аргументы family-контроллера трекинга заказа.
class OrderTrackArgs {
  const OrderTrackArgs({
    required this.orderId,
    required this.tenantSlug,
    this.guestToken,
  });

  final String orderId;
  final String tenantSlug;
  final String? guestToken;

  @override
  bool operator ==(Object other) =>
      other is OrderTrackArgs &&
      other.orderId == orderId &&
      other.tenantSlug == tenantSlug &&
      other.guestToken == guestToken;

  @override
  int get hashCode => Object.hash(orderId, tenantSlug, guestToken);
}

class OrderTrackState {
  const OrderTrackState({
    this.order,
    this.loading = false,
    this.error,
    this.rated = false,
    this.rating,
  });

  final Order? order;
  final bool loading;
  final String? error;

  /// Оценка уже отправлена в этой сессии экрана.
  final bool rated;
  final int? rating;
}

/// Результат отмены клиентом: ok + сообщение backend для снакбара.
class CancelResult {
  const CancelResult({required this.ok, this.message});

  final bool ok;
  final String? message;
}

/// Трекинг одного заказа: гость (?token=) или авторизованный клиент.
/// Загружается сразу при создании контроллера.
class OrderTrackController extends StateNotifier<OrderTrackState> {
  OrderTrackController(this.repository, this.args)
      : super(const OrderTrackState(loading: true)) {
    load();
    _loadExistingRating();
  }

  final OrdersRepository repository;
  final OrderTrackArgs args;

  Future<void> load() async {
    state = OrderTrackState(
      order: state.order,
      loading: true,
      error: null,
      rated: state.rated,
      rating: state.rating,
    );
    try {
      final order = await repository.getById(
        args.tenantSlug,
        args.orderId,
        guestToken: args.guestToken,
      );
      state = OrderTrackState(
        order: order,
        rated: state.rated,
        rating: state.rating,
      );
    } catch (error) {
      state = OrderTrackState(
        order: state.order,
        error: ApiError.from(error).message,
        rated: state.rated,
        rating: state.rating,
      );
    }
  }

  Future<void> _loadExistingRating() async {
    try {
      final rating = await repository.getOrderRating(args.tenantSlug, args.orderId);
      if (rating != null) {
        state = OrderTrackState(
          order: state.order,
          loading: state.loading,
          error: state.error,
          rated: true,
          rating: rating,
        );
      }
    } catch (_) {
      // Оценка не критична для экрана трекинга.
    }
  }

  /// Отмена клиентом (гость — с токеном; активные статусы).
  /// При отказе backend возвращает его сообщение (например, «Окно отмены
  /// истекло») — UI не должен маскировать его общим «недоступно».
  Future<CancelResult> cancel(String reason) async {
    final order = state.order;
    if (order == null || !order.status.cancellableByCustomer) {
      return const CancelResult(ok: false);
    }
    try {
      final updated = await repository.cancelByCustomer(
        args.tenantSlug,
        order.id,
        reason,
        version: order.version,
        guestToken: args.guestToken,
      );
      state = OrderTrackState(
        order: updated,
        rated: state.rated,
        rating: state.rating,
      );
      return const CancelResult(ok: true);
    } catch (error) {
      return CancelResult(ok: false, message: ApiError.from(error).message);
    }
  }

  /// Отзыв о выполненном заказе: 1–5 звёзд + необязательный текст.
  /// Идёт через `POST /tenant/reviews` (лента отзывов точки); гостевой
  /// токен подставляется репозиторием (аргумент или сохранённый per-order).
  Future<bool> rate(int stars, {String? text}) async {
    final order = state.order;
    if (order == null) {
      return false;
    }
    try {
      await repository.submitOrderReview(
        args.tenantSlug,
        order.id,
        rating: stars,
        text: text,
        customerName: order.customerName,
        guestToken: args.guestToken,
      );
      state = OrderTrackState(
        order: order,
        rated: true,
        rating: stars,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

final orderTrackControllerProvider = StateNotifierProvider.family<
    OrderTrackController, OrderTrackState, OrderTrackArgs>((ref, args) {
  return OrderTrackController(ref.watch(ordersRepositoryProvider), args);
});