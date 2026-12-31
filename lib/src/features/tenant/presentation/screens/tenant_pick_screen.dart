import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../router/smart_home.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../domain/tenant_membership.dart';
import '../guest_tenant_directory_view.dart';
import '../my_tenants_controller.dart';
import '../tenant_controller.dart';
import 'tenant_onboarding_view.dart';

/// Выбор точки.
///
/// Режимы (см. [TenantPickMode]):
/// - гость/обычный вход: ручной ввод слага + недавние точки;
/// - персонал с доступными точками: список только своих точек
///   (`GET /users/me/tenants`, фолбэк — tenantSlug сессии); при одной
///   точке — автоматический выбор и переход в дом роли;
/// - владелец без точек: онбординг вместо пустого ввода;
/// - прочий персонал без точек: пустое состояние + ручной ввод.
class TenantPickScreen extends ConsumerStatefulWidget {
  const TenantPickScreen({super.key});

  @override
  ConsumerState<TenantPickScreen> createState() => _TenantPickScreenState();
}

class _TenantPickScreenState extends ConsumerState<TenantPickScreen> {
  late final TextEditingController _slugController =
      TextEditingController(text: AppConfig.suggestedTenantSlug);

  /// Авто-выбор единственной точки уже пытались (защита от цикла).
  bool _autoSelectTried = false;

  /// В режиме онбординга владелец может раскрыть ручной ввод слага.
  bool _manualVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapMemberships());
  }

  @override
  void dispose() {
    _slugController.dispose();
    super.dispose();
  }

  void _bootstrapMemberships() {
    if (!mounted) {
      return;
    }
    final session = ref.read(sessionControllerProvider);
    // Список точек нужен только авторизованным тенантным ролям; гостю
    // достаточно ручного ввода (публичный /tenant/info).
    if (session.isAuthenticated &&
        !session.isPlatformAdmin &&
        !session.isCourier) {
      ref.read(myTenantsProvider.notifier).load();
    }
  }

  Future<void> _retryMemberships() {
    return ref.read(myTenantsProvider.notifier).load(force: true);
  }

  Future<void> _open(String slug) async {
    final trimmed = slug.trim();
    if (trimmed.isEmpty) {
      return;
    }
    try {
      await ref.read(tenantControllerProvider.notifier).selectBySlug(trimmed);
      if (mounted) {
        // Дом роли: курьер — кабинет, остальные (включая персонал и
        // владельца) — ролевой шелл /home с их навигацией.
        final destination =
            roleHomeRoute(ref.read(sessionControllerProvider).role);
        context.go(destination);
      }
    } catch (_) {
      // Ошибка — в state.error (TenantController), экран покажет её.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tenantState = ref.watch(tenantControllerProvider);
    final session = ref.watch(sessionControllerProvider);
    final myTenants = ref.watch(myTenantsProvider);

    final isTenantRole = session.isAuthenticated &&
        !session.isPlatformAdmin &&
        !session.isCourier;
    final preparing = isTenantRole && !myTenants.loaded;
    final mode = tenantPickModeFor(
      session: session,
      tenants: myTenants.tenants,
    );
    final isOwnerOnboarding = mode == TenantPickMode.onboarding;
    // Гость получает богатый каталог (поиск/популярные); логику
    // авторизованных ролей ниже не меняем.
    final isGuest = !session.isAuthenticated;

    // Одна доступная точка — выбираем автоматически (один раз).
    ref.listen<MyTenantsState>(myTenantsProvider, (previous, next) {
      if (_autoSelectTried || !next.loaded || next.tenants.length != 1) {
        return;
      }
      if (ref.read(tenantControllerProvider).hasTenant) {
        return;
      }
      _autoSelectTried = true;
      _open(next.tenants.single.slug);
    });

    // AppBar остаётся хромом экрана выбора; онбординг-владельца
    // дублирует свой заголовок уже в теле (иконка + заголовок + текст).
    final title = isGuest
        ? l10n.guestTenantPickTitle
        : switch (mode) {
            TenantPickMode.choose ||
            TenantPickMode.onboarding =>
              l10n.tenantPickChooseTitle,
            TenantPickMode.empty ||
            TenantPickMode.manual =>
              l10n.tenantPickTitle,
          };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              // Гостевой каталог — широкий (2 колонки карточек на desktop);
              // формы авторизованных ролей остаются узкими.
              constraints: BoxConstraints(maxWidth: isGuest ? 980 : 460),
              child: preparing
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : isGuest
                      ? GuestTenantDirectoryBody(onOpen: _open)
                      : isOwnerOnboarding && !_manualVisible
                          ? TenantOnboardingView(
                              isOwner: true,
                              busy: myTenants.loading || tenantState.loading,
                              onRetry: _retryMemberships,
                              onManualSlug: () =>
                                  setState(() => _manualVisible = true),
                            )
                          : _PickForm(
                          l10n: l10n,
                          theme: theme,
                          tenantState: tenantState,
                          mode: mode,
                          tenants: myTenants.tenants,
                          slugController: _slugController,
                          onOpen: _open,
                          onRetry: _retryMemberships,
                        ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Основной контент экрана: список доступных точек, пустой баннер,
/// ручной ввод слага и недавние точки.
class _PickForm extends StatelessWidget {
  const _PickForm({
    required this.l10n,
    required this.theme,
    required this.tenantState,
    required this.mode,
    required this.tenants,
    required this.slugController,
    required this.onOpen,
    required this.onRetry,
  });

  final AppLocalizations l10n;
  final ThemeData theme;
  final TenantState tenantState;
  final TenantPickMode mode;
  final List<TenantMembership> tenants;
  final TextEditingController slugController;
  final Future<void> Function(String slug) onOpen;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final isClosing =
        tenantState.tenant != null && !tenantState.tenant!.acceptsOrders;
    final showAccessibleList =
        mode == TenantPickMode.choose && tenants.isNotEmpty;
    final showEmptyBanner = mode == TenantPickMode.empty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showAccessibleList) ...<Widget>[
          Text(l10n.tenantPickAccessibleTitle,
              style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(l10n.tenantPickAccessibleSubtitle,
              style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          for (final TenantMembership tenant in tenants)
            _TenantTile(
              tenant: tenant,
              enabled: !tenantState.loading,
              onTap: () => onOpen(tenant.slug),
            ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 12),
        ] else
          Text(
            mode == TenantPickMode.choose
                ? l10n.tenantPickAccessibleSubtitle
                : l10n.tenantPickSubtitle,
            style: theme.textTheme.bodyMedium,
          ),
        if (showEmptyBanner) ...<Widget>[
          const SizedBox(height: 16),
          _EmptyTenantsBanner(
            message: l10n.tenantOnboardingStaffBody,
            onRetry: onRetry,
            busy: tenantState.loading,
          ),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: slugController,
          enabled: !tenantState.loading,
          textInputAction: TextInputAction.done,
          onSubmitted: onOpen,
          decoration: InputDecoration(
            labelText: l10n.tenantSlugLabel,
            helperText: l10n.tenantSlugHint,
            prefixIcon: const Icon(Icons.storefront_outlined),
          ),
        ),
        if (tenantState.error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            tenantState.error!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: tenantState.loading
              ? null
              : () => onOpen(slugController.text),
          child: tenantState.loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.openTenantButton),
        ),
        if (isClosing) ...<Widget>[
          const SizedBox(height: 12),
          Chip(
            avatar: const Icon(Icons.storefront, size: 18),
            label: Text(l10n.tenantClosedBadge),
          ),
        ],
        if (tenantState.recentSlugs.isNotEmpty) ...<Widget>[
          const SizedBox(height: 24),
          Text(l10n.recentTenantsTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final slug in tenantState.recentSlugs)
                ActionChip(
                  avatar: const Icon(Icons.history, size: 16),
                  label: Text(slug),
                  onPressed:
                      tenantState.loading ? null : () => onOpen(slug),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TenantTile extends StatelessWidget {
  const _TenantTile({
    required this.tenant,
    required this.enabled,
    required this.onTap,
  });

  final TenantMembership tenant;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasName =
        tenant.name != null && tenant.name!.trim().isNotEmpty;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        enabled: enabled,
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(Icons.storefront,
              size: 20, color: theme.colorScheme.onPrimaryContainer),
        ),
        title: Text(tenant.displayName),
        subtitle: hasName ? Text(tenant.slug) : null,
        trailing: const Icon(Icons.chevron_right),
        onTap: enabled ? onTap : null,
      ),
    );
  }
}

class _EmptyTenantsBanner extends StatelessWidget {
  const _EmptyTenantsBanner({
    required this.message,
    required this.onRetry,
    required this.busy,
  });

  final String message;
  final Future<void> Function() onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest
            .withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline,
              size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: theme.textTheme.bodySmall),
          ),
          IconButton(
            onPressed: busy ? null : onRetry,
            icon: busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh, size: 20),
          ),
        ],
      ),
    );
  }
}
