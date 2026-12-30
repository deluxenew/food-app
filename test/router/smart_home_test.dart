import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/features/auth/domain/auth_user.dart';
import 'package:food_app/src/features/auth/domain/user_role.dart';
import 'package:food_app/src/features/auth/presentation/session_controller.dart';
import 'package:food_app/src/features/tenant/domain/tenant_membership.dart';
import 'package:food_app/src/router/smart_home.dart';

/// Умный дом для tenant-less персонала: чистая матрица
/// «роль × (одна точка / несколько / ноль)».
///
/// Контракт точек: session.tenantSlug (текущая модель backend — одна точка
/// на пользователя) или будущий GET /users/me/tenants (список).

AuthState _session(UserRole role, {String? tenantSlug}) {
  return AuthState(
    status: AuthStatus.authenticated,
    user: AuthUser(
      id: 'u-${role.apiValue}',
      name: 'User ${role.apiValue}',
      email: '${role.apiValue.toLowerCase()}@demo.local',
      role: role,
      hasPassword: true,
      tenantId: tenantSlug == null ? null : 't-$tenantSlug',
      tenantSlug: tenantSlug,
    ),
  );
}

const TenantMembership _t1 =
    TenantMembership(tenantId: 't1', slug: 'demo-shaurma', name: 'Demo Shaurma');
const TenantMembership _t2 =
    TenantMembership(tenantId: 't2', slug: 'costroma-grill', name: 'Costroma Grill');

void main() {
  group('roleHomeRoute — единый контракт домов', () {
    test('точные дома всех 6 ролей', () {
      expect(roleHomeRoute(UserRole.superAdmin), '/platform');
      expect(roleHomeRoute(UserRole.tenantOwner), '/home');
      expect(roleHomeRoute(UserRole.manager), '/home');
      // STAFF: дом — заказы точки, а не витрина.
      expect(roleHomeRoute(UserRole.staff), '/staff/orders');
      expect(roleHomeRoute(UserRole.courier), '/courier');
      expect(roleHomeRoute(UserRole.customer), '/home');
    });
  });

  group('resolveSmartHome — зоны без точки', () {
    test('SUPER_ADMIN всегда → /platform', () {
      final d = resolveSmartHome(
        session: _session(UserRole.superAdmin),
        tenants: const <TenantMembership>[],
        hasSelectedTenant: false,
      );
      expect(d.route, '/platform');
      expect(d.shouldAutoSelect, isFalse);
    });

    test('COURIER всегда → /courier (его зона не требует TenantInfo)', () {
      final d = resolveSmartHome(
        session: _session(UserRole.courier),
        tenants: const <TenantMembership>[],
        hasSelectedTenant: false,
      );
      expect(d.route, '/courier');
      expect(d.shouldAutoSelect, isFalse);
    });
  });

  group('resolveSmartHome — матрица tenant-ролей', () {
    final tenantRoles = <UserRole>[
      UserRole.tenantOwner,
      UserRole.manager,
      UserRole.staff,
      UserRole.customer,
    ];

    for (final role in tenantRoles) {
      group(role.apiValue, () {
        test('точка уже выбрана → дом роли без запроса списка', () {
          final d = resolveSmartHome(
            session: _session(role, tenantSlug: 'demo-shaurma'),
            tenants: const <TenantMembership>[],
            hasSelectedTenant: true,
          );
          expect(d.route, roleHomeRoute(role));
          expect(d.shouldAutoSelect, isFalse);
        });

        test('одна доступная точка → авто-выбор её слага и дом роли', () {
          final d = resolveSmartHome(
            session: _session(role),
            tenants: const <TenantMembership>[_t1],
            hasSelectedTenant: false,
          );
          expect(d.route, roleHomeRoute(role));
          expect(d.shouldAutoSelect, isTrue);
          expect(d.autoSelectSlug, 'demo-shaurma');
        });

        test('несколько точек → /tenant-pick в режиме choose со списком', () {
          final d = resolveSmartHome(
            session: _session(role),
            tenants: const <TenantMembership>[_t1, _t2],
            hasSelectedTenant: false,
          );
          expect(d.route, '/tenant-pick');
          expect(d.shouldAutoSelect, isFalse);
          expect(d.pickMode, TenantPickMode.choose);
          expect(d.tenants, hasLength(2));
        });

        test('ноль точек → /tenant-pick; владелец — онбординг, остальные — empty',
            () {
          final d = resolveSmartHome(
            session: _session(role),
            tenants: const <TenantMembership>[],
            hasSelectedTenant: false,
          );
          expect(d.route, '/tenant-pick');
          expect(d.shouldAutoSelect, isFalse);
          expect(
            d.pickMode,
            role == UserRole.tenantOwner
                ? TenantPickMode.onboarding
                : TenantPickMode.empty,
          );
        });
      });
    }
  });

  group('tenantPickModeFor', () {
    test('гость → manual (ручной ввод слага)', () {
      const guest = AuthState(status: AuthStatus.guest);
      expect(
        tenantPickModeFor(session: guest, tenants: const <TenantMembership>[]),
        TenantPickMode.manual,
      );
    });

    test('владелец с точками → choose; без точек → onboarding', () {
      expect(
        tenantPickModeFor(
          session: _session(UserRole.tenantOwner),
          tenants: const <TenantMembership>[_t1],
        ),
        TenantPickMode.choose,
      );
      expect(
        tenantPickModeFor(
          session: _session(UserRole.tenantOwner),
          tenants: const <TenantMembership>[],
        ),
        TenantPickMode.onboarding,
      );
    });

    test('STAFF/MANAGER/CUSTOMER без точек → empty (не онбординг владельца)',
        () {
      for (final role in <UserRole>[
        UserRole.manager,
        UserRole.staff,
        UserRole.customer,
      ]) {
        expect(
          tenantPickModeFor(
            session: _session(role),
            tenants: const <TenantMembership>[],
          ),
          TenantPickMode.empty,
          reason: role.apiValue,
        );
      }
    });

    test('платформа/курьер → manual (экран точки им не нужен)', () {
      expect(
        tenantPickModeFor(
          session: _session(UserRole.superAdmin),
          tenants: const <TenantMembership>[],
        ),
        TenantPickMode.manual,
      );
      expect(
        tenantPickModeFor(
          session: _session(UserRole.courier),
          tenants: const <TenantMembership>[],
        ),
        TenantPickMode.manual,
      );
    });
  });
}
