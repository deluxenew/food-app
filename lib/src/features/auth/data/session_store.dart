import 'dart:convert';

import '../../../core/network/session_tokens.dart';
import '../../../core/storage/secure_key_value_store.dart';
import '../domain/auth_user.dart';

/// Сессия: синхронный кэш в памяти (для интерцепторов dio) +
/// персист в secure storage (Keychain/Keystore/Credential Manager).
class StoredSession {
  const StoredSession({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });

  final String accessToken;
  final String? refreshToken;
  final AuthUser user;
}

class SessionStore implements SessionTokens {
  SessionStore(this.store);

  final SecureKeyValueStore store;
  StoredSession? _current;

  @override
  String? get accessToken => _current?.accessToken;

  @override
  String? get refreshToken => _current?.refreshToken;

  StoredSession? get current => _current;

  AuthUser? get user => _current?.user;

  static const String _accessKey = 'session.access_token';
  static const String _refreshKey = 'session.refresh_token';
  static const String _userKey = 'session.user';

  /// Загрузка сессии при старте приложения. Платформенный сбой
  /// (например, нет libsecret на Linux-десктопе) → старт без сессии.
  Future<void> bootstrap() async {
    try {
      final access = await store.read(_accessKey);
      final userJson = await store.read(_userKey);
      if (access == null || access.isEmpty || userJson == null) {
        _current = null;
        return;
      }
      final refresh = await store.read(_refreshKey);
      _current = StoredSession(
        accessToken: access,
        refreshToken: refresh,
        user: AuthUser.fromJson(
          jsonDecode(userJson) as Map<String, dynamic>,
        ),
      );
    } catch (_) {
      _current = null;
    }
  }

  /// Сохранение пары токенов + пользователя (login/register/otp-verify).
  /// refreshToken: из Set-Cookie на нативе; null на web (cookie-jar браузера).
  Future<void> save({
    required String accessToken,
    String? refreshToken,
    required AuthUser user,
  }) async {
    _current = StoredSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      user: user,
    );
    await _persist();
  }

  /// Ротация после refresh: null refreshToken оставляет прежний.
  @override
  Future<void> updateTokens({String? accessToken, String? refreshToken}) async {
    final current = _current;
    if (current == null) {
      return;
    }
    _current = StoredSession(
      accessToken: accessToken ?? current.accessToken,
      refreshToken: refreshToken ?? current.refreshToken,
      user: current.user,
    );
    await _persist();
  }

  Future<void> updateUser(AuthUser user) async {
    final current = _current;
    if (current == null) {
      return;
    }
    _current = StoredSession(
      accessToken: current.accessToken,
      refreshToken: current.refreshToken,
      user: user,
    );
    await _persist();
  }

  /// Гашение сессии (logout / refresh-фейл): кэш очищен всегда,
  /// ошибки storage не критичны.
  Future<void> clear() async {
    _current = null;
    try {
      await store.delete(_accessKey);
      await store.delete(_refreshKey);
      await store.delete(_userKey);
    } catch (_) {
      // кэш уже очищен — достаточно
    }
  }

  Future<void> _persist() async {
    final current = _current;
    if (current == null) {
      return;
    }
    try {
      await store.write(_accessKey, current.accessToken);
      final refresh = current.refreshToken;
      if (refresh != null) {
        await store.write(_refreshKey, refresh);
      }
      await store.write(_userKey, jsonEncode(current.user.toJson()));
    } catch (_) {
      // storage недоступен — сессия живёт в памяти до рестарта
    }
  }
}
