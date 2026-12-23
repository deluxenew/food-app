import 'dart:async';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../utils/uuid.dart';
import 'api_error.dart';
import 'session_tokens.dart';
import 'tenant_context.dart';

/// HTTP-клиент API (dio), зеркалирующий web-слой `services/api/http.ts`:
///
/// - сквозные заголовки: `X-Request-ID` (трассировка),
///   `X-Requested-With: XMLHttpRequest` (CSRF-гейт refresh/logout на backend),
///   `X-Tenant-Slug` (tenant-роуты), `Authorization: Bearer`;
/// - web: `withCredentials` — браузерный cookie-jar несёт httpOnly
///   refresh-токен (cross-origin запросы требуют credentials);
/// - захват refresh-токена из `Set-Cookie` на нативных платформах
///   (dart:io виден заголовок; на web httpOnly-cookie недоступен — там
///   cookie-jar браузера) и ротация при каждом refresh;
/// - refresh с in-flight lock на 401 (кроме auth-эндпоинтов) и повтором
///   исходного запроса; тело `{refreshToken}` — легаси-путь backend для
///   не-браузерных клиентов (cookie приоритетнее тела);
/// - одноразовый повтор идемпотентных GET при 408/502/503/504.
class ApiClient {
  ApiClient({required this.session, required this.tenant})
      : dio = Dio(
          BaseOptions(
            baseUrl: AppConfig.apiBaseUrl,
            contentType: Headers.jsonContentType,
            connectTimeout: AppConfig.requestTimeout,
            receiveTimeout: AppConfig.requestTimeout,
          ),
        ) {
    dio.interceptors.add(_ApiInterceptor(this));
  }

  final SessionTokens session;
  final TenantContext tenant;
  final Dio dio;

  /// Вызывается, когда refresh невозможен или не удался (401 везде) —
  /// вызывающая сторона гасит сессию и ведёт на экран входа.
  void Function()? onSessionExpired;

  static const Set<String> _authExactPaths = <String>{
    '/auth/login',
    '/auth/register',
    '/auth/customer-register',
    '/auth/refresh',
    '/auth/password-request',
    '/auth/password-reset',
    '/auth/password-change',
    '/auth/password-set',
  };

  static const Set<int> _transientStatuses = <int>{408, 502, 503, 504};

  /// Относительный путь запроса (без префикса baseUrl, напр. `/api/v1`).
  String relativePath(String path) {
    final prefix = Uri.parse(AppConfig.apiBaseUrl).path;
    if (prefix.isNotEmpty && path.startsWith(prefix)) {
      return path.substring(prefix.length);
    }
    return path;
  }

  bool isAuthPath(String path) {
    final relative = relativePath(path);
    return _authExactPaths.contains(relative) || relative.startsWith('/auth/otp-');
  }

  /// Refresh-токен из `Set-Cookie` (нативные платформы). На web возвращает
  /// null — httpOnly-cookie недоступен, там refresh живёт в cookie-jare.
  static String? extractRefreshToken(Response<dynamic> response) {
    const marker = 'refresh_token=';
    final cookies = response.headers.map['set-cookie'];
    if (cookies == null) {
      return null;
    }
    for (final cookie in cookies) {
      final trimmed = cookie.trim();
      if (trimmed.startsWith(marker)) {
        final value = trimmed.split(';').first.substring(marker.length);
        if (value.isNotEmpty) {
          return value;
        }
      }
    }
    return null;
  }

  /// Разворачивание конверта `{data: T}` (списки: `{data: T[], meta}`).
  dynamic unwrapData(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body.containsKey('data')) {
      return body['data'];
    }
    return body;
  }

  Map<String, dynamic> unwrapObject(Response<dynamic> response) {
    final data = unwrapData(response);
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return <String, dynamic>{};
  }

  List<dynamic> unwrapList(Response<dynamic> response) {
    final data = unwrapData(response);
    if (data is List) {
      return data;
    }
    return <dynamic>[];
  }

  /// meta списочных ответов (`page/pageSize/total/totalPages/hasMore`).
  Map<String, dynamic>? unwrapMeta(Response<dynamic> response) {
    final body = response.data;
    if (body is Map && body['meta'] is Map) {
      return Map<String, dynamic>.from(body['meta'] as Map);
    }
    return null;
  }

  void dispose() {
    dio.close(force: true);
  }
}

class _ApiInterceptor extends Interceptor {
  _ApiInterceptor(this.client);

  final ApiClient client;
  Completer<bool>? _refreshCompleter;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['X-Requested-With'] = 'XMLHttpRequest';
    options.headers['X-Request-ID'] = uuidV4();
    final slug = client.tenant.slug;
    if (slug != null && slug.isNotEmpty) {
      options.headers['X-Tenant-Slug'] = slug;
    }
    final accessToken = client.session.accessToken;
    if (accessToken != null && accessToken.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $accessToken';
    }
    // web: браузерный cookie-jar (httpOnly refresh) при cross-origin
    // запросах — DioOptions.extra['withCredentials'].
    options.extra['withCredentials'] = true;
    handler.next(options);
  }

  @override
  void onError(DioException error, ErrorInterceptorHandler handler) async {
    final requestOptions = error.requestOptions;
    final apiError = ApiError.fromDio(error);

    // Одноразовый повтор идемпотентных GET при сбоях/недоступности.
    if (apiError.status != null &&
        ApiClient._transientStatuses.contains(apiError.status!) &&
        requestOptions.method == 'GET' &&
        requestOptions.extra['transientRetried'] != true) {
      requestOptions.extra['transientRetried'] = true;
      await Future<void>.delayed(const Duration(milliseconds: 600));
      try {
        final response = await client.dio.fetch(requestOptions);
        return handler.resolve(response);
      } on DioException {
        return handler.reject(error);
      }
    }

    // 401 вне auth-эндпоинтов — refresh с in-flight lock и повтор запроса.
    if (apiError.isAuth &&
        !client.isAuthPath(requestOptions.uri.path) &&
        requestOptions.extra['noRefresh'] != true) {
      final refreshed = await _refreshWithLock();
      if (refreshed) {
        requestOptions.extra['noRefresh'] = true;
        try {
          final response = await client.dio.fetch(requestOptions);
          return handler.resolve(response);
        } on DioException {
          return handler.reject(error);
        }
      }
      client.onSessionExpired?.call();
    }

    handler.reject(error);
  }

  /// Refresh-семья: ротация токена + сохранение нового refresh-токена.
  /// Одновременные 401 ждут уже идущий refresh (один запрос на серию).
  Future<bool> _refreshWithLock() async {
    final inFlight = _refreshCompleter;
    if (inFlight != null) {
      return inFlight.future;
    }
    final completer = Completer<bool>();
    _refreshCompleter = completer;
    try {
      final refreshToken = client.session.refreshToken;
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(false);
        return false;
      }
      // Тело `{refreshToken}` — легаси-путь для не-браузерных клиентов
      // (на нативе cookie-jar пуст при старте приложения); на web
      // cookie приоритетнее тела, устаревшее тело безвредно.
      final response = await client.dio.post(
        '/auth/refresh',
        data: <String, dynamic>{'refreshToken': refreshToken},
        options: Options(extra: <String, dynamic>{'noRefresh': true}),
      );
      final data = client.unwrapObject(response);
      final accessToken = data['accessToken'] as String?;
      if (accessToken == null || accessToken.isEmpty) {
        completer.complete(false);
        return false;
      }
      await client.session.updateTokens(
        accessToken: accessToken,
        // Ротация: новый токен из Set-Cookie; null (web) — прежний остаётся.
        refreshToken: ApiClient.extractRefreshToken(response),
      );
      completer.complete(true);
      return true;
    } on DioException {
      completer.complete(false);
      return false;
    } finally {
      _refreshCompleter = null;
    }
  }
}
