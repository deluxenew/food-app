import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/generated/app_localizations.dart';
import '../features/auth/presentation/session_controller.dart';
import '../features/cart/presentation/cart_controller.dart';
import '../features/tenant/presentation/my_tenants_controller.dart';
import '../features/tenant/presentation/tenant_controller.dart';
import '../features/tenant/presentation/tenant_switcher.dart';
import 'offline_banner.dart';
import 'role_navigation.dart';
import 'smart_home.dart';

/// Ролевая оболочка приложения: элементы навигации рендерятся из роли
/// сессии (`shellNavItems`), а не захардкожены. Зоны staff/orders,
/// tenant/settings, platform и courier включены в шелл как маршруты
/// (`app_router.dart`), поэтому у персонала на «Главной» есть явный путь
/// в заказы точки.
///
/// Адаптив: 3–5 элементов → нижняя панель; 1–2 или более 5 → боковой
/// рельс (`useRailNavigation`). AppBar шелла (логотип + название точки)
/// только на вкладках витрины, кроме «Главной»: там брендинг живёт в
/// hero-экране, а экраны зон имеют собственные AppBar'ы (заголовок +
/// действия) — шелл их не дублирует.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final offline = results.isEmpty ||
          results.every((result) => result == ConnectivityResult.none);
      if (offline != _offline) {
        setState(() => _offline = offline);
      }
    });
    // Список доступных точек нужен шеллу для переключателя (только роли
    // с потенциально несколькими точками); гость/курьер/клиент не грузят.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final session = ref.read(sessionControllerProvider);
      if (session.isAuthenticated &&
          isTenantSwitcherRole(session.role)) {
        ref.read(myTenantsProvider.notifier).load();
      }
    });
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final location = GoRouterState.of(context).matchedLocation;
    final tenantState = ref.watch(tenantControllerProvider);
    final tenant = tenantState.tenant;
    final cart = ref.watch(cartControllerProvider);
    final session = ref.watch(sessionControllerProvider);
    // Смена сессии/роли пересчитывает элементы: FoodApp слушает
    // sessionControllerProvider и делает refresh роутера.
    final items = shellNavItems(session);
    final rail = useRailNavigation(items);
    // Переключатель точек — только ролям с >1 доступной точкой.
    final accessibleTenants = ref.watch(myTenantsProvider).tenants;
    final showTenantSwitcher = canSwitchTenants(
      session: session,
      accessibleTenantCount: accessibleTenants.length,
    );

    // Индекс выбранного элемента по текущему маршруту. Для маршрутов
    // шелла вне набора роли (например, /my-orders у персонала) в панели
    // выбирается «Главная» (NavigationBar требует валидный индекс),
    // в рельсе — ничего (selectedIndex допустимо null).
    var selected = items.indexWhere(
        (item) => location.startsWith(shellNavItemRoute(item)));

    // На «Главной» AppBar шелла скрыт (hero-брендинг точки). Зоны
    // (заказы/настройки/платформа/курьер/мои заказы) имеют собственные
    // AppBar'ы — шелл не добавляет свой, иначе двойная шапка.
    final isHome = location == '/home';
    final hasShellAppBar = !isHome &&
        (location.startsWith('/menu') ||
            location.startsWith('/cart') ||
            location.startsWith('/profile'));

    final content = Column(
      children: <Widget>[
        if (_offline) OfflineBanner(message: l10n.offlineBanner),
        // Ключ по точке: при переключении тенанта текущий экран зоны
        // пересоздаётся и перезапрашивает данные уже под новую точку,
        // хотя маршрут (зона роли) сохраняется.
        Expanded(
          child: KeyedSubtree(
            key: ValueKey<String>(
              'tenant-scope:${tenant?.id ?? tenant?.slug ?? 'none'}',
            ),
            child: widget.child,
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: hasShellAppBar
          ? AppBar(
              // Логотип точки (если задан) — слева от названия.
              leading: tenant?.branding.logoUrl != null
                  ? Padding(
                      padding: const EdgeInsets.all(6),
                      child: ClipOval(
                        child: CachedNetworkImage(
                          imageUrl: tenant!.branding.logoUrl!,
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              const SizedBox(width: 36, height: 36),
                          errorWidget: (_, _, _) =>
                              const Icon(Icons.storefront, size: 28),
                        ),
                      ),
                    )
                  : null,
              title: Text(tenant?.name ?? l10n.appTitle),
            )
          : null,
      body: SafeArea(
        // На «Главной» AppBar нет — экранируем статус-бар сами;
        // низ уже обработан Scaffold (NavigationBar — persistent footer).
        top: isHome,
        bottom: false,
        // У Scaffold нет параметра navigationRail (Flutter 3.41): в режиме
        // рельса навигация — боковая колонка тела, иначе обычный контент.
        child: rail
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Отдельный SafeArea для рельса: на зонах верхний
                  // SafeArea шелла выключен (свой AppBar у зоны), поэтому
                  // кнопка переключателя не уходит под статус-бар.
                  SafeArea(
                    top: true,
                    bottom: false,
                    right: false,
                    child: NavigationRail(
                      selectedIndex: selected < 0 ? null : selected,
                      onDestinationSelected: (index) =>
                          context.go(shellNavItemRoute(items[index])),
                      labelType: NavigationRailLabelType.all,
                      leading: showTenantSwitcher
                          ? const TenantSwitcherRailAction()
                          : null,
                      destinations: <NavigationRailDestination>[
                        for (final item in items)
                          NavigationRailDestination(
                            icon: _navIcon(item, cart.itemCount),
                            label: Text(_navLabel(l10n, item)),
                          ),
                      ],
                    ),
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
      bottomNavigationBar: rail
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Полоса переключателя точек — только для STAFF с
                // несколькими точками (для owner/manager — рельс).
                if (showTenantSwitcher) const TenantSwitcherStrip(),
                NavigationBar(
                  selectedIndex: selected < 0 ? 0 : selected,
                  onDestinationSelected: (index) =>
                      context.go(shellNavItemRoute(items[index])),
                  destinations: <NavigationDestination>[
                    for (final item in items)
                      NavigationDestination(
                        icon: _navIcon(item, cart.itemCount),
                        label: _navLabel(l10n, item),
                      ),
                  ],
                ),
              ],
            ),
    );
  }

  /// Иконка элемента навигации. Бейдж скрываем при пустой корзине:
  /// Badge.count иначе рисует «0».
  Widget _navIcon(ShellNavItem item, int cartCount) => switch (item) {
        ShellNavItem.home => const Icon(Icons.home_outlined),
        ShellNavItem.menu => const Icon(Icons.restaurant_menu),
        ShellNavItem.cart => cartCount > 0
            ? Badge.count(
                count: cartCount,
                child: const Icon(Icons.shopping_cart_outlined),
              )
            : const Icon(Icons.shopping_cart_outlined),
        ShellNavItem.myOrders => const Icon(Icons.history),
        ShellNavItem.profile => const Icon(Icons.person_outline),
        ShellNavItem.staffOrders => const Icon(Icons.receipt_long),
        ShellNavItem.tenantSettings => const Icon(Icons.settings_outlined),
        ShellNavItem.platform => const Icon(Icons.admin_panel_settings),
        ShellNavItem.courier => const Icon(Icons.delivery_dining),
      };

  /// Подпись элемента навигации (ARB — локализованы).
  String _navLabel(AppLocalizations l10n, ShellNavItem item) => switch (item) {
        ShellNavItem.home => l10n.navHome,
        ShellNavItem.menu => l10n.navMenu,
        ShellNavItem.cart => l10n.navCart,
        ShellNavItem.myOrders => l10n.navMyOrders,
        ShellNavItem.profile => l10n.navProfile,
        ShellNavItem.staffOrders => l10n.navStaffOrders,
        ShellNavItem.tenantSettings => l10n.navTenantSettings,
        ShellNavItem.platform => l10n.navPlatform,
        ShellNavItem.courier => l10n.navCourier,
      };
}