import '../../../core/network/api_client.dart';
import '../domain/courier_task.dart';

/// API кабинета курьера (зеркало web `courierApi`, R1.1a/R1.1b): лента,
/// деталь, accept, цепочка статусов и заработок. Tenant- и auth-заголовки
/// ставит интерцептор ApiClient (X-Tenant-Slug + Bearer); фича 'delivery'
/// требует план BUSINESS+ (backend PlanFeatureGuard).
class CourierRepository {
  CourierRepository(this.api);

  final ApiClient api;

  /// GET /courier/delivery — свои задания + свободные WAITING (иначе
  /// принять нечего; backend фильтрует пары).
  Future<List<CourierTask>> listTasks() async {
    final response = await api.dio.get('/courier/delivery');
    return api
        .unwrapList(response)
        .whereType<Map<String, dynamic>>()
        .map(CourierTask.fromJson)
        .toList();
  }

  /// GET /courier/delivery/:id — деталь своего назначения (чужая → 404).
  Future<CourierTask> detail(String deliveryId) async {
    final response = await api.dio.get('/courier/delivery/$deliveryId');
    return CourierTask.fromJson(api.unwrapObject(response));
  }

  /// POST /courier/delivery/:id/accept — взять задание (атомарно:
  /// только одному курьеру; повтор — 409).
  Future<CourierTask> accept(String deliveryId) async {
    final response = await api.dio.post('/courier/delivery/$deliveryId/accept');
    return CourierTask.fromJson(api.unwrapObject(response));
  }

  /// PATCH /tenant/delivery/:id/status — переход цепочки; COURIER меняет
  /// статус только своего назначения (ownership проверяет backend).
  Future<CourierTask> updateStatus(
    String deliveryId,
    CourierTaskStatus status,
  ) async {
    final response = await api.dio.patch(
      '/tenant/delivery/$deliveryId/status',
      data: <String, dynamic>{'status': status.apiValue},
    );
    return CourierTask.fromJson(api.unwrapObject(response));
  }

  /// GET /courier/earnings — заработок за период (без from/to backend
  /// отдаёт последние 30 дней).
  Future<CourierEarnings> earnings({String? from, String? to}) async {
    final response = await api.dio.get(
      '/courier/earnings',
      queryParameters: <String, dynamic>{
        if (from != null && from.isNotEmpty) 'from': from,
        if (to != null && to.isNotEmpty) 'to': to,
      },
    );
    return CourierEarnings.fromJson(api.unwrapObject(response));
  }
}
