import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/app.dart';
import 'package:food_app/src/core/di/providers.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/auth/domain/auth_user.dart';
import 'package:food_app/src/features/auth/domain/user_role.dart';
import 'package:food_app/src/features/auth/presentation/session_controller.dart';
import 'package:food_app/src/features/tenant/presentation/tenant_controller.dart';
import 'package:food_app/src/router/app_router.dart';
import 'package:food_app/src/router/smart_home.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Переключатель точек в shell:
/// - виден только ролям с >1 доступной точкой (owner/manager/staff);
/// - переключение обновляет X-Tenant-Slug контекст и TenantInfo;
/// - маршрут/зона роли сохраняются (экран зоны перезапрашивает данные);
/// - «Все точки» ведёт на полный экран /tenant-pick.

Map<String, dynamic> _userJson(UserRole role) => <String, dynamic>{
      'id': 'u-${role.apiValue}',
      'name': 'Demo ${role.apiValue}',
      'email': '${role.apiValue.toLowerCase()}@demo.local',
      'role': role.apiValue,
      'hasPassword': true,
      'tenantSlug': 'demo-shaurma',
    };

Map<String, dynamic> _tenantJson(String slug, String name) =>
    <String, dynamic>{
      'id': 'id-$slug',
      'slug': slug,
      'name': name,
      'status': 'ACTIVE',
      'plan': 'START',
      'settings': <String, dynamic>{
        'colors': <String, dynamic>{'primary': '#c2703d', 'accent': '#f4b04a'},
        'workingHours': <Map<String, dynamic>>[],
        'deliveryBaseFeeKopecks': 0,
        'deliveryPerKmKopecks': 5000,
        'minOrderKopecks': 30000,
        'currency': 'RUB',
        'timezone': 'Europe/Moscow',
        'acceptsOrders': true,
      },
    };

class _Harness {
  _Harness(this.container, this.adapter, this.router);
  final ProviderContainer container;
  final FakeHttpClientAdapter adapter;
  final GoRouter router;

  String get location => router
      .routerDelegate.currentConfiguration.matches.last.matchedLocation;
}

Future<_Harness> _boot(
  WidgetTester tester, {
  required UserRole role,
  required FakeResponse tenantsResponse,
}) async {
  tester.binding.platformDispatcher.textScaleFactorTestValue = 0.7;
  addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  final session = SessionStore(MemorySecureStore());
  await session.save(
    accessToken: 'initial-tok',
    user: AuthUser.fromJson(_userJson(role)),
  );
  final context = TenantContext();
  final api = ApiClient(session: session, tenant: context);
  final adapter = FakeHttpClientAdapter((options) {
    final path = options.uri.path;
    if (path.endsWith('/users/me/tenants')) {
      return tenantsResponse;
    }
    if (path.endsWith('/tenant/info')) {
      final slug =
          (options.headers['X-Tenant-Slug'] as String?) ?? 'demo-shaurma';
      final name = slug == 'costroma-grill' ? 'Кострома Гриль' : 'Демо Шаурма';
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _tenantJson(slug, name)},
      );
    }
    if (path.endsWith('/menu')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': <Map<String, dynamic>>[]},
      );
    }
    if (path.endsWith('/orders')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': <Map<String, dynamic>>[]},
      );
    }
    if (path.endsWith('/courier/delivery')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': <Map<String, dynamic>>[]},
      );
    }
    return FakeResponse(
      statusCode: 404,
      body: <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'NOT_FOUND',
          'message': 'Не найдено: $path',
        },
      },
    );
  });
  api.dio.httpClientAdapter = adapter;

  final container = ProviderContainer(overrides: <Override>[
    prefsProvider.overrideWithValue(prefs),
    secureStoreProvider.overrideWithValue(MemorySecureStore()),
    sessionStoreProvider.overrideWithValue(session),
    apiClientProvider.overrideWithValue(api),
    tenantContextProvider.overrideWithValue(context),
  ]);
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const FoodApp(),
  ));
  await tester.pumpAndSettle();
  return _Harness(container, adapter, container.read(routerProvider));
}

FakeResponse _tenants(List<Map<String, dynamic>> rows) => FakeResponse(
      statusCode: 200,
      body: <String, dynamic>{'data': rows},
    );

const _twoTenants = <Map<String, dynamic>>[
  {'tenantId': 'id-demo-shaurma', 'slug': 'demo-shaurma', 'name': 'Демо Шаурма'},
  {
    'tenantId': 'id-costroma-grill',
    'slug': 'costroma-grill',
    'name': 'Кострома Гриль',
  },
];

void main() {
  group('canSwitchTenants (чистая логика)', () {
    AuthState session(UserRole role, {bool authed = true}) => AuthState(
          status: authed ? AuthStatus.authenticated : AuthStatus.guest,
          user: authed
              ? AuthUser(
                  id: 'u1',
                  name: 'U',
                  email: 'u@demo.local',
                  role: role,
                  hasPassword: true,
                )
              : null,
        );

    test('owner/manager/staff: >1 точки — да; одна — нет', () {
      for (final role in <UserRole>[
        UserRole.tenantOwner,
        UserRole.manager,
        UserRole.staff,
      ]) {
        expect(
          canSwitchTenants(session: session(role), accessibleTenantCount: 2),
          isTrue,
          reason: role.apiValue,
        );
        expect(
          canSwitchTenants(session: session(role), accessibleTenantCount: 1),
          isFalse,
          reason: role.apiValue,
        );
      }
    });

    test('courier/customer/гость — никогда', () {
      expect(
        canSwitchTenants(
            session: session(UserRole.courier), accessibleTenantCount: 5),
        isFalse,
      );
      expect(
        canSwitchTenants(
            session: session(UserRole.customer), accessibleTenantCount: 5),
        isFalse,
      );
      expect(
        canSwitchTenants(
            session: session(UserRole.customer, authed: false),
            accessibleTenantCount: 5),
        isFalse,
      );
    });
  });

  testWidgets('OWNER: переключение в зоне /staff/orders обновляет контекст и сохраняет маршрут',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.tenantOwner,
      tenantsResponse: _tenants(_twoTenants),
    );
    expect(h.location, '/home');

    // Рельс owner: переключатель в leading.
    final switcher = find.byTooltip('Сменить точку');
    expect(switcher, findsOneWidget);

    // Уходим в зону заказов персонала.
    await tester.tap(find.text('Заказы'));
    await tester.pumpAndSettle();
    expect(h.location, '/staff/orders');

    // Открываем шит и выбираем вторую точку.
    await tester.tap(switcher);
    await tester.pumpAndSettle();
    expect(find.text('Текущая точка: Демо Шаурма'), findsOneWidget);
    expect(find.text('Все точки'), findsOneWidget);

    await tester.tap(find.text('Кострома Гриль'));
    await tester.pumpAndSettle();

    // Шит закрылся.
    expect(find.text('Все точки'), findsNothing);

    // Контекст и TenantInfo обновлены.
    expect(h.container.read(tenantContextProvider).slug, 'costroma-grill');
    final tenant = h.container.read(tenantControllerProvider).tenant;
    expect(tenant?.slug, 'costroma-grill');
    expect(tenant?.name, 'Кострома Гриль');

    // Зона роли сохранена — мы всё ещё в заказах точки.
    expect(h.location, '/staff/orders');

    // Запрос информации новой точки шёл с правильным X-Tenant-Slug.
    final infoRequests = h.adapter.requests
        .where((r) => r.uri.path.endsWith('/tenant/info'))
        .toList();
    expect(
      infoRequests.any((r) => r.headers['X-Tenant-Slug'] == 'costroma-grill'),
      isTrue,
    );
  });

  testWidgets('OWNER: «Все точки» открывает полный экран /tenant-pick',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.tenantOwner,
      tenantsResponse: _tenants(_twoTenants),
    );

    await tester.tap(find.byTooltip('Сменить точку'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Все точки'));
    await tester.pumpAndSettle();

    expect(h.location, '/tenant-pick');
  });

  testWidgets('OWNER с одной точкой: переключатель скрыт',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.tenantOwner,
      tenantsResponse: _tenants(const <Map<String, dynamic>>[
        {'tenantId': 'id-demo', 'slug': 'demo-shaurma', 'name': 'Демо Шаурма'},
      ]),
    );
    expect(h.location, '/home');
    expect(find.byTooltip('Сменить точку'), findsNothing);
  });

  testWidgets('COURIER: переключатель не рендерится (роль вне списка)',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.courier,
      tenantsResponse: _tenants(_twoTenants),
    );
    expect(h.location, '/courier');
    expect(find.byTooltip('Сменить точку'), findsNothing);
    expect(find.text('Текущая точка'), findsNothing);
    // Курьерский shell даже не запрашивает список точек.
    expect(
      h.adapter.requests
          .any((r) => r.uri.path.endsWith('/users/me/tenants')),
      isFalse,
    );
  });

  testWidgets('CUSTOMER: полоса переключателя не показывается',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.customer,
      tenantsResponse: _tenants(_twoTenants),
    );
    expect(h.location, '/home');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Текущая точка'), findsNothing);
    expect(find.byTooltip('Сменить точку'), findsNothing);
  });

  testWidgets('STAFF с двумя точками: полоса над панелью; переключение сохраняет зону',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.staff,
      tenantsResponse: _tenants(_twoTenants),
    );
    // Контракт: стартовый дом STAFF — заказы точки.
    expect(h.location, '/staff/orders');

    // STAFF — нижняя панель; переключатель в виде полосы.
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Текущая точка'), findsOneWidget);

    // С витрины переход в заказы через нижнюю панель.
    h.router.go('/home');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Заказы'));
    await tester.pumpAndSettle();
    expect(h.location, '/staff/orders');

    // Полоса остаётся доступной над нижней панелью.
    expect(find.text('Текущая точка'), findsOneWidget);
    await tester.tap(find.text('Сменить точку').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Кострома Гриль'));
    await tester.pumpAndSettle();

    expect(h.container.read(tenantContextProvider).slug, 'costroma-grill');
    expect(h.location, '/staff/orders');
  });
}
