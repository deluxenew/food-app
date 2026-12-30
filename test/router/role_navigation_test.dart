import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/features/auth/domain/auth_user.dart';
import 'package:food_app/src/features/auth/domain/user_role.dart';
import 'package:food_app/src/features/auth/presentation/session_controller.dart';
import 'package:food_app/src/router/role_navigation.dart';

/// Ролевая навигация шелла: для каждой из 6 ролей (+ гость) набор
/// элементов строго по матрице прав; адаптив панели/рельса.

AuthState _authenticated(UserRole role) => AuthState(
      status: AuthStatus.authenticated,
      user: AuthUser(
        id: 'u-${role.apiValue}',
        name: 'Demo',
        email: '${role.apiValue.toLowerCase()}@demo.local',
        role: role,
        hasPassword: true,
        tenantSlug: 'demo-shaurma',
      ),
    );

List<ShellNavItem> _items(UserRole role) =>
    shellNavItems(_authenticated(role));

void main() {
  group('shellNavItems по ролям', () {
    test('гость: витрина + мои заказы (нижняя панель)', () {
      const guest = AuthState(status: AuthStatus.guest);
      final items = shellNavItems(guest);
      expect(items, <ShellNavItem>[
        ShellNavItem.home,
        ShellNavItem.menu,
        ShellNavItem.cart,
        ShellNavItem.myOrders,
        ShellNavItem.profile,
      ]);
      expect(useRailNavigation(items), isFalse);
    });

    test('CUSTOMER: витрина, мои заказы, корзина, профиль', () {
      expect(_items(UserRole.customer), <ShellNavItem>[
        ShellNavItem.home,
        ShellNavItem.menu,
        ShellNavItem.cart,
        ShellNavItem.myOrders,
        ShellNavItem.profile,
      ]);
      expect(useRailNavigation(_items(UserRole.customer)), isFalse);
    });

    test('STAFF: витрина + заказы точки; нет настроек/платформы/курьера', () {
      final items = _items(UserRole.staff);
      expect(items, <ShellNavItem>[
        ShellNavItem.home,
        ShellNavItem.menu,
        ShellNavItem.cart,
        ShellNavItem.staffOrders,
        ShellNavItem.profile,
      ]);
      expect(items, isNot(contains(ShellNavItem.tenantSettings)));
      expect(items, isNot(contains(ShellNavItem.platform)));
      expect(items, isNot(contains(ShellNavItem.courier)));
      expect(items, isNot(contains(ShellNavItem.myOrders)));
      expect(useRailNavigation(items), isFalse);
    });

    test('TENANT_OWNER: витрина + заказы персонала + настройки точки', () {
      final items = _items(UserRole.tenantOwner);
      expect(items, <ShellNavItem>[
        ShellNavItem.home,
        ShellNavItem.menu,
        ShellNavItem.cart,
        ShellNavItem.staffOrders,
        ShellNavItem.tenantSettings,
        ShellNavItem.profile,
      ]);
      // 6 элементов — нижняя панель не вмещает (лимит 2–5) → рельс.
      expect(useRailNavigation(items), isTrue);
    });

    test('MANAGER: тот же набор, что у TENANT_OWNER', () {
      expect(_items(UserRole.manager), _items(UserRole.tenantOwner));
      expect(useRailNavigation(_items(UserRole.manager)), isTrue);
    });

    test('COURIER: только кабинет курьера (рельс)', () {
      final items = _items(UserRole.courier);
      expect(items, <ShellNavItem>[ShellNavItem.courier]);
      expect(useRailNavigation(items), isTrue);
    });

    test('SUPER_ADMIN: только платформа (рельс)', () {
      final items = _items(UserRole.superAdmin);
      expect(items, <ShellNavItem>[ShellNavItem.platform]);
      expect(useRailNavigation(items), isTrue);
    });
  });

  group('маршруты элементов', () {
    test('каждый элемент имеет маршрут ShellRoute', () {
      expect(shellNavItemRoute(ShellNavItem.home), '/home');
      expect(shellNavItemRoute(ShellNavItem.menu), '/menu');
      expect(shellNavItemRoute(ShellNavItem.cart), '/cart');
      expect(shellNavItemRoute(ShellNavItem.myOrders), '/my-orders');
      expect(shellNavItemRoute(ShellNavItem.profile), '/profile');
      expect(shellNavItemRoute(ShellNavItem.staffOrders), '/staff/orders');
      expect(shellNavItemRoute(ShellNavItem.tenantSettings), '/tenant/settings');
      expect(shellNavItemRoute(ShellNavItem.platform), '/platform');
      expect(shellNavItemRoute(ShellNavItem.courier), '/courier');
    });

    test('маршруты зон не пересекаются префиксами (выбор вкладки точен)', () {
      final routes = <String>[
        for (final item in ShellNavItem.values) shellNavItemRoute(item),
      ];
      for (final a in routes) {
        for (final b in routes) {
          if (a != b) {
            expect(b.startsWith(a), isFalse,
                reason: '«$b» начинается с «$a» — выбор вкладки неоднозначен');
          }
        }
      }
    });
  });
}