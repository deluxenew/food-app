/// Доступ пользователя к точке (membership).
///
/// Контракт готовящегося эндпоинта `GET /users/me/tenants` (food-backend,
/// отдельная задача): элемент списка точек, к которым у пользователя есть
/// доступ. Сейчас backend хранит ровно одну точку на пользователя
/// (`users.tenant_id` NOT NULL для всех ролей кроме SUPER_ADMIN), но
/// клиентская модель и экран выбора уже поддерживают несколько точек —
/// когда backend введёт таблицу membership'ов и эндпоинт, приложение
/// подхватит список без изменений UI-логики.
class TenantMembership {
  const TenantMembership({
    required this.tenantId,
    required this.slug,
    this.name,
    this.role,
  });

  final String tenantId;
  final String slug;
  final String? name;

  /// Роль пользователя именно в этой точке (на будущее: при нескольких
  /// membership роли могут различаться). Сейчас совпадает с глобальной.
  final String? role;

  /// Отображаемое имя: название точки, если пришло, иначе слаг.
  String get displayName => (name != null && name!.trim().isNotEmpty) ? name! : slug;

  factory TenantMembership.fromJson(Map<String, dynamic> json) {
    final slug = (json['slug'] as String? ?? '').trim();
    final id = (json['tenantId'] as String? ??
            json['id'] as String? ??
            '')
        .toString();
    return TenantMembership(
      tenantId: id,
      slug: slug,
      name: json['name'] as String?,
      role: json['role'] as String?,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'tenantId': tenantId,
        'slug': slug,
        'name': name,
        'role': role,
      };
}
