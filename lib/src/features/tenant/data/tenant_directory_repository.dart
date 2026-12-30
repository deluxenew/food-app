import '../../../core/network/api_client.dart';
import '../domain/tenant_directory_entry.dart';

/// Публичный каталог точек: `GET /tenants` (без авторизации и без
/// X-Tenant-Slug на backend — роут вне `/tenant/*`).
///
/// Параметры:
/// - [query] — поиск по названию/слагу/адресу (`q`);
/// - [popular] — секция популярных (`popular=true`, ранжирование по заказам);
/// - [limit] — ограничение выдачи.
class TenantDirectoryRepository {
  TenantDirectoryRepository(this.api);

  final ApiClient api;

  Future<List<TenantDirectoryEntry>> list({
    String? query,
    bool popular = false,
    int? limit,
  }) async {
    final q = query?.trim();
    final queryParameters = <String, dynamic>{};
    if (q != null && q.isNotEmpty) {
      queryParameters['q'] = q;
    }
    if (popular) {
      queryParameters['popular'] = 'true';
    }
    if (limit != null) {
      queryParameters['limit'] = limit;
    }
    final response = await api.dio.get<dynamic>(
      '/tenants',
      queryParameters: queryParameters,
    );
    final data = api.unwrapData(response);
    final rawList = data is List
        ? data
        : (data is Map && data['items'] is List ? data['items'] as List : const <dynamic>[]);
    return rawList
        .whereType<Map<dynamic, dynamic>>()
        .map((item) =>
            TenantDirectoryEntry.fromJson(Map<String, dynamic>.from(item)))
        .where((entry) => entry.slug.isNotEmpty)
        .toList(growable: false);
  }
}
