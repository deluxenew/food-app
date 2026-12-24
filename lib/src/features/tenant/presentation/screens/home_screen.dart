import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/error_view.dart';
import '../../../../widgets/product_card.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../../menu/domain/menu_product.dart';
import '../../../menu/presentation/menu_controller.dart';
import '../../../menu/presentation/screens/product_sheet.dart';
import '../../domain/tenant_info.dart';
import '../tenant_controller.dart';

/// Главная витрины: брендинг точки (hero-градиент, логотип, статус
/// «Открыто/Закрыто»), инфо-полоса (мин. заказ, доставка, часы сегодня),
/// быстрые категории и «Популярное». Зеркало главной web-витрины (`/`).
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Точка гарантирована guard-редиректом, но при восстановленной
    // сессии tenant может ещё не подтянут — тихо грузим его; меню и
    // корзина подтягиваются при входе на главную (персист per-tenant).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = ref.read(tenantControllerProvider);
      if (state.tenant == null) {
        final slug = ref.read(tenantContextProvider).slug;
        if (slug != null && slug.isNotEmpty) {
          // restoreFor гасит ошибку (null) — экран ниже покажет
          // ErrorView/fallback по состоянию контроллера.
          ref.read(tenantControllerProvider.notifier).restoreFor(slug);
        }
      }
      ref.read(menuControllerProvider.notifier).load();
      final tenant = ref.read(tenantControllerProvider).tenant;
      if (tenant != null) {
        ref.read(cartControllerProvider.notifier).loadFor(tenant.slug);
      }
    });
  }

  void _openProduct(MenuProduct product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ProductSheet(product: product),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tenantState = ref.watch(tenantControllerProvider);
    final menu = ref.watch(menuControllerProvider);
    final tenant = tenantState.tenant;

    if (tenant == null) {
      return tenantState.loading
          ? const Center(child: CircularProgressIndicator())
          : ErrorView(
              message: tenantState.error ?? l10n.tenantLoadError,
              onRetry: () => context.go('/tenant-pick'),
            );
    }
    if (menu.loading && menu.categories.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (menu.error != null && menu.categories.isEmpty) {
      return ErrorView(
        message: menu.error!,
        onRetry: () => ref.read(menuControllerProvider.notifier).load(),
      );
    }

    final popular = menu.categories
        .expand((category) => category.products)
        .take(4)
        .toList();

    return RefreshIndicator(
      onRefresh: () => ref.read(menuControllerProvider.notifier).load(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: <Widget>[
          _hero(tenant, l10n),
          const SizedBox(height: 16),
          _infoCard(tenant, l10n),
          if (menu.categories.isNotEmpty) ...<Widget>[
            const SizedBox(height: 24),
            Text(l10n.homeCategoriesTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final category in menu.categories)
                  ActionChip(
                    avatar: const Icon(Icons.restaurant, size: 16),
                    label: Text(category.name),
                    onPressed: () => context.go('/menu'),
                  ),
              ],
            ),
          ],
          if (popular.isNotEmpty) ...<Widget>[
            const SizedBox(height: 24),
            Row(
              children: <Widget>[
                Expanded(
                  child:
                      Text(l10n.homePopularTitle, style: theme.textTheme.titleLarge),
                ),
                TextButton(
                  onPressed: () => context.go('/menu'),
                  child: Text(l10n.homeAllMenuLink),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final product in popular)
              ProductCard(product: product, onTap: () => _openProduct(product)),
          ],
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long),
              title: Text(l10n.myOrdersTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/my-orders'),
            ),
          ),
        ],
      ),
    );
  }

  /// Hero: градиент брендов точки, логотип, статус, теглайн и CTA в меню.
  Widget _hero(TenantInfo tenant, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final primary =
        AppTheme.parseColor(tenant.branding.primaryColor, AppTheme.defaultPrimary);
    final accent =
        AppTheme.parseColor(tenant.branding.accentColor, AppTheme.defaultAccent);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[primary, Color.lerp(primary, accent, 0.55)!],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _logo(tenant),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      tenant.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _statusPill(tenant.isOpenNow, l10n),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.homeTagline,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: Colors.white.withValues(alpha: 0.9)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: primary,
            ),
            onPressed: () => context.go('/menu'),
            child: Text(l10n.homeOpenMenuButton),
          ),
        ],
      ),
    );
  }

  /// Логотип точки: фото либо фоллбэк-иконка на полупрозрачном круге.
  Widget _logo(TenantInfo tenant) {
    const icon = Icon(Icons.storefront, size: 28, color: Colors.white);
    const circle = BoxDecoration(
      color: Color(0x33FFFFFF),
      shape: BoxShape.circle,
    );
    final logoUrl = tenant.branding.logoUrl;
    if (logoUrl == null || logoUrl.isEmpty) {
      return Container(
        width: 56,
        height: 56,
        decoration: circle,
        child: const Center(child: icon),
      );
    }
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: logoUrl,
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        placeholder: (_, _) => const SizedBox(width: 56, height: 56),
        errorWidget: (_, _, _) => Container(
          width: 56,
          height: 56,
          decoration: circle,
          child: const Center(child: icon),
        ),
      ),
    );
  }

  /// Пилюля «Открыто/Закрыто» на градиенте hero.
  Widget _statusPill(bool open, AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x33FFFFFF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            open ? Icons.check_circle_outline : Icons.do_not_disturb_on_outlined,
            size: 14,
            color: Colors.white,
          ),
          const SizedBox(width: 6),
          Text(
            open ? l10n.homeOpenBadge : l10n.homeClosedBadge,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }

  /// Инфо-полоса: мин. заказ, доставка, часы сегодня (зеркало web `/`).
  Widget _infoCard(TenantInfo tenant, AppLocalizations l10n) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: <Widget>[
            _infoRow(l10n.homeMinOrderLabel, Money.format(tenant.minOrderKopecks)),
            const Divider(height: 1),
            _infoRow(
              l10n.deliveryFeeLabel,
              tenant.deliveryBaseFeeKopecks == 0
                  ? l10n.freeLabel
                  : Money.format(tenant.deliveryBaseFeeKopecks),
            ),
            const Divider(height: 1),
            _infoRow(l10n.homeTodayLabel, _todayHours(tenant, l10n)),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  /// «Часы сегодня» — тот же день-в-день расчёт, что у isOpenNow
  /// (ночное окно через полночь не трактуется; авторитет — backend).
  String _todayHours(TenantInfo tenant, AppLocalizations l10n) {
    final hours = tenant.workingHours;
    if (hours == null) {
      return l10n.homeHoursAllDay;
    }
    const dayKeys = <String>['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final today = dayKeys[DateTime.now().weekday - 1];
    final windows = hours
        .where((entry) => entry.day.toLowerCase() == today)
        .toList();
    if (windows.isEmpty) {
      return l10n.homeDayOff;
    }
    return windows.map((entry) => '${entry.opensAt}–${entry.closesAt}').join(', ');
  }
}