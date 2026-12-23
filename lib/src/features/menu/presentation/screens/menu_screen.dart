import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../widgets/error_view.dart';
import '../../../../widgets/product_card.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../../tenant/presentation/tenant_controller.dart';
import '../../domain/menu_product.dart';
import '../menu_controller.dart';
import 'product_sheet.dart';

/// Витрина: категории + поиск (клиентский фильтр, как на web: весь список
/// приходит одним GET /menu).
class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  @override
  void initState() {
    super.initState();
    // Точка гарантирована guard-редиректом; грузим меню при входе.
    // Корзина тоже подтягивается per-tenant: иначе addLine сохранит
    // запись с пустым slug и бейдж/корзина разъедутся с персистом.
    WidgetsBinding.instance.addPostFrameCallback((_) {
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
    final menu = ref.watch(menuControllerProvider);

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            onChanged: (value) =>
                ref.read(menuControllerProvider.notifier).setQuery(value),
            decoration: InputDecoration(
              hintText: l10n.searchHint,
              prefixIcon: const Icon(Icons.search),
              isDense: true,
            ),
          ),
        ),
        Expanded(child: _buildBody(menu)),
      ],
    );
  }

  Widget _buildBody(MenuState menu) {
    final l10n = AppLocalizations.of(context);
    if (menu.loading && menu.categories.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (menu.error != null && menu.categories.isEmpty) {
      return ErrorView(
        message: menu.error!,
        onRetry: () => ref.read(menuControllerProvider.notifier).load(),
      );
    }
    final categories = menu.visible;
    if (categories.isEmpty) {
      return Center(child: Text(l10n.menuEmpty));
    }
    return RefreshIndicator(
      onRefresh: () => ref.read(menuControllerProvider.notifier).load(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          for (final category in categories) ..._categoryWidgets(category),
        ],
      ),
    );
  }

  List<Widget> _categoryWidgets(MenuCategory category) {
    final theme = Theme.of(context);
    return <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
        child: Text(category.name, style: theme.textTheme.titleLarge),
      ),
      if (category.description != null && category.description!.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child:
              Text(category.description!, style: theme.textTheme.bodySmall),
        ),
      for (final product in category.products)
        ProductCard(product: product, onTap: () => _openProduct(product)),
      const SizedBox(height: 8),
    ];
  }
}