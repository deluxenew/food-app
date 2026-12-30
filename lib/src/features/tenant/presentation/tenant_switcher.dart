import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../domain/tenant_membership.dart';
import 'my_tenants_controller.dart';
import 'tenant_controller.dart';

/// Быстрый переключатель текущей точки в shell: боттом-шит со списком
/// доступных точек (из `GET /users/me/tenants` с фолбэком сессии) и
/// переходом на полный экран «Все точки» (`/tenant-pick`).
///
/// Само переключение идёт через [TenantController.selectBySlug]: он
/// атомарно обновляет X-Tenant-Slug контекст и TenantInfo; shell по ключу
/// тенанта перестраивает текущую зону, сохраняя маршрут (зона роли не
/// меняется — роль пользователя одна).
Future<void> showTenantSwitcherSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const TenantSwitcherSheet(),
  );
}

/// Компактная кнопка для `NavigationRail.leading` (owner/manager).
class TenantSwitcherRailAction extends ConsumerWidget {
  const TenantSwitcherRailAction({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Tooltip(
      message: l10n.changeTenantButton,
      child: IconButton.filledTonal(
        iconSize: 22,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        padding: EdgeInsets.zero,
        icon: const Icon(Icons.storefront_outlined),
        onPressed: () => showTenantSwitcherSheet(context),
      ),
    );
  }
}

/// Тонкая полоса текущей точки над нижней NavigationBar (STAFF с
/// несколькими точками). В одну строку: точка + действие «Сменить точку».
class TenantSwitcherStrip extends ConsumerWidget {
  const TenantSwitcherStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tenant = ref.watch(tenantControllerProvider).tenant;
    final fallbackSlug =
        ref.watch(sessionControllerProvider).user?.tenantSlug;
    final currentName = tenant?.name ?? fallbackSlug ?? '—';

    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      child: InkWell(
        onTap: () => showTenantSwitcherSheet(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          child: Row(
            children: <Widget>[
              Icon(Icons.storefront_outlined,
                  size: 18, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      l10n.currentTenantLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      currentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.swap_horiz,
                  size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 4),
              Text(
                l10n.changeTenantButton,
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Шит выбора точки: текущая точка, список доступных, «Все точки».
class TenantSwitcherSheet extends ConsumerStatefulWidget {
  const TenantSwitcherSheet({super.key});

  @override
  ConsumerState<TenantSwitcherSheet> createState() =>
      _TenantSwitcherSheetState();
}

class _TenantSwitcherSheetState extends ConsumerState<TenantSwitcherSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _switchTo(TenantMembership tenant) async {
    final currentSlug = ref.read(tenantControllerProvider).tenant?.slug ??
        ref.read(sessionControllerProvider).user?.tenantSlug;
    if (tenant.slug == currentSlug) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(tenantControllerProvider.notifier)
          .selectBySlug(tenant.slug);
      if (!mounted) {
        return;
      }
      // Маршрут не меняем: зона роли сохраняется; shell пересоздаёт
      // экран зоны по ключу tenant.id и данные грузятся под новую точку.
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = ref.read(tenantControllerProvider).error;
      });
    }
  }

  void _openAllTenants() {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    // Полный экран выбора (список + ручной ввод + недавние).
    router.push('/tenant-pick');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tenants = ref.watch(myTenantsProvider).tenants;
    final tenantState = ref.watch(tenantControllerProvider);
    final currentSlug = tenantState.tenant?.slug ??
        ref.watch(sessionControllerProvider).user?.tenantSlug;
    final currentName = tenantState.tenant?.name ?? currentSlug ?? '—';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l10n.changeTenantButton, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                Icon(Icons.check_circle_outline,
                    size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${l10n.currentTenantLabel}: $currentName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: ListView(
                  shrinkWrap: true,
                  children: <Widget>[
                    for (final TenantMembership tenant in tenants)
                      _TenantOption(
                        tenant: tenant,
                        selected: tenant.slug == currentSlug,
                        enabled: !_busy,
                        onTap: () => _switchTo(tenant),
                      ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(_error!,
                  style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _openAllTenants,
              icon: const Icon(Icons.apps),
              label: Text(l10n.allTenantsButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _TenantOption extends StatelessWidget {
  const _TenantOption({
    required this.tenant,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final TenantMembership tenant;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasName = tenant.name != null && tenant.name!.trim().isNotEmpty;
    return ListTile(
      enabled: enabled,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: CircleAvatar(
        backgroundColor: selected
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest,
        child: Icon(Icons.storefront_outlined,
            size: 20,
            color: selected
                ? theme.colorScheme.onPrimaryContainer
                : theme.colorScheme.onSurfaceVariant),
      ),
      title: Text(tenant.displayName),
      subtitle: hasName ? Text(tenant.slug) : null,
      trailing: selected
          ? Icon(Icons.check, color: theme.colorScheme.primary)
          : const Icon(Icons.chevron_right),
      onTap: enabled ? onTap : null,
    );
  }
}
