import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/screens/customer_register_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/auth/presentation/session_controller.dart';
import '../features/auth/domain/role_login_routes.dart';
import '../features/auth/domain/user_role.dart';
import '../features/cart/presentation/screens/cart_screen.dart';
import '../features/delivery/presentation/screens/courier_screen.dart';
import '../features/menu/presentation/screens/menu_screen.dart';
import '../features/menu/presentation/screens/splash_screen.dart';
import '../features/orders/presentation/screens/checkout_screen.dart';
import '../features/orders/presentation/screens/my_orders_screen.dart';
import '../features/orders/presentation/screens/order_track_screen.dart';
import '../features/orders/presentation/screens/staff_orders_screen.dart';
import '../features/platform/presentation/screens/platform_unavailable_screen.dart';
import '../features/profile/presentation/screens/profile_screen.dart';
import '../features/tenant/presentation/tenant_controller.dart';
import '../features/tenant/presentation/screens/home_screen.dart';
import '../features/tenant/presentation/screens/tenant_pick_screen.dart';
import '../features/tenant/presentation/screens/tenant_settings_screen.dart';
import 'app_shell.dart';
import 'smart_home.dart';

/// Маршруты с guard-редиректами по сессии/роли/тенанту.
///
/// Гость витрины открыт (меню/корзина/оформление — заказы гостевые),
/// но любая tenant-зона требует выбранную точку; персональные зоны
/// (staff/platform/courier) — по роли. Статические экраны входа/регистрации
/// для авторизованных ведут на «дом» роли.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final session = ref.read(sessionControllerProvider);
      final tenantState = ref.read(tenantControllerProvider);
      final loc = state.matchedLocation;

      String authHome() {
        if (session.isPlatformAdmin) {
          return '/platform';
        }
        if (session.isCourier) {
          return '/courier';
        }
        if (tenantState.hasTenant) {
          // Единый контракт домов: STAFF → /staff/orders, остальные → /home.
          return roleHomeRoute(session.role);
        }
        return '/tenant-pick';
      }

      // Сессия ещё загружается — ждём на splash. Гостевой deep-link
      // /#/track/:id?tenant=…&token=… открывается сразу: такие ссылки
      // шлют именно в холодную сессию, ждать бутстрапа нельзя.
      if (session.isUnknown) {
        if (loc == '/splash' || loc.startsWith('/track/')) {
          return null;
        }
        return '/splash';
      }
      if (loc == '/splash') {
        return authHome();
      }

      // Общий и 6 ролевых экранов входа.
      final isLoginRoute = loc == '/login' || roleLoginRoutes.containsKey(loc);

      // Авторизованному вход/регистрация не нужны (включая ролевые экраны).
      if (session.isAuthenticated &&
          (isLoginRoute ||
              loc == '/register' ||
              loc == '/customer-register')) {
        return authHome();
      }
      // Гостю вход/регистрация доступны всегда.
      if (isLoginRoute || loc == '/register') {
        return null;
      }

      // Всегда открыты: выбор витрины, локальные заказы,
      // трекинг заказа (гостевой токен в query).
      const alwaysOpen = <String>{'/tenant-pick', '/my-orders'};
      if (alwaysOpen.contains(loc) || loc.startsWith('/track/')) {
        return null;
      }

      // Кабинет курьера не требует выбранной витрины: tenantSlug
      // проставляется в контекст при логине (X-Tenant-Slug), а лента
      // курьера не зависит от TenantInfo.
      if (loc == '/courier' && session.isCourier) {
        return null;
      }

      // Витрина (меню/корзина/оформление/профиль) требует точку.
      if (!tenantState.hasTenant) {
        return '/tenant-pick';
      }

      if (loc == '/staff/orders' && !session.isStaff) {
        return authHome();
      }
      // Настройки точки пишет только TENANT_OWNER/MANAGER (backend @Roles).
      if (loc == '/tenant/settings' && !session.canManageTenant) {
        return authHome();
      }
      if (loc == '/platform' && !session.isPlatformAdmin) {
        return authHome();
      }
      if (loc == '/courier' && !session.isCourier) {
        return authHome();
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      for (final MapEntry<String, UserRole> entry in roleLoginRoutes.entries)
        GoRoute(
          path: entry.key,
          builder: (_, _) => LoginScreen(expectedRole: entry.value),
        ),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(
        path: '/customer-register',
        builder: (_, _) => const CustomerRegisterScreen(),
      ),
      GoRoute(path: '/tenant-pick', builder: (_, _) => const TenantPickScreen()),
      // Шелл ролевой навигации: витрина + зоны ролей (staff/orders,
      // tenant/settings, platform, courier) + мои заказы. Guard-редиректы
      // ниже не зависят от вложенности маршрутов.
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: <RouteBase>[
          GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
          GoRoute(path: '/menu', builder: (_, _) => const MenuScreen()),
          GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
          GoRoute(path: '/my-orders', builder: (_, _) => const MyOrdersScreen()),
          GoRoute(path: '/profile', builder: (_, _) => const ProfileScreen()),
          GoRoute(
              path: '/staff/orders',
              builder: (_, _) => const StaffOrdersScreen()),
          GoRoute(
            path: '/tenant/settings',
            builder: (_, _) => const TenantSettingsScreen(),
          ),
          GoRoute(
            path: '/platform',
            builder: (_, _) => const PlatformUnavailableScreen(),
          ),
          GoRoute(path: '/courier', builder: (_, _) => const CourierScreen()),
        ],
      ),
      GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
      GoRoute(
        path: '/track/:orderId',
        builder: (context, state) => OrderTrackScreen(
          orderId: state.pathParameters['orderId']!,
          tenantSlug: state.uri.queryParameters['tenant'],
          guestToken: state.uri.queryParameters['token'],
        ),
      ),
    ],
  );
});