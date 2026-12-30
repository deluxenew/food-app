import '../features/auth/domain/user_role.dart';
import '../features/auth/presentation/session_controller.dart';

/// Точки ролевой навигации шелла. Единый источник истины о правах —
/// [UserRole] (backend enum); здесь только маппинг роль → элементы.
///
/// Иконки и подписи (ARB) живут в шелле (`app_shell.dart`) — этот файл
/// чистый Dart и тестируется без виджетов.
enum ShellNavItem {
  home,
  menu,
  cart,
  myOrders,
  profile,
  staffOrders,
  tenantSettings,
  platform,
  courier,
}

/// Элементы навигации сессии по роли пользователя:
///
/// | Роль          | Элементы                                          |
/// |---------------|---------------------------------------------------|
/// | гость         | витрина + мои заказы (локальные, alwaysOpen)      |
/// | CUSTOMER      | витрина, мои заказы, корзина, профиль             |
/// | STAFF         | витрина, заказы точки                             |
/// | TENANT_OWNER / MANAGER | витрина, заказы персонала, настройки точки |
/// | COURIER       | кабинет курьера                                    |
/// | SUPER_ADMIN   | платформа                                          |
List<ShellNavItem> shellNavItems(AuthState session) {
  if (!session.isAuthenticated) {
    // Гость ведёт себя как покупатель: витрина + заказы этого устройства.
    return _customerItems;
  }
  switch (session.role) {
    case UserRole.superAdmin:
      return const <ShellNavItem>[ShellNavItem.platform];
    case UserRole.tenantOwner:
    case UserRole.manager:
      return _tenantManagerItems;
    case UserRole.staff:
      return _staffItems;
    case UserRole.courier:
      return const <ShellNavItem>[ShellNavItem.courier];
    case UserRole.customer:
      return _customerItems;
  }
}

const List<ShellNavItem> _customerItems = <ShellNavItem>[
  ShellNavItem.home,
  ShellNavItem.menu,
  ShellNavItem.cart,
  ShellNavItem.myOrders,
  ShellNavItem.profile,
];

const List<ShellNavItem> _staffItems = <ShellNavItem>[
  ShellNavItem.home,
  ShellNavItem.menu,
  ShellNavItem.cart,
  ShellNavItem.staffOrders,
  ShellNavItem.profile,
];

const List<ShellNavItem> _tenantManagerItems = <ShellNavItem>[
  ShellNavItem.home,
  ShellNavItem.menu,
  ShellNavItem.cart,
  ShellNavItem.staffOrders,
  ShellNavItem.tenantSettings,
  ShellNavItem.profile,
];

/// Маршрут элемента навигации (зеркалит маршруты ShellRoute в
/// `app_router.dart` — расхождение ломает выбор вкладки и guard-тесты).
String shellNavItemRoute(ShellNavItem item) {
  switch (item) {
    case ShellNavItem.home:
      return '/home';
    case ShellNavItem.menu:
      return '/menu';
    case ShellNavItem.cart:
      return '/cart';
    case ShellNavItem.myOrders:
      return '/my-orders';
    case ShellNavItem.profile:
      return '/profile';
    case ShellNavItem.staffOrders:
      return '/staff/orders';
    case ShellNavItem.tenantSettings:
      return '/tenant/settings';
    case ShellNavItem.platform:
      return '/platform';
    case ShellNavItem.courier:
      return '/courier';
  }
}

/// Адаптивная оболочка: 3–5 элементов → нижняя панель (NavigationBar);
/// 1–2 или более 5 → боковой рельс (NavigationRail). У нижней панели
/// жёсткий лимит 2–5 destinations (assert во Flutter), поэтому одиночная
/// зона (SUPER_ADMIN/COURIER) и расширенная (TENANT_OWNER/MANAGER — 6)
/// получают рельс; он не конфликтует с AppBar'ами зон (в отличие от
/// drawer-кнопки, которая дублировала бы их заголовки).
bool useRailNavigation(List<ShellNavItem> items) =>
    items.length <= 2 || items.length > 5;