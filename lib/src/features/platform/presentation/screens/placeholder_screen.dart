import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/generated/app_localizations.dart';

/// Плейсхолдер зоны платформы (SUPER_ADMIN): личный кабинет платформы
/// выйдет в следующем обновлении — маршрут и вход уже есть.
class PlaceholderScreen extends ConsumerWidget {
  const PlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.platformPlaceholderTitle)),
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
                onPressed: () => context.go('/home'),
                child: Text(l10n.goToStoreButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}