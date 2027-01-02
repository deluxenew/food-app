import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/auth_repository.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';

import '../../fakes/fake_http_adapter.dart';

/// T14.8: TTL-контракт auth — `data.expiresIn` (секунды жизни access-токена)
/// парсится в AuthSession на login/register/otp-verify; у старого backend
/// поля нет → null. Приложение ретраит refresh реактивно на 401 (silent
/// refresh с in-flight lock), proactive-таймер не нужен — фолбэк backend
/// 900 с не задействуется намеренно.

void main() {
  test('login: data.expiresIn доезжает до AuthSession', () async {
    final session = SessionStore(MemorySecureStore());
    final api = ApiClient(session: session, tenant: TenantContext());
    api.dio.httpClientAdapter = FakeHttpClientAdapter((options) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{
          'data': <String, dynamic>{
            'accessToken': 'tok',
            'expiresIn': 1800,
            'user': <String, dynamic>{
              'id': 'u1',
              'name': 'Владелец',
              'email': 'owner@demo.local',
              'role': 'TENANT_OWNER',
              'hasPassword': true,
            },
          },
        },
      );
    });
    final repository = AuthRepository(api, session);

    final auth = await repository.login(email: 'owner@demo.local', password: 'x');

    expect(auth.accessToken, 'tok');
    expect(auth.expiresIn, 1800);
  });

  test('login: старый backend без expiresIn → null (фолбэк-поведение)', () async {
    final session = SessionStore(MemorySecureStore());
    final api = ApiClient(session: session, tenant: TenantContext());
    api.dio.httpClientAdapter = FakeHttpClientAdapter((options) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{
          'data': <String, dynamic>{
            'accessToken': 'tok',
            'user': <String, dynamic>{
              'id': 'u1',
              'name': 'Владелец',
              'email': 'owner@demo.local',
              'role': 'TENANT_OWNER',
              'hasPassword': true,
            },
          },
        },
      );
    });
    final repository = AuthRepository(api, session);

    final auth = await repository.login(email: 'owner@demo.local', password: 'x');

    expect(auth.expiresIn, isNull);
  });
}
