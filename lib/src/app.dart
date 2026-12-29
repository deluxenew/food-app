import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/di/providers.dart';
import 'core/l10n/generated/app_localizations.dart';
import 'core/presentation/theme_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/domain/role_login_routes.dart';
import 'features/auth/presentation/session_controller.dart';
import 'features/tenant/presentation/tenant_controller.dart';
import 'router/app_router.dart';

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
      _routeAfterAuth(next);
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

  /// Авторизовались, стоя на экране входа → ведём в зону роли.
  ///
  /// Guard-редирект не пересчитывается для push-маршрутов при refresh():
  /// go_router пересчитывает его по базовому маршруту стека, а не по
  /// открытому экрану входа (экран входа открывается через context.push).
  /// Поэтому навигация явная (go) — она заменяет стек и не оставляет
  /// тупика на экране входа. Регистрация ведёт себя сама (go('/home')).
  void _routeAfterAuth(AuthState session) {
    final router = ref.read(routerProvider);
    if (session.isAuthenticated) {
      final loc = router.routerDelegate.currentConfiguration.matches.last
          .matchedLocation;
      final isLoginRoute = loc == '/login' || roleLoginRoutes.containsKey(loc);
      if (isLoginRoute) {
        router.go(_authHome(session));
        return;
      }
    }
    router.refresh();
  }

  /// Дом роли: платформа → курьер → витрина точки → выбор витрины.
  String _authHome(AuthState session) {
    if (session.isPlatformAdmin) {
      return '/platform';
    }
    if (session.isCourier) {
      return '/courier';
    }
    if (ref.read(tenantControllerProvider).hasTenant) {
      return '/home';
    }
    return '/tenant-pick';
  }
}