/// Токен-контекст сессии (синхронный кэш для интерцепторов dio).
///
/// Реализация — SessionStore auth-фичи (secure storage + кэш);
/// core-слой не зависит от фич, только от этого контракта.
abstract class SessionTokens {
  String? get accessToken;

  String? get refreshToken;

  /// Ротация токенов (refresh): null-аргументы оставляют прежние значения.
  Future<void> updateTokens({String? accessToken, String? refreshToken});
}
