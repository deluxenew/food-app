import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/tenant/data/my_tenants_repository.dart';

import '../../fakes/fake_http_adapter.dart';

/// GET /users/me/tenants: разбор конверта и устойчивость к форме списка.
/// Backend-эндпоинт готовится отдельной задачей — клиент уже понимает
/// оба вероятных формата (`{data: [...]}` и `{data: {tenants: [...]}}`).

MyTenantsRepository _repo(FakeHttpClientAdapter adapter) {
  final api = ApiClient(
    session: SessionStore(MemorySecureStore()),
    tenant: TenantContext(),
  );
  api.dio.httpClientAdapter = adapter;
  return MyTenantsRepository(api);
}

void main() {
  test('listMine: {data: [...]} → список membership', () async {
    final adapter = FakeHttpClientAdapter((options) {
      return FakeResponse(statusCode: 200, body: <String, dynamic>{
        'data': <Map<String, dynamic>>[
          <String, dynamic>{
            'tenantId': 't1',
            'slug': 'demo-shaurma',
            'name': 'Demo Shaurma',
            'role': 'TENANT_OWNER',
          },
          <String, dynamic>{
            'id': 't2',
            'slug': 'costroma-grill',
            'name': 'Costroma Grill',
          },
        ],
      });
    });

    final tenants = await _repo(adapter).listMine();

    expect(tenants, hasLength(2));
    expect(tenants.first.tenantId, 't1');
    expect(tenants.first.slug, 'demo-shaurma');
    expect(tenants.first.name, 'Demo Shaurma');
    expect(tenants.first.role, 'TENANT_OWNER');
    // id вместо tenantId тоже понимается.
    expect(tenants.last.tenantId, 't2');
    expect(tenants.last.slug, 'costroma-grill');
    expect(tenants.last.displayName, 'Costroma Grill');
  });

  test('listMine: {data: {tenants: [...]}} → список', () async {
    final adapter = FakeHttpClientAdapter((options) {
      return FakeResponse(statusCode: 200, body: <String, dynamic>{
        'data': <String, dynamic>{
          'tenants': <Map<String, dynamic>>[
            <String, dynamic>{'tenantId': 't1', 'slug': 'demo-shaurma'},
          ],
        },
      });
    });

    final tenants = await _repo(adapter).listMine();
    expect(tenants, hasLength(1));
    expect(tenants.single.slug, 'demo-shaurma');
  });

  test('listMine: {data: {items: [...]}} → список', () async {
    final adapter = FakeHttpClientAdapter((options) {
      return FakeResponse(statusCode: 200, body: <String, dynamic>{
        'data': <String, dynamic>{
          'items': <Map<String, dynamic>>[
            <String, dynamic>{'tenantId': 't9', 'slug': 'point-9'},
          ],
        },
      });
    });

    final tenants = await _repo(adapter).listMine();
    expect(tenants.single.slug, 'point-9');
  });

  test('listMine: пустой data → пустой список; элементы без slug отбрасываются',
      () async {
    final adapter = FakeHttpClientAdapter((options) {
      return FakeResponse(statusCode: 200, body: <String, dynamic>{
        'data': <Map<String, dynamic>>[
          <String, dynamic>{'tenantId': 't1', 'name': 'Без слага'},
        ],
      });
    });

    final tenants = await _repo(adapter).listMine();
    expect(tenants, isEmpty);
  });

  test('listMine: ответ без конверта (голой список) тоже читается', () async {
    final adapter = FakeHttpClientAdapter((options) {
      return const FakeResponse(statusCode: 200, body: <dynamic>[
        <String, dynamic>{'tenantId': 't1', 'slug': 'raw-list'},
      ]);
    });

    final tenants = await _repo(adapter).listMine();
    expect(tenants.single.slug, 'raw-list');
  });
}
