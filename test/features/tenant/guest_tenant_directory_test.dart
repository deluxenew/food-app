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
import 'package:food_app/src/router/app_router.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_http_adapter.dart';

/// Гостевой /tenant-pick: популярные точки, живой поиск по каталогу,
/// пустое состояние с регистрацией и переход в витрину по тапу.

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

const _directory = <Map<String, dynamic>>[
  <String, dynamic>{
    'id': 'id-demo',
    'slug': 'demo-shaurma',
    'name': 'Демо Шаурма',
    'address': 'ул. Ленина, 10',
    'ordersCount30d': 120,
    'popular': true,
  },
  <String, dynamic>{
    'id': 'id-grill',
    'slug': 'costroma-grill',
    'name': 'Кострома Гриль',
    'address': 'пр. Ленина, 42, Кострома',
    'ordersCount30d': 30,
    'popular': true,
  },
];

class _Harness {
  _Harness(this.container, this.adapter, this.router);
  final ProviderContainer container;
  final FakeHttpClientAdapter adapter;
  final GoRouter router;
  String get location => router
      .routerDelegate.currentConfiguration.matches.last.matchedLocation;
}

Future<_Harness> _boot(WidgetTester tester) async {
  tester.binding.platformDispatcher.textScaleFactorTestValue = 0.7;
  addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  final session = SessionStore(MemorySecureStore());
  final context = TenantContext();
  final api = ApiClient(session: session, tenant: context);

  final adapter = FakeHttpClientAdapter((options) {
    final path = options.uri.path;
    if (path.endsWith('/tenants')) {
      final q = options.uri.queryParameters['q']?.toLowerCase();
      final popular = options.uri.queryParameters['popular'];
      List<Map<String, dynamic>> rows = _directory;
      if (q != null && q.isNotEmpty) {
        rows = _directory
            .where((t) =>
                (t['name']! as String).toLowerCase().contains(q) ||
                (t['slug']! as String).toLowerCase().contains(q) ||
                ((t['address'] as String?) ?? '').toLowerCase().contains(q))
            .toList();
      } else if (popular == 'true') {
        rows = _directory;
      }
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': rows},
      );
    }
    if (path.endsWith('/tenant/info')) {
      final slug =
          (options.headers['X-Tenant-Slug'] as String?) ?? 'demo-shaurma';
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{
          'data': _tenantJson(slug, slug == 'demo-shaurma' ? 'Демо Шаурма' : 'Кострома Гриль'),
        },
      );
    }
    if (path.endsWith('/menu') || path.endsWith('/orders')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': <Map<String, dynamic>>[]},
      );
    }
    return FakeResponse(
      statusCode: 404,
      body: <String, dynamic>{
        'error': <String, dynamic>{'code': 'NOT_FOUND', 'message': 'no'},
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

Finder _searchField() => find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Название, адрес или слаг',
    );

Future<void> _typeSearch(WidgetTester tester, String value) async {
  await tester.enterText(_searchField(), value);
  // Дебаунс поиска — 350 мс.
  await tester.pump(const Duration(milliseconds: 420));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Гость видит дружелюбный заголовок и популярные точки; тап → витрина',
      (WidgetTester tester) async {
    final h = await _boot(tester);

    expect(h.location, '/tenant-pick');
    expect(find.text('Выберите точку общепита'), findsOneWidget);
    expect(find.text('Популярные точки'), findsOneWidget);
    expect(find.text('Демо Шаурма'), findsOneWidget);
    expect(find.text('Кострома Гриль'), findsOneWidget);
    // Адрес показывается в подзаголовке.
    expect(find.text('ул. Ленина, 10'), findsOneWidget);

    await tester.tap(find.text('Демо Шаурма'));
    await tester.pumpAndSettle();

    expect(h.location, '/home');
    final info = h.adapter.requests
        .where((r) => r.uri.path.endsWith('/tenant/info'))
        .toList();
    expect(info, isNotEmpty);
    expect(info.last.headers['X-Tenant-Slug'], 'demo-shaurma');
  });

  testWidgets('Поиск по адресу фильтрует точки; выбор ведёт в витрину',
      (WidgetTester tester) async {
    final h = await _boot(tester);

    await _typeSearch(tester, 'Кострома');

    // Остаётся только костромская точка.
    expect(find.text('Кострома Гриль'), findsOneWidget);
    expect(find.text('Демо Шаурма'), findsNothing);
    expect(find.text('Результаты поиска'), findsOneWidget);

    await tester.tap(find.text('Кострома Гриль'));
    await tester.pumpAndSettle();

    expect(h.location, '/home');
    final info = h.adapter.requests
        .where((r) => r.uri.path.endsWith('/tenant/info'))
        .toList();
    expect(info.last.headers['X-Tenant-Slug'], 'costroma-grill');
  });

  testWidgets('Поиск без результатов → пустое состояние с регистрацией своей точки',
      (WidgetTester tester) async {
    final h = await _boot(tester);

    await _typeSearch(tester, 'zzz-нет-такой-точки');

    expect(find.text('Ничего не найдено'), findsOneWidget);
    expect(find.text('Не нашли точку? Зарегистрируйте свою.'), findsOneWidget);
    final registerButton = find.text('Зарегистрировать точку');
    expect(registerButton, findsOneWidget);

    await tester.tap(registerButton);
    await tester.pumpAndSettle();

    expect(h.location, '/register');
  });
}
