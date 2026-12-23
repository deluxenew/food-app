import '../../../core/storage/prefs_store.dart';

/// Локальный список оформленных заказов устройства: публичного
/// «список заказов клиента» на backend нет (зеркало web localStorage) —
/// экран «Мои заказы» строится из сохранённых записей, живые статусы
/// тянутся через гостевой токен на экране трекинга.
class SavedOrder {
  const SavedOrder({
    required this.id,
    required this.number,
    required this.tenantSlug,
    required this.createdAt,
    required this.totalCents,
    this.guestToken,
  });

  final String id;
  final int number;
  final String tenantSlug;
  final String createdAt;
  final int totalCents;
  final String? guestToken;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'number': number,
        'tenantSlug': tenantSlug,
        'createdAt': createdAt,
        'totalCents': totalCents,
        'guestToken': guestToken,
      };

  factory SavedOrder.fromJson(Map<String, dynamic> json) => SavedOrder(
        id: json['id'] as String? ?? '',
        number: json['number'] is int ? json['number'] as int : 0,
        tenantSlug: json['tenantSlug'] as String? ?? '',
        createdAt: json['createdAt'] as String? ?? '',
        totalCents: json['totalCents'] is int ? json['totalCents'] as int : 0,
        guestToken: json['guestToken'] as String?,
      );
}

class SavedOrdersStore {
  SavedOrdersStore(this.store);

  final PrefsStore store;

  static const String _key = 'saved_orders';

  /// Новые сверху.
  List<SavedOrder> list() {
    final json = store.getJson(_key);
    final items = json?['items'];
    if (items is! List) {
      return <SavedOrder>[];
    }
    return items
        .whereType<Map<String, dynamic>>()
        .map(SavedOrder.fromJson)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<void> append(SavedOrder order) async {
    final items = <Map<String, dynamic>>[
      for (final entry in list())
        if (entry.id != order.id) entry.toJson(),
      order.toJson(),
    ];
    await store.setJson(_key, <String, dynamic>{'items': items});
  }
}