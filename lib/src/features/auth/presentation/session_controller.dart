import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../data/auth_repository.dart';
import '../domain/auth_user.dart';
import '../domain/user_role.dart';
import '../data/session_store.dart';

enum AuthStatus { unknown, guest, authenticated }

class AuthState {
  const AuthState({required this.status, this.user});

  final AuthStatus status;
  final AuthUser? user;

  bool get isUnknown => status == AuthStatus.unknown;
  bool get isGuest => status == AuthStatus.guest;
  bool get isAuthenticated => status == AuthStatus.authenticated;

  UserRole get role => user?.role ?? UserRole.customer;
  bool get isStaff => user?.role.isTenantStaff ?? false;

  /// Право записи настроек точки (backend @Roles TENANT_OWNER/MANAGER):
  /// STAFF и COURIER получают 403, поэтому зона закрыта для них в UI.
  bool get canManageTenant =>
      user?.role == UserRole.tenantOwner || user?.role == UserRole.manager;
  bool get isPlatformAdmin => user?.role.isPlatformAdmin ?? false;
  bool get isCourier => user?.role == UserRole.courier;
}

class SessionController extends StateNotifier<AuthState> {
  SessionController(this.session, this.repository)
      : super(const AuthState(status: AuthStatus.unknown));

  final SessionStore session;
  final AuthRepository repository;

  /// Стартовая загрузка сессии из secure storage (main → FoodApp.initState).
  Future<void> bootstrap() async {
    await session.bootstrap();
    final user = session.user;
    state = user != null
        ? AuthState(status: AuthStatus.authenticated, user: user)
        : const AuthState(status: AuthStatus.guest);
  }

  /// Email ИЛИ телефон (ровно одно из полей — контракт backend).
  /// [expectedRole] — проверка роли для выделенных экранов входа.
  Future<void> login({
    String? email,
    String? phone,
    required String password,
    UserRole? expectedRole,
  }) async {
    await repository.login(
      email: email,
      phone: phone,
      password: password,
      expectedRole: expectedRole,
    );
    state = AuthState(status: AuthStatus.authenticated, user: session.user);
  }

  Future<void> register({
    required String email,
    required String password,
    required String name,
    required String tenantSlug,
  }) async {
    await repository.register(
      email: email,
      password: password,
      name: name,
      tenantSlug: tenantSlug,
    );
    state = AuthState(status: AuthStatus.authenticated, user: session.user);
  }

  Future<void> registerCustomer({
    required String name,
    required String email,
    String? phone,
    required String password,
    required String tenantSlug,
  }) async {
    await repository.registerCustomer(
      name: name,
      email: email,
      phone: phone,
      password: password,
      tenantSlug: tenantSlug,
    );
    state = AuthState(status: AuthStatus.authenticated, user: session.user);
  }

  /// OTP-вход: identifier + код (может создать passwordless-аккаунт).
  Future<void> verifyOtp(
    String identifier,
    String code, {
    String? tenantSlug,
    String? name,
    String? email,
  }) async {
    await repository.otpVerify(
      identifier,
      code,
      tenantSlug: tenantSlug,
      name: name,
      email: email,
    );
    state = AuthState(status: AuthStatus.authenticated, user: session.user);
  }

  /// Актуализация профиля с backend (GET /auth/me).
  Future<void> refreshUser() async {
    final user = await repository.me();
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = await repository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }

  Future<void> logout() async {
    await repository.logout();
    state = const AuthState(status: AuthStatus.guest);
  }

  /// Refresh невозможен/не удался (ApiClient.onSessionExpired):
  /// гасим локальную сессию без запроса к backend.
  Future<void> onSessionExpired() async {
    await session.clear();
    state = const AuthState(status: AuthStatus.guest);
  }
}

final sessionControllerProvider =
    StateNotifierProvider<SessionController, AuthState>((ref) {
  return SessionController(
    ref.watch(sessionStoreProvider),
    ref.watch(authRepositoryProvider),
  );
});