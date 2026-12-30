/// Решение о возможности открыть веб-платформу из нативного/веб-приложения.
///
/// Вынесено из виджета как чистая логика, чтобы политика release-конфигурации
/// тестировалась без переопределения констант окружения и `kReleaseMode`
/// (последний в `flutter test` всегда false).
class PlatformLaunchDecision {
  const PlatformLaunchDecision._({
    required this.canLaunch,
    this.loginUri,
    this.invalidConfiguration = false,
  });

  /// Конфигурация валидна, [loginUri] можно открывать.
  factory PlatformLaunchDecision.ready(Uri loginUri) =>
      PlatformLaunchDecision._(canLaunch: true, loginUri: loginUri);

  /// Release-сборка без реального PLATFORM_URL (пусто или localhost):
  /// ссылку открывать нельзя — показываем сообщение о конфигурации.
  factory PlatformLaunchDecision.invalidConfiguration() =>
      const PlatformLaunchDecision._(
        canLaunch: false,
        invalidConfiguration: true,
      );

  final bool canLaunch;
  final Uri? loginUri;
  final bool invalidConfiguration;
}

/// Политика валидации `PLATFORM_URL` и построения ссылки на `/platform/login`.
class PlatformLaunchPolicy {
  const PlatformLaunchPolicy._();

  /// Dev-контур по умолчанию (когда PLATFORM_URL не задан в debug/тестах).
  static const String devPlatformUrl = 'http://localhost:3000';

  static const Set<String> _localhostHosts = <String>{
    'localhost',
    '127.0.0.1',
    '::1',
    '0.0.0.0',
  };

  static bool isLocalhostUrl(String rawUrl) {
    final host = Uri.tryParse(rawUrl.trim())?.host.toLowerCase() ?? '';
    return _localhostHosts.contains(host);
  }

  /// [rawUrl] — значение `AppConfig.platformUrl` (пустая строка, если
  /// `--dart-define=PLATFORM_URL` не передан).
  /// [isRelease] — `kReleaseMode` в прод-коде; в тестах передаётся явно.
  static PlatformLaunchDecision evaluate({
    required String rawUrl,
    required bool isRelease,
  }) {
    final raw = rawUrl.trim();

    // Жёсткая защита release: увезти пользователя на localhost или на
    // несуществующий хост нельзя — это ошибка сборки/конфигурации.
    if (isRelease && (raw.isEmpty || isLocalhostUrl(raw))) {
      return PlatformLaunchDecision.invalidConfiguration();
    }

    // В debug/тестах незаданный URL → локальный dev-фолбэк.
    final base = raw.isEmpty ? devPlatformUrl : raw;
    final uri = Uri.tryParse(base);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return PlatformLaunchDecision.invalidConfiguration();
    }

    return PlatformLaunchDecision.ready(uri.resolve('/platform/login'));
  }
}
