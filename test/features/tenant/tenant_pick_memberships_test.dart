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
import 'package:food_app/src/router/app_router.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_http_adapter.dart';

/// Умный экран точки для tenant-less персонала:
/// - одна доступная точка → авто-выбор и дом роли;
/// - несколько → список только доступных точек с заголовком «Выберите точку»;
/// - ноль → онбординг владельца / пустое состояние персонала;
/// - гость → прежний ручной ввод без запроса /users/me/tenants.
///
/// Backend-эндпоинт GET /users/me/tenants в текущей версии может
/// отсутствовать (404) — тогда контроллер откатывается на tenantSlug
/// сессии; здесь этот фолбэк тоже проверяется.

Map<String, dynamic> _userJson(UserRole role) => <String, dynamic>{
      'id': 'u-${role.apiValue}',
      'name': 'Demo ${role.apiValue}',
      'email': '${role.apiValue.toLowerCase()}@demo.local',
      'role': role.apiValue,
      'hasPassword': true,
      // tenantSlug намеренно отсутствует: персона «без выбранной точки».
    };

Map<String, dynamic> _tenantJson(String slug) => <String, dynamic>{
      'id': 't-$slug',
      'slug': slug,
      'name': 'Точка $slug',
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

  String get location => router.routerDelegate.currentConfiguration.matches.last
      .matchedLocation;
}

Future<_Harness> _boot(
  WidgetTester tester, {
  UserRole? role,
  required FakeResponse tenantsResponse,
}) async {
  tester.binding.platformDispatcher.textScaleFactorTestValue = 0.7;
  addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  final session = SessionStore(MemorySecureStore());
  if (role != null) {
    await session.save(
      accessToken: 'initial-tok',
      user: AuthUser.fromJson(_userJson(role)),
    );
  }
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
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _tenantJson(slug)},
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

FakeResponse _tenantsList(List<Map<String, dynamic>> tenants) => FakeResponse(
      statusCode: 200,
      body: <String, dynamic>{'data': tenants},
    );

Map<String, dynamic> _membership(String slug, String name) =>
    <String, dynamic>{
      'tenantId': 'id-$slug',
      'slug': slug,
      'name': name,
    };

void main() {
  testWidgets('OWNER: несколько точек → список «Выберите точку», выбор ведёт в /home',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.tenantOwner,
      tenantsResponse: _tenantsList(<Map<String, dynamic>>[
        _membership('demo-shaurma', 'Демо Шаурма'),
        _membership('costroma-grill', 'Кострома Гриль'),
      ]),
    );

    expect(h.location, '/tenant-pick');
    expect(find.text('Выберите точку'), findsOneWidget);
    expect(find.text('Демо Шаурма'), findsOneWidget);
    expect(find.text('Кострома Гриль'), findsOneWidget);

    await tester.tap(find.text('Кострома Гриль'));
    await tester.pumpAndSettle();

    expect(h.location, '/home');
    final infoRequest = h.adapter.requests.lastWhere(
      (r) => r.uri.path.endsWith('/tenant/info'),
    );
    expect(infoRequest.headers['X-Tenant-Slug'], 'costroma-grill');
  });

  testWidgets('STAFF: одна точка → автоматический выбор без ручного ввода',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.staff,
      tenantsResponse: _tenantsList(<Map<String, dynamic>>[
        _membership('only-point', 'Единственная точка'),
      ]),
    );
    // Авто-выбор мог завершиться на дополнительном кадре.
    await tester.pumpAndSettle();

    // Контракт домов: STAFF после авто-выбора точки попадает в заказы.
    expect(h.location, '/staff/orders');
    final infoRequest = h.adapter.requests.lastWhere(
      (r) => r.uri.path.endsWith('/tenant/info'),
    );
    expect(infoRequest.headers['X-Tenant-Slug'], 'only-point');
    // Ролевой шелл персонала на месте.
    expect(find.text('Заказы'), findsOneWidget);
  });

  testWidgets('OWNER: ноль точек → онбординг, ручной ввод раскрывается',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.tenantOwner,
      tenantsResponse: _tenantsList(<Map<String, dynamic>>[]),
    );

    expect(h.location, '/tenant-pick');
    expect(find.text('Выберите точку'), findsOneWidget); // AppBar
    expect(find.text('У вас пока нет точки'), findsOneWidget); // заголовок онбординга
    expect(find.textContaining('владельца не привязан'), findsOneWidget);
    expect(find.text('Ввести слаг точки'), findsOneWidget);
    // Пустой выбор не показывает форму ввода сразу.
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Ввести слаг точки'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'demo-shaurma');
    await tester.tap(find.text('Открыть витрину'));
    await tester.pumpAndSettle();

    expect(h.location, '/home');
  });

  testWidgets('MANAGER: ноль точек + 404 эндпоинта → пустое состояние и ручной ввод',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.manager,
      tenantsResponse: const FakeResponse(
        statusCode: 404,
        body: <String, dynamic>{
          'error': <String, dynamic>{'code': 'NOT_FOUND', 'message': 'no'},
        },
      ),
    );

    expect(h.location, '/tenant-pick');
    // Фолбэк на сессию тоже пуст (tenantSlug отсутствует) → empty-режим.
    expect(find.text('Выбор витрины'), findsOneWidget);
    expect(find.textContaining('не закреплена ни одна точка'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    // Эндпоинт действительно опрашивался (и фолбэк отработал).
    expect(
      h.adapter.requests.any((r) => r.uri.path.endsWith('/users/me/tenants')),
      isTrue,
    );
  });

  testWidgets('CUSTOMER: одна точка → авто-выбор и витрина',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: UserRole.customer,
      tenantsResponse: _tenantsList(<Map<String, dynamic>>[
        _membership('demo-shaurma', 'Демо Шаурма'),
      ]),
    );
    await tester.pumpAndSettle();

    expect(h.location, '/home');
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('ГОСТЬ: ручной ввод слага открывает витрину; me/tenants не дёргается',
      (WidgetTester tester) async {
    final h = await _boot(
      tester,
      role: null,
      tenantsResponse: _tenantsList(<Map<String, dynamic>>[]),
    );

    expect(h.location, '/tenant-pick');
    expect(find.text('Выберите точку общепита'), findsOneWidget);
    // Поле поиска видно сразу; поле ручного слага — внутри свернутого
    // ExpansionTile и строится только после раскрытия.
    expect(find.byType(TextField), findsOneWidget);
    expect(
      h.adapter.requests.any((r) => r.uri.path.endsWith('/users/me/tenants')),
      isFalse,
    );

    // Ручной ввод слага свернут в ExpansionTile — раскрываем.
    await tester.tap(find.text('Ввести слаг вручную'));
    await tester.pumpAndSettle();

    final slugField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == 'Слаг точки',
    );
    await tester.enterText(slugField, 'demo-shaurma');
    await tester.tap(find.text('Открыть витрину'));
    await tester.pumpAndSettle();
    expect(h.location, '/home');
  });
}
