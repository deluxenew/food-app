import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../auth/presentation/session_controller.dart';
import '../tenant_controller.dart';

/// Выбор витрины по slug + недавние точки (зеркало resolve-порядка web:
/// поддомен → query → конфиг → cookie → tenantSlug пользователя).
class TenantPickScreen extends ConsumerStatefulWidget {
  const TenantPickScreen({super.key});

  @override
  ConsumerState<TenantPickScreen> createState() => _TenantPickScreenState();
}

class _TenantPickScreenState extends ConsumerState<TenantPickScreen> {
  late final TextEditingController _slugController =
      TextEditingController(text: AppConfig.suggestedTenantSlug);

  @override
  void dispose() {
    _slugController.dispose();
    super.dispose();
  }

  Future<void> _open(String slug) async {
    final trimmed = slug.trim();
    if (trimmed.isEmpty) {
      return;
    }
    try {
      await ref.read(tenantControllerProvider.notifier).selectBySlug(trimmed);
      if (mounted) {
        // Дом курьера — кабинет (authHome()), остальным — витрина.
        final destination = ref.read(sessionControllerProvider).isCourier
            ? '/courier'
            : '/home';
        context.go(destination);
      }
    } catch (_) {
      // Ошибка в state.error (TenantController).
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tenantState = ref.watch(tenantControllerProvider);
    final isClosing = tenantState.tenant != null && !tenantState.tenant!.acceptsOrders;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tenantPickTitle)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.tenantPickSubtitle, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _slugController,
                    enabled: !tenantState.loading,
                    textInputAction: TextInputAction.done,
                    onSubmitted: _open,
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
                        : () => _open(_slugController.text),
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
                    Text(l10n.recentTenantsTitle,
                        style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: <Widget>[
                        for (final slug in tenantState.recentSlugs)
                          ActionChip(
                            avatar: const Icon(Icons.history, size: 16),
                            label: Text(slug),
                            onPressed: tenantState.loading ? null : () => _open(slug),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}