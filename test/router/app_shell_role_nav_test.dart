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
import 'package:food_app/src/features/orders/presentation/screens/staff_orders_screen.dart';
import 'package:food_app/src/router/app_router.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Ролевая навигационная оболочка: для каждой из 6 ролей вход ведёт в
/// разрешённые элементы навигации (нижняя панель или боковой рельс),
/// чужие элементы не рендерятся. Зоны (staff/orders) включены в шелл.

Map<String, dynamic> _userJson(UserRole role) => <String, dynamic>{
      'id': 'u-${role.apiValue}',
      'name': 'Demo ${role.apiValue}',
      'email': '${role.apiValue.toLowerCase()}@demo.local',
      'role': role.apiValue,
      'hasPassword': true,
      'tenantSlug': 'demo-shaurma',
    };

Map<String, dynamic> _tenantJson() => <String, dynamic>{
      'id': 't1',
      'slug': 'demo-shaurma',
      'name': 'Demo Shaurma',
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

FakeHttpClientAdapter _adapter() => FakeHttpClientAdapter((options) {
      final path = options.uri.path;
      if (path.endsWith('/tenant/info')) {
        return FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': _tenantJson()},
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
      if (path.endsWith('/courier/earnings')) {
        return FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{
            'data': <String, dynamic>{
              'deliveriesCount': 0,
              'totalTariff': '0.00',
              'totalTips': '0.00',
              'total': '0.00',
              'period': <String, dynamic>{'from': '2026-12-01', 'to': '2026-12-30'},
            },
          },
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

/// Поднимает FoodApp с предзагруженной сессией [role] (как в
/// platform_unavailable_screen_test): bootstrap читает user из
/// MemorySecureStore, guard ведёт в дом роли.
Future<GoRouter> _openApp(WidgetTester tester, UserRole? role) async {
  // Ahem-шрифт шире реального: подписи рельса/панели могут переполнять.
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
  api.dio.httpClientAdapter = _adapter();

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
  return container.read(routerProvider);
}

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.matches.last.matchedLocation;

/// Подписи элементов нижней панели (NavigationBar) — точный состав.
/// В Flutter 3.41 `NavigationBar.destinations` — `List<Widget>`, а
/// `NavigationDestination.label` — String (не Widget).
List<String> _barLabels(WidgetTester tester) {
  final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
  return <String>[
    for (final destination in bar.destinations)
      (destination as NavigationDestination).label,
  ];
}

/// Подписи элементов бокового рельса (NavigationRail) — точный состав.
List<String> _railLabels(WidgetTester tester) {
  final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
  return <String>[
    for (final destination in rail.destinations)
      (destination.label as Text?)?.data ?? '?',
  ];
}

void main() {
  testWidgets('CUSTOMER: нижняя панель — витрина, мои заказы, корзина, профиль',
      (WidgetTester tester) async {
    final router = await _openApp(tester, UserRole.customer);

    expect(_location(router), '/home');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(_barLabels(tester), <String>[
      'Главная',
      'Меню',
      'Корзина',
      'Мои заказы',
      'Профиль',
    ]);
    // Чужие элементы роли клиента отсутствуют.
    expect(find.text('Заказы'), findsNothing);
    expect(find.text('Настройки'), findsNothing);
    expect(find.text('Курьер'), findsNothing);
    expect(find.text('Платформа'), findsNothing);
  });

  testWidgets('STAFF: стартовый дом — заказы точки; панель ролевая',
      (WidgetTester tester) async {
    final router = await _openApp(tester, UserRole.staff);

    // Единый контракт: дом STAFF — /staff/orders.
    expect(_location(router), '/staff/orders');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    // Точный состав панели: «Мои заказы» у персонала отсутствует
    // (карточка на «Главной» — не элемент навигации).
    expect(_barLabels(tester), <String>[
      'Главная',
      'Меню',
      'Корзина',
      'Заказы',
      'Профиль',
    ]);
    expect(find.text('Настройки'), findsNothing);
  });

  testWidgets('STAFF: тап «Заказы» с витрины открывает зону staff/orders в шелле',
      (WidgetTester tester) async {
    final router = await _openApp(tester, UserRole.staff);

    // Стартовый дом STAFF — заказы; для проверки таба уходим на витрину.
    router.go('/home');
    await tester.pumpAndSettle();
    expect(_location(router), '/home');

    await tester.tap(find.text('Заказы'));
    await tester.pumpAndSettle();

    expect(_location(router), '/staff/orders');
    expect(find.byType(StaffOrdersScreen), findsOneWidget);
    // Шелл остаётся: панель навигации видна и на экране зоны.
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Заказы точки'), findsOneWidget); // AppBar зоны
  });

  testWidgets('TENANT_OWNER: рельс — витрина, заказы, настройки (6 элементов)',
      (WidgetTester tester) async {
    final router = await _openApp(tester, UserRole.tenantOwner);

    expect(_location(router), '/home');
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(_railLabels(tester), <String>[
      'Главная',
      'Меню',
      'Корзина',
      'Заказы',
      'Настройки',
      'Профиль',
    ]);
    expect(find.text('Курьер'), findsNothing);
  });

  testWidgets('MANAGER: тот же набор, что у TENANT_OWNER',
      (WidgetTester tester) async {
    final router = await _openApp(tester, UserRole.manager);

    expect(_location(router), '/home');
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(_railLabels(tester), <String>[
      'Главная',
      'Меню',
      'Корзина',
      'Заказы',
      'Настройки',
      'Профиль',
    ]);
  });

  testWidgets('TENANT_OWNER: тап «Настройки» открывает зону tenant/settings',
      (WidgetTester tester) async {
    final router = await _openApp(tester, UserRole.tenantOwner);

    await tester.tap(find.text('Настройки'));
    await tester.pumpAndSettle();

    expect(_location(router), '/tenant/settings');
    expect(find.text('Настройки точки'), findsOneWidget); // AppBar зоны
    expect(find.byType(NavigationRail), findsOneWidget); // шелл persists
  });

  testWidgets('COURIER: рельс — только кабинет курьера',
      (WidgetTester tester) async {
    final router = await _openApp(tester, UserRole.courier);

    expect(_location(router), '/courier');
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(_railLabels(tester), <String>['Курьер']);
    // Элементы витрины и других зон недоступны курьеру.
    expect(find.text('Главная'), findsNothing);
    expect(find.text('Меню'), findsNothing);
    expect(find.text('Корзина'), findsNothing);
    expect(find.text('Профиль'), findsNothing);
    expect(find.text('Заказы'), findsNothing);
    expect(find.text('Настройки'), findsNothing);
  });

  testWidgets('SUPER_ADMIN: рельс — только платформа',
      (WidgetTester tester) async {
    final router = await _openApp(tester, UserRole.superAdmin);

    expect(_location(router), '/platform');
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    // Подпись рельса + AppBar экрана зоны (оба «Платформа»).
    expect(find.text('Платформа'), findsNWidgets(2));
    expect(find.text('Главная'), findsNothing);
    expect(find.text('Меню'), findsNothing);
    expect(find.text('Корзина'), findsNothing);
    expect(find.text('Профиль'), findsNothing);
    expect(find.text('Заказы'), findsNothing);
    expect(find.text('Настройки'), findsNothing);
    expect(find.text('Курьер'), findsNothing);
  });

  testWidgets('гость: нижняя панель — витрина + мои заказы',
      (WidgetTester tester) async {
    final router = await _openApp(tester, null);

    // Гость без точки: guard ведёт на выбор витрины (вне шелла).
    expect(_location(router), '/tenant-pick');

    // Ручной ввод слага убран в disclosure — раскрываем его.
    await tester.tap(find.text('Ввести слаг вручную'));
    await tester.pumpAndSettle();

    // На экране гостя есть поиск и поле слага; вводим именно слаг по label.
    final slugField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == 'Слаг точки',
    );
    expect(slugField, findsOneWidget);
    await tester.enterText(slugField, 'demo-shaurma');
    await tester.tap(find.text('Открыть витрину'));
    await tester.pumpAndSettle();

    expect(_location(router), '/home');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(_barLabels(tester), <String>[
      'Главная',
      'Меню',
      'Корзина',
      'Мои заказы',
      'Профиль',
    ]);
    expect(find.text('Заказы'), findsNothing);
    expect(find.text('Настройки'), findsNothing);
  });
}