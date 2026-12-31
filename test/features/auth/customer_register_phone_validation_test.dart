import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:food_app/src/core/di/providers.dart';
import 'package:food_app/src/core/l10n/generated/app_localizations.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/prefs_store.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/auth/presentation/screens/customer_register_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_http_adapter.dart';

/// Валидация телефона при регистрации клиента витрины (коммит 1a174b9
/// shipped без теста): пустой → обязательные поля; неверный формат →
/// phoneFormatError; валидный → телефон уходит в теле POST.
///
/// Regex зеркалит backend customerRegisterSchema: ^\+?[0-9]{10,15}$.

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

Future<void> _pump(
  WidgetTester tester, {
  required FakeHttpClientAdapter adapter,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  final session = SessionStore(MemorySecureStore());
  final context = TenantContext();
  final api = ApiClient(session: session, tenant: context);
  api.dio.httpClientAdapter = adapter;

  final router = GoRouter(
    initialLocation: '/',
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => const CustomerRegisterScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (_, _) =>
            const Scaffold(body: Center(child: Text('HOME_SCREEN'))),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        prefsProvider.overrideWithValue(prefs),
        secureStoreProvider.overrideWithValue(MemorySecureStore()),
        sessionStoreProvider.overrideWithValue(session),
        apiClientProvider.overrideWithValue(api),
        tenantContextProvider.overrideWithValue(context),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Поля формы по порядку: слаг, имя, email, телефон, пароль.
Future<void> _fillCommon(
  WidgetTester tester, {
  required String phone,
  bool includePhone = true,
}) async {
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), 'demo-shaurma');
  await tester.enterText(fields.at(1), 'Тест Клиент');
  await tester.enterText(fields.at(2), 'customer.phone@demo.local');
  if (includePhone) {
    await tester.enterText(fields.at(3), phone);
  }
  await tester.enterText(fields.at(4), 'ChangeMe123!');
}

void main() {
  testWidgets('пустой телефон → ошибка обязательных полей, запрос не уходит',
      (WidgetTester tester) async {
    final adapter = FakeHttpClientAdapter((options) {
      return FakeResponse(
        statusCode: 500,
        body: <String, dynamic>{'error': <String, dynamic>{'code': 'SHOULD_NOT_CALL'}},
      );
    });
    await _pump(tester, adapter: adapter);

    await _fillCommon(tester, phone: '', includePhone: false);
    await tester.tap(find.text('Зарегистрироваться'));
    await tester.pump();

    expect(find.text('Заполните обязательные поля'), findsOneWidget);
    expect(
      adapter.requests.any((r) => r.uri.path.contains('customer-register')),
      isFalse,
    );
  });

  testWidgets('неверный формат телефона → phoneFormatError',
      (WidgetTester tester) async {
    final adapter = FakeHttpClientAdapter((options) {
      return FakeResponse(
        statusCode: 500,
        body: <String, dynamic>{'error': <String, dynamic>{'code': 'SHOULD_NOT_CALL'}},
      );
    });
    await _pump(tester, adapter: adapter);

    await _fillCommon(tester, phone: '123');
    await tester.tap(find.text('Зарегистрироваться'));
    await tester.pump();

    expect(
      find.text('Телефон: 10–15 цифр, например +79001234567'),
      findsOneWidget,
    );
    expect(
      adapter.requests.any((r) => r.uri.path.contains('customer-register')),
      isFalse,
    );
  });

  testWidgets('валидный телефон → POST уходит с phone и ведёт на витрину',
      (WidgetTester tester) async {
    final adapter = FakeHttpClientAdapter((options) {
      final path = options.uri.path;
      if (path.endsWith('/auth/customer-register')) {
        return FakeResponse(
          statusCode: 201,
          body: <String, dynamic>{
            'data': <String, dynamic>{
              'accessToken': 'tok',
              'refreshToken': 'rt',
              'user': <String, dynamic>{
                'id': 'u-customer',
                'name': 'Тест Клиент',
                'email': 'customer.phone@demo.local',
                'phone': '+79001234567',
                'role': 'CUSTOMER',
                'hasPassword': true,
                'tenantSlug': 'demo-shaurma',
              },
            },
          },
        );
      }
      if (path.endsWith('/tenant/info')) {
        return FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': _tenantJson()},
        );
      }
      return FakeResponse(
        statusCode: 404,
        body: <String, dynamic>{
          'error': <String, dynamic>{'code': 'NOT_FOUND', 'message': 'no'},
        },
      );
    });
    await _pump(tester, adapter: adapter);

    await _fillCommon(tester, phone: '+79001234567');
    await tester.tap(find.text('Зарегистрироваться'));
    await tester.pumpAndSettle();

    final index = adapter.requests
        .indexWhere((r) => r.uri.path.endsWith('/auth/customer-register'));
    expect(index, greaterThanOrEqualTo(0));
    final body = jsonDecode(adapter.bodies[index]) as Map<String, dynamic>;
    expect(body['phone'], '+79001234567');
    expect(body['email'], 'customer.phone@demo.local');

    // Успешная регистрация выбирает точку и ведёт на витрину.
    expect(find.text('HOME_SCREEN'), findsOneWidget);
  });
}
