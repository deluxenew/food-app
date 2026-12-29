import 'user_role.dart';

/// Выделенные экраны входа по роли: путь → ожидаемая роль (backend `expectedRole`).
/// Используется и router (guard + маршруты), и общим экраном входа (ссылки).
const Map<String, UserRole> roleLoginRoutes = <String, UserRole>{
  '/login/tenant-owner': UserRole.tenantOwner,
  '/login/manager': UserRole.manager,
  '/login/staff': UserRole.staff,
  '/login/courier': UserRole.courier,
  '/login/customer': UserRole.customer,
};
