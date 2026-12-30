import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/generated/app_localizations.dart';

/// Зона платформы (SUPER_ADMIN): полноценный кабинет — только в веб-клиенте
/// (`/platform/login`). Приложение не дублирует платформу (списки тенантов,
/// подписки, аналитика) — экран объясняет это и открывает страницу входа
/// в браузере через url_launcher.
class PlatformUnavailableScreen extends StatelessWidget {
  const PlatformUnavailableScreen({super.key});

  /// Страница входа платформы: базовый URL веб-клиента + фиксированный путь.
  static final Uri _platformLoginUrl =
      Uri.parse(AppConfig.platformUrl).resolve('/platform/login');

  Future<void> _openPlatform() async {
    await launchUrl(_platformLoginUrl, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.platformUnavailableTitle)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.computer, size: 56, color: theme.colorScheme.outline),
              const SizedBox(height: 12),
              Text(
                l10n.platformUnavailableMessage,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _openPlatform,
                icon: const Icon(Icons.open_in_new),
                label: Text(l10n.platformOpenBrowserButton),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
