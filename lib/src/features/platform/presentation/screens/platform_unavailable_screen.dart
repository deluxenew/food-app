import 'package:flutter/foundation.dart' show kReleaseMode, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../domain/platform_launch_policy.dart';

/// Зона платформы (SUPER_ADMIN): полноценный кабинет — только в веб-клиенте
/// (`/platform/login`). Приложение не дублирует платформу (списки тенантов,
/// подписки, аналитика) — экран объясняет это и открывает страницу входа
/// в браузере через url_launcher.
class PlatformUnavailableScreen extends StatelessWidget {
  const PlatformUnavailableScreen({
    super.key,
    @visibleForTesting this.platformUrlOverride,
    @visibleForTesting this.releaseModeOverride,
  });

  /// Только для виджет-тестов: подмена `AppConfig.platformUrl` (константа
  /// окружения не меняется в рантайме).
  final String? platformUrlOverride;

  /// Только для виджет-тестов: подмена `kReleaseMode`.
  final bool? releaseModeOverride;

  PlatformLaunchDecision _decision() => PlatformLaunchPolicy.evaluate(
        rawUrl: platformUrlOverride ?? AppConfig.platformUrl,
        isRelease: releaseModeOverride ?? kReleaseMode,
      );

  Future<void> _openPlatform(
    BuildContext context,
    PlatformLaunchDecision decision,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);

    // Защита на уровне обработчика: даже если кнопка вызвана иначе,
    // не пытаемся открыть невалидный/localhost release-URL.
    if (!decision.canLaunch || decision.loginUri == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.platformUrlInvalidError)),
      );
      return;
    }

    try {
      final launched = await launchUrl(
        decision.loginUri!,
        mode: LaunchMode.externalApplication,
      );
      // url_launcher возвращает false, если приложение/обработчик не найден.
      // Результат нельзя «глотать»: сообщаем пользователю.
      if (!launched) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.platformOpenFailedError)),
        );
      }
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.platformOpenFailedError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final decision = _decision();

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
              if (decision.invalidConfiguration)
                _InvalidConfigurationCard(message: l10n.platformUrlInvalidError)
              else
                FilledButton.icon(
                  onPressed: () => _openPlatform(context, decision),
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

class _InvalidConfigurationCard extends StatelessWidget {
  const _InvalidConfigurationCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.error),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline, color: theme.colorScheme.error),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
