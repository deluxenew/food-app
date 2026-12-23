import 'package:flutter/material.dart';

import '../core/l10n/generated/app_localizations.dart';
import '../features/orders/domain/order.dart';

/// Русский лейбл статуса заказа (ARB-ключи по статусу backend).
String orderStatusLabel(AppLocalizations l10n, OrderStatus status) {
  switch (status) {
    case OrderStatus.created:
      return l10n.orderStatusCreated;
    case OrderStatus.confirmed:
      return l10n.orderStatusConfirmed;
    case OrderStatus.cooking:
      return l10n.orderStatusCooking;
    case OrderStatus.ready:
      return l10n.orderStatusReady;
    case OrderStatus.delivering:
      return l10n.orderStatusDelivering;
    case OrderStatus.completed:
      return l10n.orderStatusCompleted;
    case OrderStatus.cancelled:
      return l10n.orderStatusCancelled;
  }
}

/// Цвет статуса: активная цепочка — тёплая палитра, терминалы — зелёный/красный.
Color orderStatusColor(OrderStatus status) {
  switch (status) {
    case OrderStatus.created:
      return const Color(0xFF78909C);
    case OrderStatus.confirmed:
      return const Color(0xFF1E88E5);
    case OrderStatus.cooking:
      return const Color(0xFFFB8C00);
    case OrderStatus.ready:
      return const Color(0xFF43A047);
    case OrderStatus.delivering:
      return const Color(0xFF00897B);
    case OrderStatus.completed:
      return const Color(0xFF2E7D32);
    case OrderStatus.cancelled:
      return const Color(0xFFE53935);
  }
}

/// Чип статуса заказа.
class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({required this.status, this.compact = false, super.key});

  final OrderStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = orderStatusColor(status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        orderStatusLabel(l10n, status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: compact ? 12 : 13,
        ),
      ),
    );
  }
}