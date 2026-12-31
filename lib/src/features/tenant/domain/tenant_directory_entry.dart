/// Точка из публичного каталога `GET /tenants` (гостевой выбор).
///
/// В отличие от [TenantInfo] (`/tenant/info`, требует уже известный слаг),
/// каталог отдаёт краткие карточки для поиска и секции «Популярные».
class TenantDirectoryEntry {
  const TenantDirectoryEntry({
    required this.id,
    required this.slug,
    required this.name,
    this.address,
    this.logoUrl,
    this.ordersCount30d = 0,
    this.popular = false,
  });

  final String id;
  final String slug;
  final String name;

  /// Публичный адрес точки (может отсутствовать).
  final String? address;

  /// Логотип точки из tenant_settings (может отсутствовать).
  final String? logoUrl;

  /// Заказы за последние 30 дней (сигнал популярности).
  final int ordersCount30d;

  /// Бэкенд пометил точку как популярную (есть заказы за 30 дней).
  final bool popular;

  /// Основной подзаголовок карточки: адрес, иначе слаг.
  String get subtitle =>
      (address != null && address!.trim().isNotEmpty) ? address! : slug;

  factory TenantDirectoryEntry.fromJson(Map<String, dynamic> json) {
    return TenantDirectoryEntry(
      id: (json['id'] as String? ?? '').toString(),
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      address: json['address'] as String?,
      logoUrl: json['logoUrl'] as String?,
      ordersCount30d: (json['ordersCount30d'] as num?)?.toInt() ?? 0,
      popular: json['popular'] as bool? ?? false,
    );
  }
}
