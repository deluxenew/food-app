import '../../../core/network/api_client.dart';
import '../domain/menu_product.dart';

/// Публичное меню: GET /menu → категории с вложенными товарами и
/// группами модификаторов (backend отдаёт всё одним ответом).
class MenuRepository {
  MenuRepository(this.api);

  final ApiClient api;

  Future<List<MenuCategory>> fetchMenu() async {
    final response = await api.dio.get('/menu');
    return parseMenu(api.unwrapList(response));
  }
}