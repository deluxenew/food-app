import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/presentation/session_controller.dart';
import '../data/my_tenants_repository.dart';
import '../domain/tenant_membership.dart';

/// Состояние списка доступных точек пользователя.
class MyTenantsState {
  const MyTenantsState({
    this.loading = false,
    this.loaded = false,
    this.tenants = const <TenantMembership>[],
  });

  final bool loading;

  /// Первая загрузка завершена (успешно или с фолбэком на сессию).
  final bool loaded;
  final List<TenantMembership> tenants;
}

/// Загружает доступные точки пользователя: сначала с backend
/// (`GET /users/me/tenants`), при отсутствии эндпоинта/сети — единственная
/// точка из сессии (`user.tenantSlug`).
class MyTenantsController extends StateNotifier<MyTenantsState> {
  MyTenantsController(this._repository, this._readSession)
      : super(const MyTenantsState());

  final MyTenantsRepository _repository;
  final AuthState Function() _readSession;

  Future<List<TenantMembership>> load({bool force = false}) async {
    if (state.loading) {
      return state.tenants;
    }
    if (state.loaded && !force) {
      return state.tenants;
    }
    state = const MyTenantsState(loading: true);
    try {
      final remote = await _repository.listMine();
      state = MyTenantsState(loaded: true, tenants: remote);
      return remote;
    } catch (_) {
      // Эндпоинт ещё не реализован (404), нет сети или ошибка ответа:
      // сессионный tenantSlug — рабочий фолбэк для текущей модели
      // «одна точка на пользователя».
      final fallback = _tenantsFromSession();
      state = MyTenantsState(loaded: true, tenants: fallback);
      return fallback;
    }
  }

  List<TenantMembership> _tenantsFromSession() {
    final user = _readSession().user;
    final slug = user?.tenantSlug;
    if (user == null || slug == null || slug.trim().isEmpty) {
      return const <TenantMembership>[];
    }
    return <TenantMembership>[
      TenantMembership(
        tenantId: user.tenantId ?? '',
        slug: slug.trim(),
      ),
    ];
  }
}

final myTenantsProvider =
    StateNotifierProvider<MyTenantsController, MyTenantsState>((ref) {
  return MyTenantsController(
    ref.watch(myTenantsRepositoryProvider),
    () => ref.read(sessionControllerProvider),
  );
});
