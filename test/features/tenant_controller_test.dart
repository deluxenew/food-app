import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/tenant/data/tenant_repository.dart';
import 'package:food_app/src/features/tenant/presentation/tenant_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Автовосстановление последней точки (гость при холодном старте).
void main() {
  Future<({TenantController controller, FakeHttpClientAdapter adapter})>
      buildController({
    required List<String> recent,
    required FakeResponse Function() respond,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      if (recent.isNotEmpty) 'recent_tenants': recent,
    });
    final prefs = PrefsStore(await SharedPreferences.getInstance());
    final context = TenantContext();
    final api = ApiClient(
      session: SessionStore(MemorySecureStore()),
      tenant: context,
    );
    final adapter = FakeHttpClientAdapter((_) => respond());
    api.dio.httpClientAdapter = adapter;
    return (
      controller: TenantController(TenantRepository(api), context, prefs),
      adapter: adapter,
    );
  }

  test('restoreLast: гость открывает последнюю точку, запрос несёт X-Tenant-Slug', () async {
    final built = await buildController(
      recent: <String>['demo-shaurma', 'other-shawarma'],
      respond: () => FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{
          'data': <String, dynamic>{
            'slug': 'demo-shaurma',
            'name': 'Demo Shaurma',
          },
        },
      ),
    );

    final info = await built.controller.restoreLast();

    expect(info?.slug, 'demo-shaurma');
    expect(built.controller.state.hasTenant, isTrue);
    expect(built.adapter.requests.single.uri.path, '/api/v1/tenant/info');
    expect(built.adapter.requests.single.headers['X-Tenant-Slug'],
        'demo-shaurma');
  });

  test('restoreLast: точки нет (404) — null, витрина не выбрана (UI покажет выбор)', () async {
    final built = await buildController(
      recent: <String>['gone-shawarma'],
      respond: () => FakeResponse(
        statusCode: 404,
        body: <String, dynamic>{
          'error': <String, dynamic>{'message': 'Тенант не найден'},
        },
      ),
    );

    final info = await built.controller.restoreLast();

    expect(info, isNull);
    expect(built.controller.state.hasTenant, isFalse);
    expect(built.controller.state.error, isNotNull);
  });

  test('restoreLast: недавних точек нет — null и ни одного запроса', () async {
    final built = await buildController(
      recent: <String>[],
      respond: () => FakeResponse(statusCode: 200, body: <String, dynamic>{}),
    );

    expect(await built.controller.restoreLast(), isNull);
    expect(built.controller.state.hasTenant, isFalse);
    expect(built.adapter.requests, isEmpty);
  });
}