import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/di/providers.dart';
import 'core/l10n/generated/app_localizations.dart';
import 'core/presentation/theme_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/role_login_routes.dart';
import 'features/auth/presentation/session_controller.dart';
import 'features/tenant/presentation/my_tenants_controller.dart';
import 'features/tenant/presentation/tenant_controller.dart';
import 'router/app_router.dart';
import 'router/smart_home.dart';

/// Корень приложения: тема (брендинг точки + режим), локализация ru,
/// маршрутизация; bootstrap сессии и навешивание onSessionExpired.
class FoodApp extends ConsumerStatefulWidget {
  const FoodApp({super.key});

  @override
  ConsumerState<FoodApp> createState() => _FoodAppState();
}

class _FoodAppState extends ConsumerState<FoodApp> {
  @override
  void initState() {
    super.initState();
    // Инициализация после первого кадра: refresh-колбэк + bootstrap.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      ref.read(apiClientProvider).onSessionExpired = () async {
        await ref.read(sessionControllerProvider.notifier).onSessionExpired();
      };
      await ref.read(sessionControllerProvider.notifier).bootstrap();
      final user = ref.read(sessionControllerProvider).user;
      if (user?.tenantSlug != null) {
        await ref
            .read(tenantControllerProvider.notifier)
            .restoreFor(user!.tenantSlug);
      } else {
        // Гость: по умолчанию открывается последняя использованная точка.
        await ref.read(tenantControllerProvider.notifier).restoreLast();
      }
      if (mounted) {
        ref.read(routerProvider).refresh();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Смена сессии/точки → пересчёт guard-редиректов.
    ref.listen<AuthState>(sessionControllerProvider, (previous, next) async {
      final slug = next.user?.tenantSlug;
      if (next.isAuthenticated && slug != null && slug.isNotEmpty) {
        // Точка пользователя проставляется в контекст (X-Tenant-Slug):
        // курьер/персонал попадают в свои зоны без выбора витрины.
        ref.read(tenantContextProvider).slug = slug;
        if (ref.read(tenantControllerProvider).tenant?.slug != slug) {
          // TenantInfo подтягивается ДО навигации: guard не пустит на
          // витрину без выбранной точки, иначе гонка refresh до загрузки.
          await ref.read(tenantControllerProvider.notifier).restoreFor(slug);
        }
      }
      await _routeAfterAuth(next);
    });
    ref.listen<TenantState>(tenantControllerProvider, (_, _) {
      ref.read(routerProvider).refresh();
    });

    final tenant = ref.watch(tenantControllerProvider).tenant;
    final seed = AppTheme.parseColor(
      tenant?.branding.primaryColor,
      AppTheme.defaultPrimary,
    );
    final themeMode = ref.watch(themeControllerProvider);

    return MaterialApp.router(
      routerConfig: ref.watch(routerProvider),
      // Контекст выше MaterialApp локализацию не имеет — заголовок
      // генерируется уже внутри приложения.
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(seed),
      darkTheme: AppTheme.dark(seed),
      themeMode: themeMode,
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }

  /// Авторизовались, стоя на экране входа → ведём в умный дом роли.
  ///
  /// Guard-редирект не пересчитывается для push-маршрутов при refresh():
  /// go_router пересчитывает его по базовому маршруту стека, а не по
  /// открытому экрану входа (экран входа открывается через context.push).
  /// Поэтому навигация явная (go) — она заменяет стек и не оставляет
  /// тупика на экране входа. Регистрация ведёт себя сама (go('/home')).
  Future<void> _routeAfterAuth(AuthState session) async {
    final router = ref.read(routerProvider);
    if (session.isAuthenticated) {
      final loc = router.routerDelegate.currentConfiguration.matches.last
          .matchedLocation;
      final isLoginRoute = loc == '/login' || roleLoginRoutes.containsKey(loc);
      if (isLoginRoute) {
        await _navigateSmartHome(session, router);
        return;
      }
    }
    router.refresh();
  }

  /// Умный дом для tenant-less персонала:
  /// 1. платформа/курьер — сразу в свою зону (им не нужна TenantInfo);
  /// 2. точка уже выбрана — в ролевой шелл (`/home`);
  /// 3. иначе подтягиваем доступные точки (`GET /users/me/tenants`
  ///    с фолбэком на `tenantSlug` сессии): одна → авто-выбор и `/home`;
  ///    несколько/ноль → `/tenant-pick` (экран сам покажет список,
  ///    онбординг владельца или пустое состояние).
  Future<void> _navigateSmartHome(AuthState session, GoRouter router) async {
    if (session.isPlatformAdmin) {
      router.go('/platform');
      return;
    }
    if (session.isCourier) {
      router.go('/courier');
      return;
    }
    if (ref.read(tenantControllerProvider).hasTenant) {
      // Единый контракт домов: STAFF → /staff/orders, остальные → /home.
      router.go(roleHomeRoute(session.role));
      return;
    }

    final tenants =
        await ref.read(myTenantsProvider.notifier).load();
    final decision = resolveSmartHome(
      session: session,
      tenants: tenants,
      hasSelectedTenant: false,
    );

    final slug = decision.autoSelectSlug;
    if (slug != null) {
      try {
        // Выбираем точку ДО навигации: guard не пустит на /home без
        // TenantInfo (иначе гонка редиректа в /tenant-pick).
        await ref.read(tenantControllerProvider.notifier).selectBySlug(slug);
      } catch (_) {
        router.go('/tenant-pick');
        return;
      }
    }
    router.go(decision.route);
  }
}