import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/tenant/data/tenant_repository.dart';
import 'package:food_app/src/features/tenant/domain/tenant_info.dart';
import 'package:food_app/src/features/tenant/presentation/tenant_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Generation-token в TenantController.selectBySlug: устаревшая
/// параллельная попытка не должна откатывать контекст поверх более новой.

TenantInfo _tenant(String slug) => TenantInfo(
      id: 'id-$slug',
      slug: slug,
      name: 'Tenant $slug',
      status: 'ACTIVE',
      plan: 'START',
      branding: const TenantBranding(
        primaryColor: '#c2703d',
        accentColor: '#f4b04a',
      ),
      workingHours: null,
      deliveryBaseFeeKopecks: 0,
      deliveryPerKmKopecks: 0,
      minOrderKopecks: 0,
      currency: 'RUB',
      timezone: 'Europe/Moscow',
      acceptsOrders: true,
    );

class _FakeTenantRepository extends TenantRepository {
  _FakeTenantRepository(this.handler)
      : super(
          ApiClient(
            session: SessionStore(MemorySecureStore()),
            tenant: TenantContext(),
          ),
        );

  final Future<TenantInfo> Function(String slug) handler;

  @override
  Future<TenantInfo> getBySlug(String slug) => handler(slug);
}

void main() {
  late PrefsStore prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = PrefsStore(await SharedPreferences.getInstance());
  });

  test('устаревший сбой не откатывает контекст более новой успешной смены',
      () async {
    final context = TenantContext();
    final firstCall = Completer<TenantInfo>();

    final repository = _FakeTenantRepository((slug) {
      if (slug == 'a') {
        return firstCall.future; // первая (устаревшая) попытка зависла
      }
      return Future<TenantInfo>.value(_tenant('b'));
    });

    final controller = TenantController(repository, context, prefs);

    // Попытка A стартует и оптимистично ставит slug 'a'.
    final futureA = controller.selectBySlug('a');
    expect(context.slug, 'a');

    // Параллельно стартует и успешно завершается более новая попытка B.
    final futureB = controller.selectBySlug('b');
    final infoB = await futureB;
    expect(infoB.slug, 'b');
    expect(context.slug, 'b');

    // A завершается ошибкой ПОСЛЕ B: её откат не должен перетереть 'b'.
    firstCall.completeError(StateError('a failed'));
    try {
      await futureA;
      fail('selectBySlug должен пробросить ошибку');
    } catch (_) {
      // ожидаемо
    }
    await Future<void>.delayed(Duration.zero);

    expect(context.slug, 'b');
    expect(controller.state.tenant?.slug, 'b');
    // Устаревшая ошибка не перезаписывает успешное состояние B.
    expect(controller.state.error, isNull);
  });

  test('последняя (актуальная) неудачная попытка откатывает previousSlug',
      () async {
    final context = TenantContext()..slug = 'old';
    final repository = _FakeTenantRepository(
      (_) async => throw StateError('network down'),
    );
    final controller = TenantController(repository, context, prefs);

    try {
      await controller.selectBySlug('broken');
      fail('selectBySlug должен пробросить ошибку');
    } catch (_) {
      // ожидаемо
    }

    // Актуальная попытка — единственная, поэтому откат разрешён.
    expect(context.slug, 'old');
    expect(controller.state.error, isNotNull);
  });
}
