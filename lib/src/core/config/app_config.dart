/// Конфигурация приложения.
///
/// Значения задаются через `--dart-define` при сборке/запуске
/// (секреты не храним — URL не секрет):
///
/// ```
/// flutter run -d chrome \
///   --dart-define=API_BASE_URL=https://api.example.com/api/v1
/// ```
class AppConfig {
  const AppConfig._();

  /// Базовый URL API: конверт `{data}`, префикс `/api/v1`.
  /// Dev-контур: localhost:4000 (backend из start.ps1).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:4000/api/v1',
  );

  /// Слаг точки, предлагаемый по умолчанию на экране выбора
  /// (пусто — экран ввода slug без подсказки).
  static const String suggestedTenantSlug = String.fromEnvironment(
    'DEFAULT_TENANT_SLUG',
    defaultValue: '',
  );

  /// Базовый URL веб-клиента (Nuxt-фронт `frontend/`): экран платформы
  /// в приложении открывает `/platform/login` по этому базовому URL.
  ///
  /// По умолчанию ПУСТО: dev-фолбэк `http://localhost:3000` применяет
  /// `PlatformLaunchPolicy` только в debug/тестах. Release-сборка ОБЯЗАНА
  /// передать реальный публичный домен через `--dart-define=PLATFORM_URL=...`
  /// (иначе экран покажет сообщение о неверной конфигурации и не откроет
  /// localhost). См. `features/platform/domain/platform_launch_policy.dart`.
  static const String platformUrl = String.fromEnvironment(
    'PLATFORM_URL',
    defaultValue: '',
  );

  /// Таймаут сети (connect/receive).
  static const Duration requestTimeout = Duration(seconds: 15);
}
