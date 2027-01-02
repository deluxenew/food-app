import '../../../core/utils/money.dart';

/// Статусы заказа backend (`order_status` enum как есть).
/// Переходы (backend order-state-machine): CREATED → CONFIRMED → COOKING →
/// READY → (DELIVERING) → COMPLETED; CANCELLED — терминальный из любого
/// активного статуса.
enum OrderStatus {
  created('CREATED'),
  confirmed('CONFIRMED'),
  cooking('COOKING'),
  ready('READY'),
  delivering('DELIVERING'),
  completed('COMPLETED'),
  cancelled('CANCELLED');

  const OrderStatus(this.apiValue);

  final String apiValue;

  static OrderStatus fromApi(String? value) {
    return OrderStatus.values.firstWhere(
      (status) => status.apiValue == value,
      orElse: () => OrderStatus.created,
    );
  }

  /// Заказ в работе (участвует в очереди/доставке).
  bool get isActive =>
      this == OrderStatus.created ||
      this == OrderStatus.confirmed ||
      this == OrderStatus.cooking ||
      this == OrderStatus.ready ||
      this == OrderStatus.delivering;

  /// Клиент может отменить (backend cancel-by-customer — активные статусы).
  bool get cancellableByCustomer => isActive;

  /// Следующий статус для кнопки «Далее» у персонала (зеркало transition-машины):
  /// доставка проходит через DELIVERING, самовывоз — сразу в COMPLETED.
  OrderStatus? nextStatus({required bool isDelivery}) {
    switch (this) {
      case OrderStatus.created:
        return OrderStatus.confirmed;
      case OrderStatus.confirmed:
        return OrderStatus.cooking;
      case OrderStatus.cooking:
        return OrderStatus.ready;
      case OrderStatus.ready:
        return isDelivery ? OrderStatus.delivering : OrderStatus.completed;
      case OrderStatus.delivering:
        return OrderStatus.completed;
      case OrderStatus.completed:
      case OrderStatus.cancelled:
        return null;
    }
  }
}

/// Канал заказа: backend orderType (TAKEAWAY / DELIVERY).
enum OrderChannel {
  pickup('TAKEAWAY'),
  delivery('DELIVERY');

  const OrderChannel(this.apiValue);

  final String apiValue;

  static OrderChannel fromApi(String? value) {
    return value == 'DELIVERY' ? OrderChannel.delivery : OrderChannel.pickup;
  }
}

class OrderItem {
  const OrderItem({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPriceCents,
    this.note,
  });

  final String productId;
  final String name;
  final int quantity;
  final int unitPriceCents;

  /// Заметка к позиции (backend comment).
  final String? note;

  int get lineTotalCents => unitPriceCents * quantity;

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
        productId: json['productId'] as String? ?? '',
        name: json['name'] as String? ?? '',
        quantity: json['quantity'] is int ? json['quantity'] as int : 1,
        unitPriceCents: Money.tryParse(json['unitPrice'] as String?) ?? 0,
        note: json['comment'] as String?,
      );
}

/// JSONB deliveryAddress backend → текст (лат/лон витрине не нужны).
String? addressTextFrom(Object? raw) {
  if (raw is String) {
    return raw.isEmpty ? null : raw;
  }
  if (raw is Map) {
    final text = raw['text'];
    if (text is String && text.isNotEmpty) {
      return text;
    }
  }
  return null;
}

class Order {
  const Order({
    required this.id,
    required this.tenantSlug,
    required this.number,
    required this.status,
    required this.channel,
    required this.items,
    required this.subtotalCents,
    required this.discountCents,
    required this.deliveryFeeCents,
    required this.totalCents,
    required this.version,
    required this.createdAt,
    this.customerAccessToken,
    this.customerName,
    this.customerPhone,
    this.deliveryAddress,
    this.note,
    this.scheduledAt,
    this.tableId,
    this.tableLabel,
    this.promoCode,
  });

  final String id;
  final String tenantSlug;

  /// Человекочитаемый номер внутри точки.
  final int number;
  final OrderStatus status;
  final OrderChannel channel;
  final List<OrderItem> items;
  final int subtotalCents;
  final int discountCents;
  final int deliveryFeeCents;
  final int totalCents;

  /// Оптимистичная блокировка (PATCH /orders/:id/status требует version).
  final int version;
  final String createdAt;

  /// Гостевой токен (только из POST /orders; хранится локально per-order).
  final String? customerAccessToken;
  final String? customerName;
  final String? customerPhone;
  final String? deliveryAddress;
  final String? note;

  /// T07: время предзаказа (ISO-8601|null); null — «как можно скорее».
  final String? scheduledAt;

  /// T07: QR-стол (DINE_IN); null — не заказ за столом.
  final String? tableId;

  /// T07: label стола из БД (авторитетный, backend T06).
  final String? tableLabel;

  /// T07: промокод заказа (факт погашения); null — без промокода.
  final String? promoCode;

  factory Order.fromJson(Map<String, dynamic> json, {required String tenantSlug}) {
    final itemsJson = json['items'];
    return Order(
      id: json['id'] as String? ?? '',
      tenantSlug: tenantSlug,
      number: json['orderNumber'] is int ? json['orderNumber'] as int : 0,
      status: OrderStatus.fromApi(json['status'] as String?),
      channel: OrderChannel.fromApi(json['orderType'] as String?),
      items: itemsJson is List
          ? itemsJson
              .whereType<Map<String, dynamic>>()
              .map(OrderItem.fromJson)
              .toList()
          : <OrderItem>[],
      subtotalCents: Money.tryParse(json['subtotal'] as String?) ?? 0,
      discountCents: Money.tryParse(json['discount'] as String?) ?? 0,
      deliveryFeeCents: Money.tryParse(json['deliveryFee'] as String?) ?? 0,
      totalCents: Money.tryParse(json['total'] as String?) ?? 0,
      version: json['version'] is int ? json['version'] as int : 0,
      createdAt: json['createdAt'] as String? ?? '',
      customerAccessToken: json['customerAccessToken'] as String?,
      customerName: json['customerName'] as String?,
      customerPhone: json['customerPhone'] as String?,
      deliveryAddress: addressTextFrom(json['deliveryAddress']),
      note: json['comment'] as String?,
      // T07: аддитивные поля OrderResponse; старый backend без полей → null.
      scheduledAt: json['scheduledAt'] as String?,
      tableId: json['tableId'] as String?,
      tableLabel: json['tableLabel'] as String?,
      promoCode: json['promoCode'] as String?,
    );
  }
}