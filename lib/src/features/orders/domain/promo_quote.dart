/// Результат проверки промокода `POST /tenant/promotions/validate`.
///
/// Все суммы — целые копейки ([discountKopecks]); backend уже рассчитал
/// скидку по правилу акции (PERCENT / FIXED / FREE_DELIVERY). Локально
/// эта сумма используется только для оценки итога в checkout; источник
/// истины для заказа — backend (POST /orders с полем promoCode).
class PromoQuote {
  const PromoQuote({
    required this.valid,
    required this.code,
    required this.promotionId,
    required this.promoCodeId,
    required this.type,
    required this.discountKopecks,
  });

  final bool valid;

  /// Канонический код из ответа backend (trim + upper-case).
  final String code;
  final String promotionId;
  final String promoCodeId;

  /// PERCENT | FIXED | FREE_DELIVERY.
  final String type;
  final int discountKopecks;

  factory PromoQuote.fromJson(Map<String, dynamic> json) {
    return PromoQuote(
      valid: json['valid'] == true,
      code: json['code'] as String? ?? '',
      promotionId: json['promotionId'] as String? ?? '',
      promoCodeId: json['promoCodeId'] as String? ?? '',
      type: json['type'] as String? ?? '',
      discountKopecks: _asInt(json['discountKopecks']),
    );
  }

  static int _asInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.round();
    }
    return int.tryParse('$value') ?? 0;
  }
}
