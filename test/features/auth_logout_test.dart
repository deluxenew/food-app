import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/auth_repository.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/auth/domain/auth_user.dart';

import '../fakes/fake_http_adapter.dart';

/// T02: logout гасит refresh-семью на ВСЕХ платформах. На нативе у dio нет
/// cookie-jar — backend читает `readRefreshCookie(req) ?? dto.refreshToken`,
/// поэтому refresh-токен отправляется в теле запроса. Локальная сессия
/// очищается всегда: даже при сетевой ошибке или отсутствии сессии.

AuthRepository _repo(FakeHttpClientAdapter adapter, SessionStore session) {
  final api = ApiClient(
    session: session,
    tenant: TenantContext()..slug = 'demo-shaurma',
  );
  api.dio.httpClientAdapter = adapter;
  return AuthRepository(api, session);
}

AuthUser _user() => AuthUser.fromJson(<String, dynamic>{
      'id': 'u1',
      'name': 'Тест',
      'email': 'test@example.local',
      'role': 'CUSTOMER',
      'hasPassword': true,
    });

FakeResponse _ok(_) => FakeResponse(statusCode: 201, body: <String, dynamic>{});

void main() {
  group('AuthRepository.logout (T02)', () {
    test('refresh-токен сессии уходит в теле запроса; сессия очищается', () async {
      final session = SessionStore(MemorySecureStore());
      await session.save(
        accessToken: 'access-1',
        refreshToken: 'refresh-token-abc',
        user: _user(),
      );
      final adapter = FakeHttpClientAdapter(_ok);
      await _repo(adapter, session).logout();

      expect(adapter.requests.single.method, 'POST');
      expect(adapter.requests.single.path, endsWith('/auth/logout'));
      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body['refreshToken'], 'refresh-token-abc');
      expect(session.current, isNull);
    });

    test('сетевая ошибка — локальная сессия всё равно очищается', () async {
      final session = SessionStore(MemorySecureStore());
      await session.save(
        accessToken: 'access-1',
        refreshToken: 'refresh-token-abc',
        user: _user(),
      );
      final adapter = FakeHttpClientAdapter((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionTimeout,
          message: 'сеть недоступна',
        );
      });

      await expectLater(_repo(adapter, session).logout(), throwsA(isA<DioException>()));
      expect(session.current, isNull);
    });

    test('web-подобный путь (refresh-токена нет) — тело без refreshToken, без деградации', () async {
      final session = SessionStore(MemorySecureStore());
      await session.save(accessToken: 'access-1', user: _user()); // web: токен в cookie-jar
      final adapter = FakeHttpClientAdapter(_ok);
      await _repo(adapter, session).logout();

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body.containsKey('refreshToken'), isFalse);
      expect(session.current, isNull);
    });

    test('сессии нет вовсе — запрос уходит пустым телом, не падает', () async {
      final session = SessionStore(MemorySecureStore());
      final adapter = FakeHttpClientAdapter(_ok);
      await _repo(adapter, session).logout();

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body, isEmpty);
      expect(session.current, isNull);
    });
  });
}