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
import 'package:food_app/src/core/l10n/generated/app_localizations.dart';
import 'package:food_app/src/features/auth/domain/user_role.dart';
import 'package:food_app/src/features/platform/domain/platform_launch_policy.dart';
import 'package:food_app/src/features/platform/presentation/screens/platform_unavailable_screen.dart';
import 'package:food_app/src/router/app_router.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/link.dart' show LinkDelegate;
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../fakes/fake_http_adapter.dart';

/// Зона платформы в приложении: deep-link `/platform` для SUPER_ADMIN
/// показывает экран «доступно в браузере», кнопка открывает
/// `/platform/login` веб-клиента (url_launcher); чужая роль — guard-редирект.

/// Базовый URL веб-клиента по умолчанию (AppConfig.platformUrl, без
/// --dart-define в тестах) + путь страницы входа платформы.
const String _platformLoginUrl = 'http://localhost:3000/platform/login';

Map<String, dynamic> _superAdminJson() => <String, dynamic>{
      'id': 'u-super-admin',
      'name': 'Platform Admin',
      'email': 'admin@demo.local',
      'role': UserRole.superAdmin.apiValue,
      'hasPassword': true,
      'tenantSlug': 'demo-shaurma',
    };

Map<String, dynamic> _customerJson() => <String, dynamic>{
      'id': 'u-customer',
      'name': 'Demo Customer',
      'email': 'customer@demo.local',
      'role': UserRole.customer.apiValue,
      'hasPassword': true,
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

/// Поднимает FoodApp с предзагруженной сессией (как role_login_test):
/// bootstrap читает user из MemorySecureStore, guard работает по роли.
Future<GoRouter> _openApp(WidgetTester tester, AuthUser user) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = PrefsStore(await SharedPreferences.getInstance());
  final adapter = FakeHttpClientAdapter((options) {
    if (options.uri.path.endsWith('/tenant/info')) {
      return FakeResponse(
        statusCode: 200,
        body: <String, dynamic>{'data': _tenantJson()},
      );
    }
    return FakeResponse(
      statusCode: 404,
      body: <String, dynamic>{
        'error': <String, dynamic>{'code': 'NOT_FOUND', 'message': 'Не найдено'},
      },
    );
  });
  final session = SessionStore(MemorySecureStore());
  await session.save(accessToken: 'initial-tok', user: user);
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
  return container.read(routerProvider);
}

/// Подмена платформы url_launcher: перехватывает URL вместо браузера.
class _FakeUrlLauncher extends UrlLauncherPlatform {
  final List<String> launched = <String>[];

  @override
  final LinkDelegate? linkDelegate = null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }
}

/// url_launcher сообщает об отсутствии обработчика (false).
class _FalseUrlLauncher extends UrlLauncherPlatform {
  @override
  final LinkDelegate? linkDelegate = null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async => false;
}

/// url_launcher бросает исключение.
class _ThrowingUrlLauncher extends UrlLauncherPlatform {
  @override
  final LinkDelegate? linkDelegate = null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    throw StateError('no handler');
  }
}

Widget _localizedApp(Widget child) => MaterialApp(
      locale: const Locale('ru'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    );

void main() {
  testWidgets('SUPER_ADMIN deep-link /platform: экран «доступно в браузере»',
      (WidgetTester tester) async {
    final router = await _openApp(tester, AuthUser.fromJson(_superAdminJson()));

    router.go('/platform');
    await tester.pumpAndSettle();

    expect(find.byType(PlatformUnavailableScreen), findsOneWidget);
    // Заголовок AppBar зоны + подпись элемента рельса ролевого шелла.
    expect(find.text('Платформа'), findsNWidgets(2));
    expect(find.byIcon(Icons.computer), findsOneWidget);
    expect(find.textContaining('доступна только в браузере'), findsOneWidget);
    expect(find.text('Открыть в браузере'), findsOneWidget);
  });

  testWidgets('Кнопка «Открыть в браузере» запускает /platform/login',
      (WidgetTester tester) async {
    final fake = _FakeUrlLauncher();
    final original = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = fake;
    addTearDown(() => UrlLauncherPlatform.instance = original);

    final router = await _openApp(tester, AuthUser.fromJson(_superAdminJson()));
    router.go('/platform');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Открыть в браузере'));
    await tester.pumpAndSettle();

    expect(fake.launched, <String>[_platformLoginUrl]);
  });

  testWidgets('Не SUPER_ADMIN на /platform: guard-редирект в authHome',
      (WidgetTester tester) async {
    final router = await _openApp(tester, AuthUser.fromJson(_customerJson()));

    router.go('/platform');
    await tester.pumpAndSettle();

    // Клиент без выбранной точки: authHome → /tenant-pick (guard отработал).
    expect(
      router.routerDelegate.currentConfiguration.matches.last.matchedLocation,
      '/tenant-pick',
    );
    expect(find.byType(PlatformUnavailableScreen), findsNothing);
  });

  group('PlatformLaunchPolicy (чистая политика release-конфигурации)', () {
    test('release + пустой URL → invalid', () {
      final d = PlatformLaunchPolicy.evaluate(rawUrl: '', isRelease: true);
      expect(d.canLaunch, isFalse);
      expect(d.invalidConfiguration, isTrue);
      expect(d.loginUri, isNull);
    });

    test('release + localhost/127.0.0.1 → invalid', () {
      for (final url in <String>[
        'http://localhost:3000',
        'http://127.0.0.1:3000',
        'http://localhost:3000/platform/login',
      ]) {
        final d = PlatformLaunchPolicy.evaluate(rawUrl: url, isRelease: true);
        expect(d.canLaunch, isFalse, reason: url);
      }
    });

    test('release + реальный домен → ready с /platform/login', () {
      final d = PlatformLaunchPolicy.evaluate(
        rawUrl: 'https://food.example.com',
        isRelease: true,
      );
      expect(d.canLaunch, isTrue);
      expect(d.loginUri.toString(), 'https://food.example.com/platform/login');
    });

    test('debug + пустой URL → dev-фолбэк localhost:3000', () {
      final d = PlatformLaunchPolicy.evaluate(rawUrl: '', isRelease: false);
      expect(d.canLaunch, isTrue);
      expect(d.loginUri.toString(), 'http://localhost:3000/platform/login');
    });

    test('невалидный URL без схемы → invalid даже в debug', () {
      final d = PlatformLaunchPolicy.evaluate(
        rawUrl: 'not a url',
        isRelease: false,
      );
      expect(d.canLaunch, isFalse);
    });
  });

  group('Экран платформы: обратная связь и release-защита', () {
    testWidgets('launchUrl=false → SnackBar с ошибкой открытия',
        (WidgetTester tester) async {
      final original = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = _FalseUrlLauncher();
      addTearDown(() => UrlLauncherPlatform.instance = original);

      await tester.pumpWidget(
        _localizedApp(const PlatformUnavailableScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Открыть в браузере'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('Не удалось открыть страницу платформы'),
          findsOneWidget);
    });

    testWidgets('launchUrl бросил → SnackBar с ошибкой',
        (WidgetTester tester) async {
      final original = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = _ThrowingUrlLauncher();
      addTearDown(() => UrlLauncherPlatform.instance = original);

      await tester.pumpWidget(
        _localizedApp(const PlatformUnavailableScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Открыть в браузере'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('Не удалось открыть страницу платформы'),
          findsOneWidget);
    });

    testWidgets('release + незаданный PLATFORM_URL → сообщение, без кнопки и запуска',
        (WidgetTester tester) async {
      final fake = _FakeUrlLauncher();
      final original = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = fake;
      addTearDown(() => UrlLauncherPlatform.instance = original);

      await tester.pumpWidget(
        _localizedApp(const PlatformUnavailableScreen(
          platformUrlOverride: '',
          releaseModeOverride: true,
        )),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Платформа не настроена'), findsOneWidget);
      expect(find.text('Открыть в браузере'), findsNothing);
      expect(fake.launched, isEmpty);
    });

    testWidgets('release + localhost PLATFORM_URL → сообщение о конфигурации',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        _localizedApp(const PlatformUnavailableScreen(
          platformUrlOverride: 'http://localhost:3000',
          releaseModeOverride: true,
        )),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Платформа не настроена'), findsOneWidget);
      expect(find.text('Открыть в браузере'), findsNothing);
    });

    testWidgets('release + валидный домен → кнопка запускает правильный URL',
        (WidgetTester tester) async {
      final fake = _FakeUrlLauncher();
      final original = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = fake;
      addTearDown(() => UrlLauncherPlatform.instance = original);

      await tester.pumpWidget(
        _localizedApp(const PlatformUnavailableScreen(
          platformUrlOverride: 'https://food.example.com',
          releaseModeOverride: true,
        )),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Открыть в браузере'));
      await tester.pumpAndSettle();

      expect(fake.launched,
          <String>['https://food.example.com/platform/login']);
    });
  });
}
