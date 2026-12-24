import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/generated/app_localizations.dart';
import '../features/auth/presentation/session_controller.dart';
import '../features/cart/presentation/cart_controller.dart';
import '../features/tenant/presentation/tenant_controller.dart';
import 'offline_banner.dart';

/// Оболочка витрины: AppBar (название точки + вход персонала) и нижняя
/// навигация Меню/Корзина/Профиль с бейджем корзины.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const List<String> _tabs = <String>['/home', '/menu', '/cart', '/profile'];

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
    final tenant = ref.watch(tenantControllerProvider).tenant;
    final session = ref.watch(sessionControllerProvider);
    final cart = ref.watch(cartControllerProvider);

    var index = 0;
    if (location.startsWith('/menu')) {
      index = 1;
    } else if (location.startsWith('/cart')) {
      index = 2;
    } else if (location.startsWith('/profile')) {
      index = 3;
    }

    // На «Главной» AppBar скрыт: брендинг точки живёт в hero-экране;
    // вход персонала (staff) доступен с других вкладок и из профиля.
    final isHome = location == '/home';
    return Scaffold(
      appBar: isHome ? null : AppBar(
        // Логотип точки (если задан) — слева от названия на всех вкладках.
        leading: tenant?.branding.logoUrl != null
            ? Padding(
                padding: const EdgeInsets.all(6),
                child: ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: tenant!.branding.logoUrl!,
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => const SizedBox(width: 36, height: 36),
                    errorWidget: (_, _, _) =>
                        const Icon(Icons.storefront, size: 28),
                  ),
                ),
              )
            : null,
        title: Text(tenant?.name ?? l10n.appTitle),
        actions: <Widget>[
          if (session.isStaff)
            IconButton(
              icon: const Icon(Icons.receipt_long),
              tooltip: l10n.staffEntryButton,
              onPressed: () => context.push('/staff/orders'),
            ),
        ],
      ),
      body: SafeArea(
        // На «Главной» AppBar нет — экранируем статус-бар сами;
        // низ уже обработан Scaffold (NavigationBar — persistent footer).
        top: isHome,
        bottom: false,
        child: Column(
          children: <Widget>[
            if (_offline) OfflineBanner(message: l10n.offlineBanner),
            Expanded(child: widget.child),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (target) => context.go(_tabs[target]),
        destinations: <Widget>[
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.restaurant_menu),
            label: l10n.navMenu,
          ),
          NavigationDestination(
            // Бейдж скрываем при пустой корзине: Badge.count иначе рисует «0».
            icon: cart.itemCount > 0
                ? Badge.count(
                    count: cart.itemCount,
                    child: const Icon(Icons.shopping_cart_outlined),
                  )
                : const Icon(Icons.shopping_cart_outlined),
            label: l10n.navCart,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            label: l10n.navProfile,
          ),
        ],
      ),
    );
  }
}