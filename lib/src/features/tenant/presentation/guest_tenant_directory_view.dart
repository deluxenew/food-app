import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../domain/tenant_directory_entry.dart';
import 'guest_directory_controller.dart';
import 'tenant_controller.dart';

/// Гостевой сценарий выбора точки: дружелюбный каталог с поиском,
/// популярными точками, логотипами и метриками. Ручной ввод слага убран
/// в disclosure, чтобы техническое поле не спорило с каталогом.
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

  void _onQueryChanged(String value) {
    setState(() {}); // обновить видимость кнопки очистки
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(guestDirectoryProvider.notifier).search(value);
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    ref.read(guestDirectoryProvider.notifier).search('');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final directory = ref.watch(guestDirectoryProvider);
    final tenantState = ref.watch(tenantControllerProvider);
    final busy = tenantState.loading;
    final showSearchResults = directory.searched || directory.query.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Широкий экран (Windows/desktop/landscape): две колонки карточек.
        final twoColumns = constraints.maxWidth >= 700;
        const spacing = 12.0;
        final cardWidth = twoColumns
            ? (constraints.maxWidth - spacing) / 2
            : constraints.maxWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const _HeroBanner(),
            const SizedBox(height: 20),

            // --- Поиск ---------------------------------------------------
            TextField(
              controller: _searchController,
              enabled: !busy,
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
              decoration: InputDecoration(
                hintText: l10n.guestSearchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: MaterialLocalizations.of(context)
                            .clearButtonTooltip,
                        icon: const Icon(Icons.close),
                        onPressed: _clearSearch,
                      ),
              ),
            ),
            const SizedBox(height: 18),

            if (!showSearchResults) ...<Widget>[
              _SectionHeader(
                title: l10n.guestPopularTitle,
                icon: Icons.local_fire_department_outlined,
              ),
              const SizedBox(height: 10),
              if (directory.popularLoading && directory.popular.isEmpty)
                Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: <Widget>[
                    for (var i = 0; i < (twoColumns ? 4 : 3); i++)
                      _SkeletonCard(width: cardWidth),
                  ],
                )
              else if (directory.popular.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.guestPopularEmpty,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: <Widget>[
                    for (final entry in directory.popular)
                      _DirectoryCard(
                        entry: entry,
                        width: cardWidth,
                        enabled: !busy,
                        onTap: () => widget.onOpen(entry.slug),
                      ),
                  ],
                ),
            ],

            if (showSearchResults) ...<Widget>[
              _SectionHeader(
                title: l10n.guestSearchResultsTitle,
                icon: Icons.search,
                trailing: directory.searchLoading
                    ? null
                    : Text(
                        l10n.guestResultsCount(directory.results.length),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              if (directory.searchLoading)
                Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: <Widget>[
                    for (var i = 0; i < (twoColumns ? 4 : 3); i++)
                      _SkeletonCard(width: cardWidth),
                  ],
                )
              else if (directory.results.isEmpty)
                _GuestEmptyState(onRegister: () => context.push('/register'))
              else
                Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: <Widget>[
                    for (final entry in directory.results)
                      _DirectoryCard(
                        entry: entry,
                        width: cardWidth,
                        enabled: !busy,
                        onTap: () => widget.onOpen(entry.slug),
                      ),
                  ],
                ),
            ],

            const SizedBox(height: 22),
            const Divider(height: 1),

            // --- Ручной ввод слага (advanced) ----------------------------
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                leading: const Icon(Icons.link),
                title: Text(l10n.guestManualSlugTitle),
                children: <Widget>[
                  TextField(
                    controller: _slugController,
                    enabled: !busy,
                    textInputAction: TextInputAction.done,
                    onSubmitted: widget.onOpen,
                    decoration: InputDecoration(
                      labelText: l10n.tenantSlugLabel,
                      helperText: l10n.tenantSlugHint,
                      prefixIcon: const Icon(Icons.storefront_outlined),
                    ),
                  ),
                  if (tenantState.error != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        tenantState.error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => widget.onOpen(_slugController.text),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.openTenantButton),
                  ),
                ],
              ),
            ),

            // --- Недавние точки ------------------------------------------
            if (tenantState.recentSlugs.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.recentTenantsTitle,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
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
      },
    );
  }
}

/// Тёплый бренд-баннер первого экрана.
class _HeroBanner extends StatelessWidget {
  const _HeroBanner();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF4A2E1A), Color(0xFFB56A2E)],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFFB56A2E).withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.ramen_dining, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.guestHeroTitle,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.guestHeroSubtitle,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.icon, this.trailing});

  final String title;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(title, style: theme.textTheme.titleSmall),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

class _DirectoryCard extends StatelessWidget {
  const _DirectoryCard({
    required this.entry,
    required this.width,
    required this.enabled,
    required this.onTap,
  });

  final TenantDirectoryEntry entry;
  final double width;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final showPopular = entry.popular || entry.ordersCount30d > 0;

    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _TenantLogo(url: entry.logoUrl),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              entry.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (showPopular) ...<Widget>[
                            const SizedBox(width: 8),
                            _PopularBadge(label: l10n.guestPopularBadge),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              (entry.address != null &&
                                      entry.address!.trim().isNotEmpty)
                                  ? entry.address!
                                  : entry.slug,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (entry.ordersCount30d > 0) ...<Widget>[
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.local_fire_department,
                              size: 15,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              l10n.guestOrdersCount30d(entry.ordersCount30d),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right, color: theme.colorScheme.outline),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PopularBadge extends StatelessWidget {
  const _PopularBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _TenantLogo extends StatelessWidget {
  const _TenantLogo({this.url});

  final String? url;
  static const double _size = 60;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fallback = Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            theme.colorScheme.primary,
            theme.colorScheme.primary.withValues(alpha: 0.65),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Icon(Icons.storefront, color: Colors.white, size: 28),
    );

    if (url == null || url!.isEmpty) return fallback;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        url!,
        width: _size,
        height: _size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
          );
        },
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return SizedBox(
      width: width,
      child: Container(
        height: 88,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(height: 14, width: 140, color: color),
                  const SizedBox(height: 8),
                  Container(height: 11, width: 200, color: color),
                ],
              ),
            ),
          ],
        ),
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
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: <Widget>[
          Icon(Icons.search_off, size: 48, color: theme.colorScheme.outline),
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
