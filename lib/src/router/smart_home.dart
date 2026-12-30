import '../features/auth/domain/user_role.dart';
import '../features/auth/presentation/session_controller.dart';
import '../features/tenant/domain/tenant_membership.dart';

/// Режим экрана точки (`/tenant-pick`) для авторизованного персонала.
enum TenantPickMode {
  /// Гость или обычный вход: ручной ввод слага + недавние точки.
  manual,

  /// Есть одна или несколько доступных точек: показываем их список
  /// (при одной точке экран автоматически выбирает её).
  choose,

  /// Владелец без единой точки: онбординг вместо пустого выбора.
  onboarding,

  /// Персонал/менеджер/клиент без точек: пустое состояние + ручной ввод.
  empty,
}

/// Решение «куда вести авторизованного пользователя после входа/с плашки».
///
/// - [route] — финальный маршрут (`/platform`, `/courier`, `/home`,
///   `/tenant-pick`);
/// - [autoSelectSlug] — если задан, точку нужно сначала выбрать
///   (`TenantController.selectBySlug`), затем перейти на [route];
/// - [pickMode] — режим экрана `/tenant-pick`, когда [route] равен ему.
class SmartHomeDecision {
  const SmartHomeDecision({
    required this.route,
    this.autoSelectSlug,
    this.pickMode = TenantPickMode.manual,
    this.tenants = const <TenantMembership>[],
  });

  final String route;
  final String? autoSelectSlug;
  final TenantPickMode pickMode;
  final List<TenantMembership> tenants;

  bool get shouldAutoSelect =>
      autoSelectSlug != null && autoSelectSlug!.isNotEmpty;
}

/// Домашний маршрут роли по единому межклиентскому контракту
/// (см. food/AGENTS.md «Контракт ролевых домов»):
/// - SUPER_ADMIN → `/platform`;
/// - COURIER → `/courier`;
/// - STAFF → `/staff/orders` (заказы точки — основной экран сотрудника);
/// - TENANT_OWNER / MANAGER / CUSTOMER → `/home` (витрина; у владельца/
///   менеджера в шелле также настройки точки).
String roleHomeRoute(UserRole role) {
  switch (role) {
    case UserRole.superAdmin:
      return '/platform';
    case UserRole.courier:
      return '/courier';
    case UserRole.staff:
      return '/staff/orders';
    case UserRole.tenantOwner:
    case UserRole.manager:
    case UserRole.customer:
      return '/home';
  }
}

/// Роли, которым в шелле доступен быстрый переключатель точек.
/// STAFF включён опционально: переключатель реально появляется только
/// при нескольких доступных точках ([canSwitchTenants]), поэтому
/// «STAFF без менеджера сетей» (одна точка) его не видит.
bool isTenantSwitcherRole(UserRole role) =>
    role == UserRole.tenantOwner ||
    role == UserRole.manager ||
    role == UserRole.staff;

/// Показывать ли переключатель текущей точки в шелле:
/// только авторизованным ролям из [isTenantSwitcherRole] и только если
/// доступных точек больше одной. COURIER/CUSTOMER и роли с одной точкой
/// (включая обычного STAFF) переключатель не получают.
bool canSwitchTenants({
  required AuthState session,
  required int accessibleTenantCount,
}) =>
    session.isAuthenticated &&
    isTenantSwitcherRole(session.role) &&
    accessibleTenantCount > 1;

/// Режим экрана выбора точки по сессии и списку доступных точек.
/// Чистая функция — единый источник истины для решателя и UI.
TenantPickMode tenantPickModeFor({
  required AuthState session,
  required List<TenantMembership> tenants,
}) {
  if (!session.isAuthenticated ||
      session.isPlatformAdmin ||
      session.isCourier) {
    return TenantPickMode.manual;
  }
  if (tenants.isNotEmpty) {
    return TenantPickMode.choose;
  }
  if (session.role == UserRole.tenantOwner) {
    return TenantPickMode.onboarding;
  }
  return TenantPickMode.empty;
}

/// Умный дом для tenant-less персонала.
///
/// Сценарии для ролей TENANT_OWNER / MANAGER / STAFF (и CUSTOMER):
/// 1. одна доступная точка — авто-выбор и переход в дом роли;
/// 2. несколько — `/tenant-pick` со списком только доступных точек;
/// 3. ноль — `/tenant-pick` в режиме онбординга владельца или пустого
///    состояния для остальных (экран сам покажет нужный UI).
///
/// Платформа и курьер в выборе точки не участвуют (их зоны не требуют
/// TenantInfo).
SmartHomeDecision resolveSmartHome({
  required AuthState session,
  required List<TenantMembership> tenants,
  required bool hasSelectedTenant,
}) {
  if (session.isPlatformAdmin) {
    return const SmartHomeDecision(route: '/platform');
  }
  if (session.isCourier) {
    return const SmartHomeDecision(route: '/courier');
  }

  final String home = roleHomeRoute(session.role);

  // Точка уже выбрана (TenantInfo загружен) — не дёргаем список и не
  // показываем выбор: сразу в ролевой шелл.
  if (hasSelectedTenant) {
    return SmartHomeDecision(route: home);
  }

  if (tenants.length == 1) {
    final TenantMembership only = tenants.single;
    return SmartHomeDecision(
      route: home,
      autoSelectSlug: only.slug,
      tenants: tenants,
      pickMode: TenantPickMode.choose,
    );
  }

  // 0 или >1: экран точки. Конкретный режим (список/онбординг/пусто)
  // вычисляет tenantPickModeFor — он же используется экраном.
  return SmartHomeDecision(
    route: '/tenant-pick',
    tenants: tenants,
    pickMode: tenantPickModeFor(session: session, tenants: tenants),
  );
}
