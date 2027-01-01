import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../cart/domain/cart.dart';
import '../domain/address_suggestion.dart';
import '../domain/order.dart';
import '../domain/promo_quote.dart';
import '../domain/schedule_slot.dart';
import 'order_tokens_store.dart';

/// Параметры оформления (зеркало CheckoutRequest backend; [promoCode]
/// опционален — backend повторно валидирует код и считает скидку в транзакции
/// заказа).
class CheckoutParams {
  const CheckoutParams({
    required this.channel,
    this.customerName,
    this.customerPhone,
    this.deliveryAddress,
    this.deliveryLat,
    this.deliveryLon,
    this.note,
    this.promoCode,
    this.scheduledAt,
  });

  final OrderChannel channel;
  final String? customerName;
  final String? customerPhone;
  final String? deliveryAddress;

  /// Координаты адреса доставки (из геоподсказки); null — только текст.
  final double? deliveryLat;
  final double? deliveryLon;
  final String? note;

  /// Канонический (проверенный через validate) код промо; null — без промо.
  final String? promoCode;

  /// Предзаказ ко времени; null = «как можно скорее» (backend scheduledAt=null).
  final DateTime? scheduledAt;
}

/// Paginated-результат списочных эндпоинтов (meta backend).
class OrdersPage {
  const OrdersPage({
    required this.orders,
    required this.page,
    required this.pageSize,
    required this.totalPages,
    required this.total,
    required this.hasMore,
  });

  final List<Order> orders;
  final int page;
  final int pageSize;
  final int totalPages;
  final int total;
  final bool hasMore;
}

class OrdersRepository {
  OrdersRepository(this.api, this.tokens);

  final ApiClient api;
  final OrderTokensStore tokens;

  /// Явный X-Tenant-Slug для клиентского трекинга: гостевой deep-link
  /// /#/track/:id?tenant=… может открыть холодную сессию, где
  /// TenantContext ещё пуст и интерцептор заголовок не поставит.
  Options? _tenantOptions(String tenantSlug) => tenantSlug.isEmpty
      ? null
      : Options(headers: <String, dynamic>{'X-Tenant-Slug': tenantSlug});

  /// POST /orders — Idempotency-Key обязателен (UUID от вызывающей стороны,
  /// один на попытку оформления; повтор сети не плодит дубли).
  /// Гостевой токен ответа сохраняется per-order для трекинга.
  Future<Order> create({
    required String tenantSlug,
    required Cart cart,
    required CheckoutParams params,
    required String idempotencyKey,
  }) async {
    final body = <String, dynamic>{
      'orderType': params.channel.apiValue,
      'items': <Map<String, dynamic>>[
        for (final line in cart.lines)
          <String, dynamic>{
            'productId': line.productId,
            'quantity': line.quantity,
            // Строгий маппинг: модификатор без id — ошибка, а не тихий дроп.
            'modifiers': <Map<String, dynamic>>[
              for (final modifier in line.modifiers)
                <String, dynamic>{
                  'modifierId': modifier.modifierId,
                  'optionId': modifier.optionId,
                },
            ],
            if (line.note != null && line.note!.isNotEmpty) 'comment': line.note,
          },
      ],
      if (params.note != null && params.note!.isNotEmpty) 'comment': params.note,
      if (params.channel == OrderChannel.delivery &&
          params.deliveryAddress != null &&
          params.deliveryAddress!.isNotEmpty)
        'deliveryAddress': <String, dynamic>{
          'text': params.deliveryAddress,
          // Координаты из геоподсказки опциональны: без них backend берёт
          // базовый тариф (проверка зоны/дистанции пропускается).
          if (params.deliveryLat != null) 'lat': params.deliveryLat,
          if (params.deliveryLon != null) 'lon': params.deliveryLon,
        },
      if (params.customerName != null && params.customerName!.isNotEmpty)
        'customerName': params.customerName,
      if (params.customerPhone != null && params.customerPhone!.isNotEmpty)
        'customerPhone': params.customerPhone,
      if (params.promoCode != null && params.promoCode!.trim().isNotEmpty)
        'promoCode': params.promoCode!.trim(),
      // Предзаказ: ISO-8601 (UTC) либо отсутствие поля (= «сейчас»).
      if (params.scheduledAt != null) 'scheduledAt': toApiIso(params.scheduledAt),
    };
    final response = await api.dio.post(
      '/orders',
      data: body,
      options: Options(headers: <String, dynamic>{'Idempotency-Key': idempotencyKey}),
    );
    final order = Order.fromJson(api.unwrapObject(response), tenantSlug: tenantSlug);
    final guestToken = order.customerAccessToken;
    if (guestToken != null && guestToken.isNotEmpty) {
      await tokens.save(order.id, guestToken);
    }
    return order;
  }

  /// POST /tenant/promotions/validate — публичная проверка промокода в
  /// checkout. Tenant идёт заголовком X-Tenant-Slug (интерцептор dio из
  /// TenantContext). [subtotalKopecks]/[deliveryFeeKopecks] — текущая
  /// оценка корзины; невалидный/истёкший/не по минимальной сумме код →
  /// 422 с русским message в конверте ошибки (ApiError.from покажет его).
  Future<PromoQuote> validatePromo({
    required String code,
    required int subtotalKopecks,
    required int deliveryFeeKopecks,
  }) async {
    final response = await api.dio.post(
      '/tenant/promotions/validate',
      data: <String, dynamic>{
        'code': code.trim(),
        'subtotalKopecks': subtotalKopecks,
        'deliveryFeeKopecks': deliveryFeeKopecks,
      },
    );
    return PromoQuote.fromJson(api.unwrapObject(response));
  }

  /// GET /orders/:id — гость: ?token= (сохранённый или переданный);
  /// клиент с JWT: без токена. Токен проб первым, при 403 — фоллбэк
  /// безтокенный, затем сохранённый (зеркало web getById).
  Future<Order> getById(String tenantSlug, String id, {String? guestToken}) async {
    final stored = tokens.read(id);
    final token = guestToken ?? stored;
    final options = _tenantOptions(tenantSlug);
    if (token != null && token.isNotEmpty) {
      try {
        final response = await api.dio.get(
          '/orders/$id',
          queryParameters: <String, dynamic>{'token': token},
          options: options,
        );
        return Order.fromJson(api.unwrapObject(response), tenantSlug: tenantSlug);
      } on DioException {
        // Токен не подошёл — падаем в безтокенный поток (клиент с JWT).
      }
    }
    try {
      final response = await api.dio.get('/orders/$id', options: options);
      return Order.fromJson(api.unwrapObject(response), tenantSlug: tenantSlug);
    } on DioException catch (error) {
      // Страховка: 403 без токена, а сохранённый ещё не пробовали.
      if (ApiError.fromDio(error).isForbidden &&
          stored != null &&
          stored.isNotEmpty &&
          stored != token) {
        final response = await api.dio.get(
          '/orders/$id',
          queryParameters: <String, dynamic>{'token': stored},
          options: options,
        );
        return Order.fromJson(api.unwrapObject(response), tenantSlug: tenantSlug);
      }
      rethrow;
    }
  }

  /// POST /orders/:id/cancel-by-customer — гость (?token=) или авторизованный
  /// клиент; version подтягивается, если не передана.
  Future<Order> cancelByCustomer(
    String tenantSlug,
    String id,
    String reason, {
    int? version,
    String? guestToken,
  }) async {
    var effectiveVersion = version;
    if (effectiveVersion == null) {
      try {
        effectiveVersion = (await getById(tenantSlug, id, guestToken: guestToken)).version;
      } catch (_) {
        // Не смогли подтянуть — backend сам валидирует (version опционален).
      }
    }
    final response = await api.dio.post(
      '/orders/$id/cancel-by-customer',
      queryParameters: <String, dynamic>{
        if (guestToken != null && guestToken.isNotEmpty) 'token': guestToken,
      },
      data: <String, dynamic>{
        'reason': reason,
        'version': ?effectiveVersion,
      },
      options: _tenantOptions(tenantSlug),
    );
    return Order.fromJson(api.unwrapObject(response), tenantSlug: tenantSlug);
  }

  /// GET /tenant/orders/:id/rating — уже оставленная оценка (null — не оценён).
  Future<int?> getOrderRating(String tenantSlug, String orderId) async {
    final response = await api.dio.get(
      '/tenant/orders/$orderId/rating',
      options: _tenantOptions(tenantSlug),
    );
    final stars = api.unwrapObject(response)['stars'];
    return stars is int ? stars : null;
  }

  /// POST /tenant/orders/:id/rating — оценка 1–5 звёзд (старый флоу:
  /// оценка доставки; новый флоу отзывов — [submitOrderReview]).
  Future<void> rateOrder(
    String tenantSlug,
    String orderId,
    int stars, {
    String? customerPhone,
  }) async {
    await api.dio.post(
      '/tenant/orders/$orderId/rating',
      data: <String, dynamic>{
        'stars': stars,
        if (customerPhone != null && customerPhone.isNotEmpty)
          'customerPhone': customerPhone,
      },
      options: _tenantOptions(tenantSlug),
    );
  }

  /// GET /geo/autocomplete — публичные геоподсказки адреса (Photon/OSM).
  /// Tenant-заголовок не обязателен, но интерцептор ставит его из контекста.
  /// q < 2 символа backend вернёт пустой список; сеть/сбой Photon — тоже
  /// пустой список (checkout не роняется, адрес вводится вручную).
  Future<List<AddressSuggestion>> autocompleteAddress({
    required String query,
    int limit = 5,
  }) async {
    final response = await api.dio.get(
      '/geo/autocomplete',
      queryParameters: <String, dynamic>{
        'q': query.trim(),
        'limit': limit,
      },
    );
    return api
        .unwrapList(response)
        .whereType<Map<String, dynamic>>()
        .map(AddressSuggestion.tryFromJson)
        .whereType<AddressSuggestion>()
        .toList();
  }

  /// POST /tenant/reviews — отзыв о заказе (рейтинг 1–5 + необязательный
  /// текст/имя). Гостевой заказ защищён токеном: если передан [guestToken]
  /// или он сохранён per-order — отправляем как orderAccessToken.
  Future<void> submitOrderReview(
    String tenantSlug,
    String orderId, {
    required int rating,
    String? text,
    String? customerName,
    String? guestToken,
  }) async {
    final stored = tokens.read(orderId);
    final token = (guestToken != null && guestToken.isNotEmpty)
        ? guestToken
        : (stored != null && stored.isNotEmpty ? stored : null);
    await api.dio.post(
      '/tenant/reviews',
      data: <String, dynamic>{
        'orderId': orderId,
        'rating': rating,
        if (text != null && text.trim().isNotEmpty) 'text': text.trim(),
        if (customerName != null && customerName.trim().isNotEmpty)
          'customerName': customerName.trim(),
        'orderAccessToken': ?token,
      },
      options: _tenantOptions(tenantSlug),
    );
  }

  /* ------------------------------ персонал точки ------------------------------ */

  /// GET /orders — список заказов точки (персонал; server-driven пагинация).
  Future<OrdersPage> listPage(
    String tenantSlug, {
    OrderStatus? status,
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await api.dio.get(
      '/orders',
      queryParameters: <String, dynamic>{
        if (status != null) 'status': status.apiValue,
        'page': page,
        'pageSize': pageSize,
      },
    );
    final orders = api
        .unwrapList(response)
        .whereType<Map<String, dynamic>>()
        .map((row) => Order.fromJson(row, tenantSlug: tenantSlug))
        .toList();
    final meta = api.unwrapMeta(response);
    final metaPage = meta?['page'] is int ? meta!['page'] as int : page;
    final metaPageSize =
        meta?['pageSize'] is int ? meta!['pageSize'] as int : pageSize;
    final metaTotal = meta?['total'] is int ? meta!['total'] as int : null;
    final totalPages = meta?['totalPages'] is int
        ? meta!['totalPages'] as int
        : (metaTotal != null
            ? (metaPageSize > 0 ? (metaTotal / metaPageSize).ceil() : 1)
            : 1);
    final hasMore = meta?['hasMore'] == true;
    return OrdersPage(
      orders: orders,
      page: metaPage,
      pageSize: metaPageSize,
      totalPages: totalPages < 1 ? 1 : totalPages,
      total: metaTotal ?? orders.length,
      hasMore: hasMore,
    );
  }

  /// PATCH /orders/:id/status — переход статуса (version обязателен:
  /// оптимистичная блокировка; 409 CONFLICT — заказ изменился).
  Future<Order> updateStatus(
    String tenantSlug,
    String id,
    OrderStatus status,
    int version,
  ) async {
    final response = await api.dio.patch(
      '/orders/$id/status',
      data: <String, dynamic>{'status': status.apiValue, 'version': version},
    );
    return Order.fromJson(api.unwrapObject(response), tenantSlug: tenantSlug);
  }

  /// POST /orders/:id/cancel — отмена персоналом (отдельный эндпоинт).
  Future<Order> cancelByStaff(String tenantSlug, String id, int version) async {
    final response = await api.dio.post(
      '/orders/$id/cancel',
      data: <String, dynamic>{'version': version},
    );
    return Order.fromJson(api.unwrapObject(response), tenantSlug: tenantSlug);
  }
}