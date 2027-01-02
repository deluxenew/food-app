import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../domain/auth_user.dart';
import '../domain/user_role.dart';
import 'session_store.dart';

/// Сессия после login/register/otp-verify: токены + пользователь.
class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.user,
    this.tenantId,
    this.expiresIn,
  });

  final String accessToken;
  final AuthUser user;

  /// Id созданного тенанта — только register.
  final String? tenantId;

  /// T14.8: срок жизни access-токена в СЕКУНДАХ (`data.expiresIn` backend,
  /// дефолт backend JWT_ACCESS_TTL='15m' = 900). Аддитивное поле: у старого
  /// backend отсутствует → null. Приложение ретраит refresh РЕАКТИВНО (на 401,
  /// silent refresh с in-flight lock), поэтому proactive-таймер по этому
  /// полю не нужен; поле — зеркало контракта для клиентов/отладки.
  final int? expiresIn;
}

class AuthRepository {
  AuthRepository(this.api, this.session);

  final ApiClient api;
  final SessionStore session;

  /// POST /auth/login — backend принимает email ИЛИ телефон
  /// (ровно одно из полей); 5 неудач на identifier → lock 15 мин → 429.
  /// [expectedRole] (если задан) проверяется backend после пароля:
  /// при несовпадении роли — 403 FORBIDDEN без выдачи токенов.
  Future<AuthSession> login({
    String? email,
    String? phone,
    required String password,
    UserRole? expectedRole,
  }) async {
    final hasEmail = email != null && email.isNotEmpty;
    final body = <String, dynamic>{
      if (hasEmail) 'email': email else 'phone': phone,
      'password': password,
      if (expectedRole != null) 'expectedRole': expectedRole.apiValue,
    };
    final response = await api.dio.post('/auth/login', data: body);
    final payload = await _persistTokenPayload(response);
    return AuthSession(
      accessToken: payload.accessToken,
      user: payload.user,
      expiresIn: payload.expiresIn,
    );
  }

  /// POST /auth/register — регистрация staff-владельца точки:
  /// вложенный `tenant:{slug,name}`; ответ содержит tenantId.
  Future<AuthSession> register({
    required String email,
    required String password,
    required String name,
    required String tenantSlug,
  }) async {
    final response = await api.dio.post('/auth/register', data: <String, dynamic>{
      'email': email,
      'password': password,
      'name': name,
      'tenant': <String, dynamic>{'slug': tenantSlug, 'name': name},
    });
    final payload = await _persistTokenPayload(response);
    final data = api.unwrapObject(response);
    return AuthSession(
      accessToken: payload.accessToken,
      user: payload.user,
      tenantId: data['tenantId'] as String?,
      expiresIn: payload.expiresIn,
    );
  }

  /// POST /auth/customer-register?tenant=slug — клиент витрины паролем
  /// (роль CUSTOMER + карточка клиента в тенанте); 409 при занятом
  /// email/phone.
  Future<AuthSession> registerCustomer({
    required String name,
    required String email,
    required String? phone,
    required String password,
    required String tenantSlug,
  }) async {
    final response = await api.dio.post(
      '/auth/customer-register',
      queryParameters: <String, dynamic>{'tenant': tenantSlug},
      data: <String, dynamic>{
        'name': name,
        'email': email,
        'phone': phone,
        'password': password,
      },
    );
    final payload = await _persistTokenPayload(response);
    return AuthSession(
      accessToken: payload.accessToken,
      user: payload.user,
      expiresIn: payload.expiresIn,
    );
  }

  /// POST /auth/otp-request — запрос OTP-кода входа (канал telegram/email;
  /// код в ответе только в dev-окружении). Возвращает (channel, code?).
  Future<OtpRequestResult> otpRequest(
    String identifier, {
    String? tenantSlug,
    String? email,
  }) async {
    final response = await api.dio.post(
      '/auth/otp-request',
      data: <String, dynamic>{
        'identifier': identifier,
        if (tenantSlug != null && tenantSlug.isNotEmpty) 'tenant': tenantSlug,
        if (email != null && email.isNotEmpty) 'email': email,
      },
    );
    final data = api.unwrapObject(response);
    return OtpRequestResult(
      channel: data['channel'] as String? ?? '',
      expiresAt: data['expiresAt'] as String? ?? '',
      code: data['code'] as String?,
    );
  }

  /// POST /auth/otp-verify — проверка OTP-кода → сессия (может создать
  /// passwordless-аккаунт по identifier + name/email).
  Future<AuthSession> otpVerify(
    String identifier,
    String code, {
    String? tenantSlug,
    String? name,
    String? email,
  }) async {
    final response = await api.dio.post(
      '/auth/otp-verify',
      data: <String, dynamic>{
        'identifier': identifier,
        'code': code,
        if (tenantSlug != null && tenantSlug.isNotEmpty) 'tenant': tenantSlug,
        if (name != null && name.isNotEmpty) 'name': name,
        if (email != null && email.isNotEmpty) 'email': email,
      },
    );
    final payload = await _persistTokenPayload(response);
    return AuthSession(
      accessToken: payload.accessToken,
      user: payload.user,
      expiresIn: payload.expiresIn,
    );
  }

  /// POST /auth/password-change — смена пароля парольного аккаунта;
  /// ответ содержит свежий accessToken (переподписан) — сохраняем.
  Future<AuthUser> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await api.dio.post(
      '/auth/password-change',
      data: <String, dynamic>{
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
    final data = api.unwrapObject(response);
    final user = AuthUser.fromJson(
      data['user'] as Map<String, dynamic>? ?? <String, dynamic>{},
    );
    final accessToken = data['accessToken'] as String?;
    if (accessToken != null && accessToken.isNotEmpty) {
      await session.updateTokens(accessToken: accessToken);
    }
    await session.updateUser(user);
    return user;
  }

  /// GET /auth/me → {user, plan}; обновляем кэш сессии.
  Future<AuthUser> me() async {
    final response = await api.dio.get('/auth/me');
    final data = api.unwrapObject(response);
    final user = AuthUser.fromJson(
      data['user'] as Map<String, dynamic>? ?? <String, dynamic>{},
    );
    await session.updateUser(user);
    return user;
  }

  /// POST /auth/logout — backend гасит refresh-семью. T02: на нативных
  /// платформах у dio нет cookie-jar, backend читает токен как
  /// `readRefreshCookie(req) ?? dto.refreshToken` — поэтому refresh-токен
  /// отправляется В ТЕЛЕ (на web cookie-jар браузера приоритетнее, тело
  /// не мешает). Сессию чистим локально всегда: даже при сетевой ошибке
  /// или отсутствии сессии (идемпотентно, зеркало web-поведения).
  Future<void> logout() async {
    final refreshToken = session.refreshToken;
    try {
      await api.dio.post(
        '/auth/logout',
        data: <String, dynamic>{
          if (refreshToken != null && refreshToken.isNotEmpty) 'refreshToken': refreshToken,
        },
      );
    } finally {
      await session.clear();
    }
  }

  /// Токен-конверт → сохранение сессии (refresh-токен из Set-Cookie).
  /// T14.8: `data.expiresIn` (секунды access-токена) парсится в сессию.
  Future<_TokenPayload> _persistTokenPayload(Response<dynamic> response) async {
    final data = api.unwrapObject(response);
    final accessToken = data['accessToken'] as String?;
    if (accessToken == null || accessToken.isEmpty) {
      throw const ApiError(
        code: 'BAD_RESPONSE',
        message: 'Ответ backend без токена',
      );
    }
    final user = AuthUser.fromJson(
      data['user'] as Map<String, dynamic>? ?? <String, dynamic>{},
    );
    await session.save(
      accessToken: accessToken,
      refreshToken: ApiClient.extractRefreshToken(response),
      user: user,
    );
    return _TokenPayload(
      accessToken: accessToken,
      user: user,
      expiresIn: data['expiresIn'] as int?,
    );
  }
}

class _TokenPayload {
  const _TokenPayload({
    required this.accessToken,
    required this.user,
    this.expiresIn,
  });

  final String accessToken;
  final AuthUser user;
  final int? expiresIn;
}

/// Результат otp-request: канал доставки кода + dev-код (только dev).
class OtpRequestResult {
  const OtpRequestResult({
    required this.channel,
    required this.expiresAt,
    this.code,
  });

  final String channel;
  final String expiresAt;
  final String? code;
}
