import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/app.dart';
import 'package:go_router/go_router.dart';
import 'package:food_app/src/core/di/providers.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/api_error.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/auth_repository.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/auth/domain/auth_user.dart';
import 'package:food_app/src/features/auth/domain/role_login_routes.dart';
import 'package:food_app/src/features/auth/domain/user_role.dart';
import 'package:food_app/src/router/app_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_http_adapter.dart';

/// Выделенные экраны входа (платформа — только в web, здесь её нет):
/// контракт `expectedRole`, читаемая ошибка 403 и guard-редиректы.

const String _roleMismatchMessage =
    'Учётная запись не подходит для этого экрана входа';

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

FakeHttpClientAdapter _adapter(
  FakeResponse Function(RequestOptions options) handler,
) =>
    FakeHttpClientAdapter(handler);

AuthRepository _repo(FakeHttpClientAdapter adapter, SessionStore session) {
  final api = ApiClient(
    session: session,
    tenant: TenantContext()..slug = 'demo-shaurma',
  );
  api.dio.httpClientAdapter = adapter;
  return AuthRepository(api, session);
}

/// Поднимает FoodApp с подменённым HTTP-адаптером (как в login_navigation_test).
Future<_Harness> _openApp(
  WidgetTester tester, {
  required FakeResponse Function(RequestOptions options) handler,
  UserRole? initialRole,
}) async {
  tester.binding.platformDispatcher.textScaleFactorTestValue = 0.7;
  addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);

  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  final adapter = _adapter(handler);
  final session = SessionStore(MemorySecureStore());
  if (initialRole != null) {
    await session.save(
      accessToken: 'initial-tok',
      user: AuthUser.fromJson(_userJson(initialRole)),
    );
  }
  final context = TenantContext();
  final api = ApiClient(session: session, tenant: context);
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
  return _Harness(tester, adapter, session, container);
}

class _Harness {
  _Harness(this.tester, this.adapter, this.session, this.container);

  final WidgetTester tester;
  final FakeHttpClientAdapter adapter;
  final SessionStore session;
  final ProviderContainer container;

  GoRouter get router => container.read(routerProvider);

  String get location =>
      router.routerDelegate.currentConfiguration.matches.last.matchedLocation;

  Map<String, dynamic> lastLoginBody() {
    final body = adapter.bodies.lastWhere((raw) {
      if (raw.isEmpty) {
        return false;
      }
      final decoded = jsonDecode(raw);
      return decoded is Map && decoded.containsKey('password');
    });
    return jsonDecode(body) as Map<String, dynamic>;
  }
}

FakeResponse _okLogin(RequestOptions options) => FakeResponse(
      statusCode: 201,
      body: <String, dynamic>{
        'data': <String, dynamic>{
          'accessToken': 'tok',
          'user': _userJson(UserRole.manager),
        },
      },
    );

FakeResponse _commonGet(RequestOptions options) {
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
  return FakeResponse(
    statusCode: 404,
    body: <String, dynamic>{
      'error': <String, dynamic>{'code': 'NOT_FOUND', 'message': 'Не найдено'},
    },
  );
}

/// Единый межклиентский контракт домов после входа (см. food/AGENTS.md).
const Map<UserRole, String> contractHomes = <UserRole, String>{
  UserRole.superAdmin: '/platform',
  UserRole.tenantOwner: '/home',
  UserRole.manager: '/home',
  UserRole.staff: '/staff/orders',
  UserRole.courier: '/courier',
  UserRole.customer: '/home',
};

/// GET-ответы зон после логина: каталог/заказы/курьер — пустые, чтобы
/// pumpAndSettle не упирался в реальные эндпоинты.
FakeResponse _contractGet(RequestOptions options) {
  final path = options.uri.path;
  if (path.endsWith('/tenant/info')) {
    return FakeResponse(
      statusCode: 200,
      body: <String, dynamic>{'data': _tenantJson()},
    );
  }
  if (path.contains('/menu')) {
    return FakeResponse(
      statusCode: 200,
      body: <String, dynamic>{'data': <Map<String, dynamic>>[]},
    );
  }
  if (path.contains('/orders') || path.contains('/queue')) {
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
  return _commonGet(options);
}

/// Обратная карта роль → путь ролевого экрана входа (в roleLoginRoutes
/// ключами являются пути). SUPER_ADMIN входит через общий /login.
const Map<UserRole, String> roleLoginPath = <UserRole, String>{
  UserRole.superAdmin: '/login',
  UserRole.tenantOwner: '/login/tenant-owner',
  UserRole.manager: '/login/manager',
  UserRole.staff: '/login/staff',
  UserRole.courier: '/login/courier',
  UserRole.customer: '/login/customer',
};

/// Реальный логин через UI выделенного (или общего для SUPER_ADMIN) экрана.
Future<void> _loginThroughUi(_Harness app, UserRole role) async {
  final tester = app.tester;
  final route = roleLoginPath[role]!;
  app.router.push(route);
  await tester.pumpAndSettle();

  // Часть экранов (клиентский) открывается на OTP-вкладке — выбираем пароль.
  final passwordTab = find.text('Паролем');
  if (passwordTab.evaluate().isNotEmpty) {
    await tester.tap(passwordTab.first);
    await tester.pumpAndSettle();
  }

  final fields = find.byType(TextField);
  final email = '${role.apiValue.toLowerCase()}@demo.local';
  await tester.enterText(fields.first, email);
  await tester.enterText(fields.at(1), 'ChangeMe123!');
  await tester.tap(find.text('Войти'));
  await tester.pumpAndSettle();
}

void main() {
  group('AuthRepository.login / expectedRole', () {
    test('без expectedRole тело не содержит поле (общий вход)', () async {
      final adapter = _adapter((options) => _okLogin(options));
      final session = SessionStore(MemorySecureStore());

      await _repo(adapter, session).login(
        email: 'manager@demo.local',
        password: 'ChangeMe123!',
      );

      final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
      expect(body, <String, dynamic>{
        'email': 'manager@demo.local',
        'password': 'ChangeMe123!',
      });
      expect(body.containsKey('expectedRole'), isFalse);
    });

    test('expectedRole сериализуется apiValue для всех 6 ролей', () async {
      for (final role in UserRole.values) {
        final adapter = _adapter((options) => FakeResponse(
              statusCode: 201,
              body: <String, dynamic>{
                'data': <String, dynamic>{
                  'accessToken': 'tok',
                  'user': _userJson(role),
                },
              },
            ));
        final session = SessionStore(MemorySecureStore());

        await _repo(adapter, session).login(
          phone: '+79990000000',
          password: 'ChangeMe123!',
          expectedRole: role,
        );

        final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
        expect(body['phone'], '+79990000000');
        expect(body['expectedRole'], role.apiValue);
      }
    });

    test('403 mismatch: читаемая ошибка FORBIDDEN, токены не выданы', () async {
      final adapter = _adapter((options) => FakeResponse(
            statusCode: 403,
            body: <String, dynamic>{
              'error': <String, dynamic>{
                'code': 'FORBIDDEN',
                'message': _roleMismatchMessage,
              },
            },
          ));
      final session = SessionStore(MemorySecureStore());

      try {
        await _repo(adapter, session).login(
          email: 'courier@demo.local',
          password: 'ChangeMe123!',
          expectedRole: UserRole.courier,
        );
        fail('403 должен прервать вход');
      } on DioException catch (error) {
        // ApiClient отдаёт DioException; UI нормализует через ApiError.from.
        final apiError = ApiError.fromDio(error);
        expect(apiError.code, 'FORBIDDEN');
        expect(apiError.status, 403);
        expect(apiError.message, _roleMismatchMessage);
      }
      expect(session.accessToken, isNull);
      expect(session.user, isNull);
    });
  });

  group('Ролевые маршруты входа', () {
    testWidgets('все 5 маршрутов открыты гостю и имеют заголовок/подсказку',
        (WidgetTester tester) async {
      final app = await _openApp(
        tester,
        handler: (options) => options.method == 'POST'
            ? _okLogin(options)
            : _commonGet(options),
      );

      const titles = <String, String>{
        '/login/tenant-owner': 'Вход для владельца точки',
        '/login/manager': 'Вход для менеджера',
        '/login/staff': 'Вход для сотрудника',
        '/login/courier': 'Вход курьера',
        '/login/customer': 'Вход для покупателя',
      };
      expect(titles.keys.toSet(), roleLoginRoutes.keys.toSet());

      for (final MapEntry<String, String> entry in titles.entries) {
        app.router.go(entry.key);
        await tester.pumpAndSettle();

        expect(app.location, entry.key);
        expect(find.text(entry.value), findsOneWidget);
        // Кнопка «назад» есть даже при прямом открытии маршрута (нет тупика).
        expect(find.byTooltip('К общему входу'), findsOneWidget);
      }
    });

    testWidgets('выделенный экран отправляет expectedRole и пускает в зону роли',
        (WidgetTester tester) async {
      final app = await _openApp(
        tester,
        handler: (options) => options.method == 'POST'
            ? _okLogin(options)
            : _commonGet(options),
      );

      app.router.push('/login/manager');
      await tester.pumpAndSettle();
      expect(find.text('Вход для менеджера'), findsOneWidget);
      expect(find.text('Заказы и настройки точки'), findsOneWidget);
      // У не-покупательских ролей OTP-вход скрыт (backend не проверяет роль).
      expect(find.byType(SegmentedButton<bool>), findsNothing);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'manager@demo.local');
      await tester.enterText(fields.at(1), 'ChangeMe123!');
      await tester.tap(find.text('Войти'));
      await tester.pumpAndSettle();

      expect(app.lastLoginBody()['expectedRole'], 'MANAGER');
      expect(app.lastLoginBody()['email'], 'manager@demo.local');
      expect(app.location, '/home');
    });

    testWidgets('403 несовпадения роли показывается читаемо, сессия не открыта',
        (WidgetTester tester) async {
      final app = await _openApp(
        tester,
        handler: (options) {
          if (options.method == 'POST' && options.uri.path.endsWith('/auth/login')) {
            return FakeResponse(
              statusCode: 403,
              body: <String, dynamic>{
                'error': <String, dynamic>{
                  'code': 'FORBIDDEN',
                  'message': _roleMismatchMessage,
                },
              },
            );
          }
          return _commonGet(options);
        },
      );

      app.router.push('/login/courier');
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'manager@demo.local');
      await tester.enterText(fields.at(1), 'ChangeMe123!');
      await tester.tap(find.text('Войти'));
      await tester.pumpAndSettle();

      expect(app.lastLoginBody()['expectedRole'], 'COURIER');
      expect(find.text(_roleMismatchMessage), findsOneWidget);
      expect(find.text('Вход курьера'), findsOneWidget);
      expect(app.session.accessToken, isNull);
      expect(app.location, '/login/courier');
    });

    testWidgets('покупательский экран сохраняет OTP, пароль шлёт CUSTOMER',
        (WidgetTester tester) async {
      final app = await _openApp(
        tester,
        handler: (options) {
          if (options.uri.path.endsWith('/auth/otp-request')) {
            return FakeResponse(
              statusCode: 201,
              body: <String, dynamic>{
                'data': <String, dynamic>{
                  'channel': 'email',
                  'expiresAt': '2026-12-25T12:00:00.000Z',
                  'code': '123456',
                },
              },
            );
          }
          return options.method == 'POST'
              ? _okLogin(options)
              : _commonGet(options);
        },
      );

      app.router.push('/login/customer');
      await tester.pumpAndSettle();
      expect(find.text('Вход для покупателя'), findsOneWidget);
      expect(find.byType(SegmentedButton<bool>), findsOneWidget);

      await tester.tap(find.text('Кодом'));
      await tester.pumpAndSettle();
      expect(find.text('Отправить код'), findsOneWidget);
      expect(find.text('Пароль'), findsNothing);

      await tester.enterText(find.byType(TextField).at(0), 'buyer@demo.local');
      await tester.tap(find.text('Отправить код'));
      await tester.pumpAndSettle();
      expect(find.text('Dev-код: 123456'), findsOneWidget);
      expect(
        adapterHasOtpWithoutRole(app.adapter),
        isTrue,
      );

      // Возврат к паролю отправляет expectedRole: CUSTOMER.
      await tester.tap(find.text('Паролем'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), 'ChangeMe123!');
      await tester.tap(find.text('Войти'));
      await tester.pumpAndSettle();
      expect(app.lastLoginBody()['expectedRole'], 'CUSTOMER');
    });

    testWidgets('авторизованный на любом ролевом входе → дом роли',
        (WidgetTester tester) async {
      // Курьер — детерминированный дом, не зависящий от выбранной витрины.
      final app = await _openApp(
        tester,
        handler: (options) {
          final path = options.uri.path;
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
                  'period': <String, dynamic>{
                    'from': '2026-11-25',
                    'to': '2026-12-24',
                  },
                },
              },
            );
          }
          return _commonGet(options);
        },
        initialRole: UserRole.courier,
      );
      expect(app.location, '/courier');

      for (final path in roleLoginRoutes.keys) {
        app.router.go(path);
        await tester.pumpAndSettle();
        expect(app.location, '/courier');
      }
    });

    testWidgets('общий /login не шлёт expectedRole и ведёт на ссылки ролей',
        (WidgetTester tester) async {
      final app = await _openApp(
        tester,
        handler: (options) => options.method == 'POST'
            ? _okLogin(options)
            : _commonGet(options),
      );

      app.router.push('/login');
      await tester.pumpAndSettle();
      expect(find.text('Вход для своей роли'), findsOneWidget);
      for (final title in <String>[
        'Вход для владельца точки',
        'Вход для менеджера',
        'Вход для сотрудника',
        'Вход курьера',
        'Вход для покупателя',
      ]) {
        expect(find.text(title), findsOneWidget);
      }

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'manager@demo.local');
      await tester.enterText(fields.at(1), 'ChangeMe123!');
      await tester.tap(find.text('Войти'));
      await tester.pumpAndSettle();

      expect(app.lastLoginBody().containsKey('expectedRole'), isFalse);
      expect(app.location, '/home');
    });
  });

  group('Контракт домов после входа — все 6 ролей (реальный UI-логин)', () {
    for (final role in UserRole.values) {
      testWidgets('${role.apiValue} → ${contractHomes[role]}',
          (WidgetTester tester) async {
        final app = await _openApp(
          tester,
          handler: (options) {
            if (options.method == 'POST' &&
                options.uri.path.endsWith('/auth/login')) {
              return FakeResponse(
                statusCode: 201,
                body: <String, dynamic>{
                  'data': <String, dynamic>{
                    'accessToken': 'tok',
                    'user': _userJson(role),
                  },
                },
              );
            }
            return _contractGet(options);
          },
        );

        await _loginThroughUi(app, role);

        expect(app.location, contractHomes[role]);
      });
    }
  });
}

bool adapterHasOtpWithoutRole(FakeHttpClientAdapter adapter) {
  final otpIndex = adapter.requests
      .indexWhere((request) => request.uri.path.endsWith('/auth/otp-request'));
  if (otpIndex < 0) {
    return false;
  }
  final body = jsonDecode(adapter.bodies[otpIndex]) as Map<String, dynamic>;
  return !body.containsKey('expectedRole');
}
