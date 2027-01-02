import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/auth/domain/auth_user.dart';

import '../fakes/fake_http_adapter.dart';

/// T10: `onSessionExpired` вызывается ТОЛЬКО при достоверном отказе сервера
/// (401 на refresh: TOKEN_INVALID/TOKEN_REUSED) или отсутствии refresh-токена.
/// Сетевой сбой/5xx при refresh — retryable: сессия сохраняется, ошибка
/// уходит вызывающей стороне (ApiError NETWORK/TIMEOUT).

ApiClient _api(FakeHttpClientAdapter adapter, SessionStore session) {
  final api = ApiClient(
    session: session,
    tenant: TenantContext()..slug = 'demo-shaurma',
  );
  api.dio.httpClientAdapter = adapter;
  return api;
}

Future<SessionStore> _session() async {
  final session = SessionStore(MemorySecureStore());
  await session.save(
    accessToken: 'access-old',
    refreshToken: 'refresh-abc',
    user: AuthUser.fromJson(<String, dynamic>{
      'id': 'u1',
      'name': 'Тест',
      'email': 'test@example.local',
      'role': 'CUSTOMER',
      'hasPassword': true,
    }),
  );
  return session;
}

FakeResponse _unauthorized(_) => FakeResponse(
      statusCode: 401,
      body: <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'TOKEN_INVALID',
          'message': 'Нужна авторизация',
        },
      },
    );

void main() {
  group('ApiClient refresh: onSessionExpired (T10)', () {
    test('сетевой сбой refresh → сессия жива, onSessionExpired НЕ вызван', () async {
      final session = await _session();
      final api = _api(
        FakeHttpClientAdapter((options) {
          if (options.uri.path.endsWith('/auth/refresh')) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
              message: 'сеть недоступна',
            );
          }
          return _unauthorized(options);
        }),
        session,
      );
      var expiredCalled = false;
      api.onSessionExpired = () => expiredCalled = true;

      await expectLater(
        api.dio.get('/orders'),
        throwsA(isA<DioException>()),
      );

      expect(expiredCalled, isFalse);
      expect(session.current, isNotNull);
      expect(session.accessToken, 'access-old');
      expect(session.refreshToken, 'refresh-abc');
      api.dispose();
    });

    test('таймаут refresh → сессия жива, onSessionExpired НЕ вызван', () async {
      final session = await _session();
      final api = _api(
        FakeHttpClientAdapter((options) {
          if (options.uri.path.endsWith('/auth/refresh')) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.receiveTimeout,
              message: 'timeout',
            );
          }
          return _unauthorized(options);
        }),
        session,
      );
      var expiredCalled = false;
      api.onSessionExpired = () => expiredCalled = true;

      await expectLater(
        api.dio.get('/orders'),
        throwsA(isA<DioException>()),
      );

      expect(expiredCalled, isFalse);
      expect(session.current, isNotNull);
      api.dispose();
    });

    test('5xx на refresh → retryable: сессия жива, onSessionExpired НЕ вызван', () async {
      final session = await _session();
      final api = _api(
        FakeHttpClientAdapter((options) {
          if (options.uri.path.endsWith('/auth/refresh')) {
            return FakeResponse(statusCode: 502, body: <String, dynamic>{});
          }
          return _unauthorized(options);
        }),
        session,
      );
      var expiredCalled = false;
      api.onSessionExpired = () => expiredCalled = true;

      await expectLater(
        api.dio.get('/orders'),
        throwsA(isA<DioException>()),
      );

      expect(expiredCalled, isFalse);
      expect(session.current, isNotNull);
      api.dispose();
    });

    test('достоверный отказ 401 на refresh → onSessionExpired вызван', () async {
      final session = await _session();
      final api = _api(
        FakeHttpClientAdapter((options) {
          if (options.uri.path.endsWith('/auth/refresh')) {
            return FakeResponse(
              statusCode: 401,
              body: <String, dynamic>{
                'error': <String, dynamic>{
                  'code': 'TOKEN_INVALID',
                  'message': 'Refresh-токен не найден',
                },
              },
            );
          }
          return _unauthorized(options);
        }),
        session,
      );
      var expiredCalled = false;
      api.onSessionExpired = () => expiredCalled = true;

      await expectLater(
        api.dio.get('/orders'),
        throwsA(isA<DioException>()),
      );

      expect(expiredCalled, isTrue);
      api.dispose();
    });

    test('refresh-токена нет вовсе → достоверный отказ, onSessionExpired вызван', () async {
      final session = SessionStore(MemorySecureStore());
      await session.save(
        accessToken: 'access-old',
        user: AuthUser.fromJson(<String, dynamic>{
          'id': 'u1',
          'name': 'Тест',
          'email': 'test@example.local',
          'role': 'CUSTOMER',
          'hasPassword': true,
        }),
      );
      final api = _api(FakeHttpClientAdapter(_unauthorized), session);
      var expiredCalled = false;
      api.onSessionExpired = () => expiredCalled = true;

      await expectLater(
        api.dio.get('/orders'),
        throwsA(isA<DioException>()),
      );

      expect(expiredCalled, isTrue);
      // Refresh-запроса не было вовсе — токен не предъявлялся.
      expect(session.refreshToken, isNull);
      api.dispose();
    });
  });

  group('ApiClient._authExactPaths (T10)', () {
    test('customer-entry в списке auth-путей (refresh не запускается)', () {
      final api = _api(
        FakeHttpClientAdapter(_unauthorized),
        SessionStore(MemorySecureStore()),
      );
      expect(api.isAuthPath('/auth/customer-entry'), isTrue);
      expect(api.isAuthPath('/api/v1/auth/customer-entry'), isTrue);
      expect(api.isAuthPath('/auth/customer-register'), isTrue);
      expect(api.isAuthPath('/orders'), isFalse);
      expect(api.isAuthPath('/auth/me'), isFalse);
      api.dispose();
    });
  });
}