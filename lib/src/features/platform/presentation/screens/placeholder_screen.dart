import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/generated/app_localizations.dart';

/// Роли-заголовки плейсхолдеров (platform / courier).
enum PlaceholderTitle { platform, courier }

/// Плейсхолдер персональной зоны (SUPER_ADMIN / COURIER):
/// функциональность выйдет в следующем обновлении — маршрут и вход есть.
class PlaceholderScreen extends ConsumerWidget {
  const PlaceholderScreen({required this.titleKey, super.key});

  final PlaceholderTitle titleKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final title = titleKey == PlaceholderTitle.platform
        ? l10n.platformPlaceholderTitle
        : l10n.courierPlaceholderTitle;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.construction,
                  size: 56, color: theme.colorScheme.outline),
              const SizedBox(height: 12),
              Text(l10n.placeholderMessage,
                  textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/menu'),
                child: Text(l10n.goToStoreButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}