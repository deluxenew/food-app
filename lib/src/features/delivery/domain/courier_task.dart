import '../../../core/utils/money.dart';
import '../../orders/domain/order.dart' show addressTextFrom;

/// Статус задания доставки backend (`delivery_status` enum как есть).
/// Цепочка: WAITING → ASSIGNED → PICKED_UP → DELIVERING → DELIVERED
/// (+ CANCELLED); зеркалирует web `CourierTaskStatus` (R1.1b).
enum CourierTaskStatus {
  waiting('WAITING'),
  assigned('ASSIGNED'),
  pickedUp('PICKED_UP'),
  delivering('DELIVERING'),
  delivered('DELIVERED'),
  cancelled('CANCELLED');

  const CourierTaskStatus(this.apiValue);

  final String apiValue;

  static CourierTaskStatus fromApi(String? value) {
    return CourierTaskStatus.values.firstWhere(
      (status) => status.apiValue == value,
      orElse: () => CourierTaskStatus.waiting,
    );
  }

  /// Задание в работе (у курьера).
  bool get isActive =>
      this == CourierTaskStatus.waiting ||
      this == CourierTaskStatus.assigned ||
      this == CourierTaskStatus.pickedUp ||
      this == CourierTaskStatus.delivering;

  /// Следующий статус кнопки «Дальше»; WAITING принимает отдельный accept
  /// (POST /courier/delivery/:id/accept — ASSIGNED ставит backend атомарно).
  CourierTaskStatus? nextStatus() {
    switch (this) {
      case CourierTaskStatus.waiting:
        return null;
      case CourierTaskStatus.assigned:
        return CourierTaskStatus.pickedUp;
      case CourierTaskStatus.pickedUp:
        return CourierTaskStatus.delivering;
      case CourierTaskStatus.delivering:
        return CourierTaskStatus.delivered;
      case CourierTaskStatus.delivered:
      case CourierTaskStatus.cancelled:
        return null;
    }
  }
}

/// Запись истории статусов (деталь задания: GET /courier/delivery/:id).
class CourierTaskHistoryEntry {
  const CourierTaskHistoryEntry({required this.status, required this.at});

  final CourierTaskStatus status;
  final String at;

  factory CourierTaskHistoryEntry.fromJson(Map<String, dynamic> json) =>
      CourierTaskHistoryEntry(
        status: CourierTaskStatus.fromApi(json['status'] as String?),
        at: (json['at'] as String?) ?? '',
      );
}

/// Задание доставки в кабинете курьера (GET /courier/delivery);
/// зеркалирует web `CourierTask` (строка backend → домен).
class CourierTask {
  const CourierTask({
    required this.deliveryId,
    required this.orderId,
    required this.status,
    this.customerName,
    this.customerPhone,
    this.addressText,
    this.lat,
    this.lon,
    required this.amountCents,
    required this.tariffCents,
    required this.createdAt,
    this.history = const <CourierTaskHistoryEntry>[],
  });

  final String deliveryId;
  final String orderId;
  final CourierTaskStatus status;
  final String? customerName;
  final String? customerPhone;
  final String? addressText;
  final double? lat;
  final double? lon;

  /// Сумма заказа, копейки.
  final int amountCents;

  /// Тариф доставки, копейки.
  final int tariffCents;
  final String createdAt;

  /// Только в детали (GET /courier/delivery/:id).
  final List<CourierTaskHistoryEntry> history;

  factory CourierTask.fromJson(Map<String, dynamic> json) {
    final historyRaw = json['history'];
    return CourierTask(
      deliveryId:
          (json['deliveryId'] as String?) ?? (json['id'] as String?) ?? '',
      orderId: (json['orderId'] as String?) ?? '',
      status: CourierTaskStatus.fromApi(json['status'] as String?),
      customerName: json['customerName'] as String?,
      customerPhone: json['customerPhone'] as String?,
      addressText: (json['deliveryAddressText'] as String?) ??
          addressTextFrom(json['deliveryAddress']),
      lat: (json['lat'] as num?)?.toDouble(),
      lon: (json['lon'] as num?)?.toDouble(),
      amountCents: Money.tryParse(json['amount'] as String?) ?? 0,
      // Тариф: backend дублирует fee; фоллбэк на fee, как web-маппер.
      tariffCents: Money.tryParse((json['tariff'] ?? json['fee']) as String?) ?? 0,
      createdAt: (json['createdAt'] as String?) ?? '',
      history: historyRaw is List
          ? historyRaw
              .whereType<Map<String, dynamic>>()
              .map(CourierTaskHistoryEntry.fromJson)
              .toList()
          : const <CourierTaskHistoryEntry>[],
    );
  }
}

/// Заработок курьера за период (GET /courier/earnings); деньги — копейки.
class CourierEarnings {
  const CourierEarnings({
    required this.deliveriesCount,
    required this.totalTariffCents,
    required this.totalTipsCents,
    required this.totalCents,
    required this.periodFrom,
    required this.periodTo,
  });

  final int deliveriesCount;
  final int totalTariffCents;
  final int totalTipsCents;
  final int totalCents;
  final String periodFrom;
  final String periodTo;

  factory CourierEarnings.fromJson(Map<String, dynamic> json) {
    final period = json['period'];
    final periodMap =
        period is Map ? Map<String, dynamic>.from(period) : const <String, dynamic>{};
    return CourierEarnings(
      deliveriesCount:
          json['deliveriesCount'] is int ? json['deliveriesCount'] as int : 0,
      totalTariffCents: Money.tryParse(json['totalTariff'] as String?) ?? 0,
      totalTipsCents: Money.tryParse(json['totalTips'] as String?) ?? 0,
      totalCents: Money.tryParse(json['total'] as String?) ?? 0,
      periodFrom: (periodMap['from'] as String?) ?? '',
      periodTo: (periodMap['to'] as String?) ?? '',
    );
  }
}
