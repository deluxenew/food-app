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

  /// Таймаут сети (connect/receive).
  static const Duration requestTimeout = Duration(seconds: 15);
}
