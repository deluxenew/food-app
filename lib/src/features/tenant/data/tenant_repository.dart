import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../domain/tenant_info.dart';

/// Публичная информация точки: GET /tenant/info (X-Tenant-Slug обязателен).
class TenantRepository {
  TenantRepository(this.api);

  final ApiClient api;

  Future<TenantInfo> getBySlug(String slug) async {
    // Bootstrap выбора витрины: контекст slug ещё не знает — передаём
    // заголовок явно (иначе backend ответит 404 «тенант не указан»).
    final response = await api.dio.get(
      '/tenant/info',
      options: Options(headers: <String, dynamic>{'X-Tenant-Slug': slug}),
    );
    return TenantInfo.fromJson(api.unwrapObject(response));
  }
}