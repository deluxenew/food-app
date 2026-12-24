import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/di/providers.dart';
import 'core/l10n/generated/app_localizations.dart';
import 'core/presentation/theme_controller.dart';
import 'core/theme/app_theme.dart';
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
    ref.listen<AuthState>(sessionControllerProvider, (previous, next) {
      final slug = next.user?.tenantSlug;
      if (next.isAuthenticated && slug != null && slug.isNotEmpty) {
        // Точка пользователя проставляется в контекст (X-Tenant-Slug):
        // курьер/персонал попадают в свои зоны без выбора витрины.
        ref.read(tenantContextProvider).slug = slug;
        if (ref.read(tenantControllerProvider).tenant?.slug != slug) {
          // TenantInfo подтягивается тихо (тема/витрина); сбой — UI сам решит.
          ref.read(tenantControllerProvider.notifier).restoreFor(slug);
        }
      }
      ref.read(routerProvider).refresh();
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
}