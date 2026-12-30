import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';

/// Онбординг владельца без точки: вместо пустого экрана ввода слага —
/// объяснение ситуации и действия (обновить список / ввести слаг вручную).
///
/// Регистрация новой точки для уже авторизованного владельца на backend
/// отдельная задача (сейчас `POST /auth/register` создаёт новый аккаунт
/// владельца вместе с точкой), поэтому честный минимум — ретраи и ручной
/// ввод слага существующей точки.
class TenantOnboardingView extends StatelessWidget {
  const TenantOnboardingView({
    super.key,
    required this.isOwner,
    required this.busy,
    required this.onRetry,
    required this.onManualSlug,
  });

  final bool isOwner;
  final bool busy;
  final VoidCallback onRetry;
  final VoidCallback onManualSlug;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.storefront_outlined,
              size: 36,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          l10n.tenantOnboardingTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Text(
          isOwner
              ? l10n.tenantOnboardingOwnerBody
              : l10n.tenantOnboardingStaffBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: busy ? null : onRetry,
          icon: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh),
          label: Text(l10n.tenantOnboardingRetryButton),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: busy ? null : onManualSlug,
          icon: const Icon(Icons.link),
          label: Text(l10n.tenantOnboardingManualButton),
        ),
      ],
    );
  }
}
