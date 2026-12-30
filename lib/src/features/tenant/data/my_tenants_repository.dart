import '../../../core/network/api_client.dart';
import '../domain/tenant_membership.dart';

/// Список точек, доступных текущему пользователю.
///
/// Ожидаемый контракт (food-backend, отдельная задача):
/// `GET /users/me/tenants` → конверт `{data: [...]}` либо
/// `{data: {tenants: [...]}}` (допускаем также `items`/`list`).
///
/// Эндпоинт может отсутствовать в текущей версии backend (404):
/// вызывающий контроллер откатывается к единственной точке из сессии.
class MyTenantsRepository {
  MyTenantsRepository(this.api);

  final ApiClient api;

  Future<List<TenantMembership>> listMine() async {
    final response = await api.dio.get<dynamic>('/users/me/tenants');
    final data = api.unwrapData(response);
    final raw = _extractList(data);
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map((item) =>
            TenantMembership.fromJson(Map<String, dynamic>.from(item)))
        .where((membership) => membership.slug.isNotEmpty)
        .toList(growable: false);
  }

  static List<dynamic> _extractList(dynamic data) {
    if (data is List) {
      return data;
    }
    if (data is Map) {
      for (final key in <String>['tenants', 'items', 'list']) {
        final value = data[key];
        if (value is List) {
          return value;
        }
      }
    }
    return const <dynamic>[];
  }
}
