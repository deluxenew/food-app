import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../domain/tenant_directory_entry.dart';
import 'guest_directory_controller.dart';
import 'tenant_controller.dart';

/// Гостевой сценарий выбора точки: живой поиск по названию/адресу/слагу,
/// секция «Популярные точки», пустое состояние с регистрацией своей точки
/// и ручной ввод слага (прежний флоу).
///
/// Логику авторизованных ролей не меняет: этот виджет монтируется только
/// для неаутентифицированного гостя (см. TenantPickScreen).
class GuestTenantDirectoryBody extends ConsumerStatefulWidget {
  const GuestTenantDirectoryBody({required this.onOpen, super.key});

  /// Выбор точки по слагу (TenantPickScreen._open: selectBySlug + навигация).
  final Future<void> Function(String slug) onOpen;

  @override
  ConsumerState<GuestTenantDirectoryBody> createState() =>
      _GuestTenantDirectoryBodyState();
}

class _GuestTenantDirectoryBodyState
    extends ConsumerState<GuestTenantDirectoryBody> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _slugController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(guestDirectoryProvider.notifier).loadPopular();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _slugController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(guestDirectoryProvider.notifier).search(value);
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    ref.read(guestDirectoryProvider.notifier).search('');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final directory = ref.watch(guestDirectoryProvider);
    final tenantState = ref.watch(tenantControllerProvider);
    final busy = tenantState.loading;
    final query = directory.query;
    final showSearchResults = directory.searched || query.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // --- Поиск -------------------------------------------------------
        TextField(
          controller: _searchController,
          enabled: !busy,
          textInputAction: TextInputAction.search,
          onChanged: _onSearchChanged,
          decoration: InputDecoration(
            hintText: l10n.guestSearchHint,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                    icon: const Icon(Icons.close),
                    onPressed: _clearSearch,
                  ),
          ),
        ),
        const SizedBox(height: 16),

        // --- Популярные (пустой запрос) ----------------------------------
        if (!showSearchResults) ...<Widget>[
          Text(l10n.guestPopularTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          if (directory.popularLoading && directory.popular.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (directory.popular.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.guestPopularEmpty,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            )
          else
            for (final entry in directory.popular)
              _DirectoryCard(
                entry: entry,
                enabled: !busy,
                onTap: () => widget.onOpen(entry.slug),
              ),
        ],

        // --- Результаты поиска / пустое состояние ------------------------
        if (showSearchResults) ...<Widget>[
          Text(
            l10n.guestSearchResultsTitle,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          if (directory.searchLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (directory.results.isEmpty)
            _GuestEmptyState(onRegister: () => context.push('/register'))
          else
            for (final entry in directory.results)
              _DirectoryCard(
                entry: entry,
                enabled: !busy,
                onTap: () => widget.onOpen(entry.slug),
              ),
        ],

        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 12),

        // --- Ручной ввод слага (прежний флоу + недавние) -----------------
        Text(l10n.guestManualSlugTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        TextField(
          controller: _slugController,
          enabled: !busy,
          textInputAction: TextInputAction.done,
          onSubmitted: widget.onOpen,
          decoration: InputDecoration(
            labelText: l10n.tenantSlugLabel,
            helperText: l10n.tenantSlugHint,
            prefixIcon: const Icon(Icons.link),
          ),
        ),
        if (tenantState.error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            tenantState.error!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy ? null : () => widget.onOpen(_slugController.text),
          child: busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.openTenantButton),
        ),
        if (tenantState.recentSlugs.isNotEmpty) ...<Widget>[
          const SizedBox(height: 20),
          Text(l10n.recentTenantsTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final slug in tenantState.recentSlugs)
                ActionChip(
                  avatar: const Icon(Icons.history, size: 16),
                  label: Text(slug),
                  onPressed: busy ? null : () => widget.onOpen(slug),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _DirectoryCard extends StatelessWidget {
  const _DirectoryCard({
    required this.entry,
    required this.enabled,
    required this.onTap,
  });

  final TenantDirectoryEntry entry;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        enabled: enabled,
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(Icons.storefront_outlined,
              size: 20, color: theme.colorScheme.onPrimaryContainer),
        ),
        title: Text(
          entry.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          entry.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: enabled ? onTap : null,
      ),
    );
  }
}

class _GuestEmptyState extends StatelessWidget {
  const _GuestEmptyState({required this.onRegister});

  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: <Widget>[
          Icon(Icons.search_off, size: 44, color: theme.colorScheme.outline),
          const SizedBox(height: 12),
          Text(
            l10n.guestSearchEmptyTitle,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            l10n.guestSearchEmptyBody,
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRegister,
            icon: const Icon(Icons.add_business_outlined),
            label: Text(l10n.guestRegisterShopButton),
          ),
        ],
      ),
    );
  }
}
