import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/tenant/data/tenant_repository.dart';

import '../fakes/fake_http_adapter.dart';

void main() {
  test('getBySlug: bootstrap-запрос несёт X-Tenant-Slug явно', () async {
    final api = ApiClient(
      session: SessionStore(MemorySecureStore()),
      tenant: TenantContext(), // slug ещё не выбран — «курица и яйцо»
    );
    final adapter = FakeHttpClientAdapter((_) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{
            'data': <String, dynamic>{
              'slug': 'demo-shaurma',
              'name': 'Demo Shaurma',
            },
          },
        ));
    api.dio.httpClientAdapter = adapter;

    final info = await TenantRepository(api).getBySlug('demo-shaurma');

    expect(info.name, 'Demo Shaurma');
    expect(adapter.requests.single.uri.path, '/api/v1/tenant/info');
    expect(adapter.requests.single.headers['X-Tenant-Slug'], 'demo-shaurma');
  });
}