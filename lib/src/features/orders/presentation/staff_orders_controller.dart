import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/network/api_error.dart';
import '../data/orders_repository.dart';
import '../domain/order.dart';

class StaffOrdersState {
  const StaffOrdersState({
    this.orders = const <Order>[],
    this.page = 1,
    this.totalPages = 1,
    this.total = 0,
    this.statusFilter,
    this.loading = false,
    this.error,

    /// 409 при переходе статуса: заказ изменился — показать «обновите список».
    this.versionConflict = false,
  });

  final List<Order> orders;
  final int page;
  final int totalPages;
  final int total;
  final OrderStatus? statusFilter;
  final bool loading;
  final String? error;
  final bool versionConflict;
}

/// Очередь заказов точки (персонал): server-driven пагинация,
/// переходы статуса с оптимистичной блокировкой (version).
class StaffOrdersController extends StateNotifier<StaffOrdersState> {
  StaffOrdersController(this.repository) : super(const StaffOrdersState());

  final OrdersRepository repository;

  Future<void> load(String tenantSlug, {int page = 1}) async {
    state = StaffOrdersState(
      orders: state.orders,
      page: state.page,
      totalPages: state.totalPages,
      total: state.total,
      statusFilter: state.statusFilter,
      loading: true,
    );
    try {
      final result = await repository.listPage(
        tenantSlug,
        status: state.statusFilter,
        page: page,
      );
      state = StaffOrdersState(
        orders: result.orders,
        page: result.page,
        totalPages: result.totalPages,
        total: result.total,
        statusFilter: state.statusFilter,
      );
    } catch (error) {
      state = StaffOrdersState(
        orders: state.orders,
        page: state.page,
        totalPages: state.totalPages,
        total: state.total,
        statusFilter: state.statusFilter,
        error: ApiError.from(error).message,
      );
    }
  }

  Future<void> setStatusFilter(String tenantSlug, OrderStatus? status) async {
    state = StaffOrdersState(statusFilter: status, loading: state.loading);
    await load(tenantSlug, page: 1);
  }

  /// «Далее»: следующий статус по transition-машине (доставка — через
  /// DELIVERING, самовывоз — READY → COMPLETED). 409 → versionConflict.
  Future<bool> advance(String tenantSlug, Order order) async {
    final next = order.status.nextStatus(
      isDelivery: order.channel == OrderChannel.delivery,
    );
    if (next == null) {
      return false;
    }
    return _mutate(tenantSlug, order, () async {
      await repository.updateStatus(tenantSlug, order.id, next, order.version);
    });
  }

  /// Отмена персоналом (отдельный эндпоинт /orders/:id/cancel).
  Future<bool> cancel(String tenantSlug, Order order) async {
    if (!order.status.isActive) {
      return false;
    }
    return _mutate(tenantSlug, order, () async {
      await repository.cancelByStaff(tenantSlug, order.id, order.version);
    });
  }

  Future<bool> _mutate(
    String tenantSlug,
    Order order,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      await load(tenantSlug, page: state.page);
      return true;
    } on Object catch (error) {
      if (ApiError.from(error).isConflict) {
        state = StaffOrdersState(
          orders: state.orders,
          page: state.page,
          totalPages: state.totalPages,
          total: state.total,
          statusFilter: state.statusFilter,
          versionConflict: true,
        );
      }
      return false;
    }
  }

  /// Сброс баннера конфликта (после перезагрузки списка).
  void clearConflict() {
    if (state.versionConflict) {
      state = StaffOrdersState(
        orders: state.orders,
        page: state.page,
        totalPages: state.totalPages,
        total: state.total,
        statusFilter: state.statusFilter,
      );
    }
  }
}

final staffOrdersControllerProvider =
    StateNotifierProvider<StaffOrdersController, StaffOrdersState>((ref) {
  return StaffOrdersController(ref.watch(ordersRepositoryProvider));
});