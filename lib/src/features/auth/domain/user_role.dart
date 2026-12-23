/// Роли backend (enum `user_role` как есть — единый источник истины).
///
/// Web-фронт маппит SUPER_ADMIN → platform_admin, STAFF → tenant_manager;
/// в Flutter enum берёт backend-значения без прослойки маппинга.
enum UserRole {
  superAdmin('SUPER_ADMIN'),
  tenantOwner('TENANT_OWNER'),
  manager('MANAGER'),
  staff('STAFF'),
  courier('COURIER'),
  customer('CUSTOMER');

  const UserRole(this.apiValue);

  final String apiValue;

  static UserRole fromApi(String? value) {
    return UserRole.values.firstWhere(
      (role) => role.apiValue == value,
      orElse: () => UserRole.customer,
    );
  }

  /// Персонал точки (тенант-зона: заказы, очередь, доставка, меню).
  bool get isTenantStaff =>
      this == UserRole.tenantOwner ||
      this == UserRole.manager ||
      this == UserRole.staff ||
      this == UserRole.courier;

  bool get isPlatformAdmin => this == UserRole.superAdmin;

  bool get isCustomer => this == UserRole.customer;
}
