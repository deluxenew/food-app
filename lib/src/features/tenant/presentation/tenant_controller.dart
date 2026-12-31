import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/network/api_error.dart';
import '../../../core/storage/prefs_store.dart';
import '../../../core/network/tenant_context.dart';
import '../data/tenant_repository.dart';
import '../domain/tenant_info.dart';

class TenantState {
  const TenantState({
    this.tenant,
    this.loading = false,
    this.error,
    this.recentSlugs = const <String>[],
  });

  final TenantInfo? tenant;
  final bool loading;
  final String? error;
  final List<String> recentSlugs;

  bool get hasTenant => tenant != null;
}

/// Выбранная витрина: TenantContext.slug проставляется на все запросы
/// (tenant-роуты backend без X-Tenant-Slug → 404) + недавние slug в prefs.
class TenantController extends StateNotifier<TenantState> {
  TenantController(this.repository, this.context, this.prefs)
      : super(TenantState(recentSlugs: prefs.getStringList(_recentKey))) {
    final slug = context.slug;
    if (slug != null && slug.isNotEmpty) {
      // Сессия восстановлена — tenantSlug пользователя уже в контексте.
      state = TenantState(
        recentSlugs: state.recentSlugs,
        tenant: null, // подтянется через selectBySlug при входе
      );
    }
  }

  final TenantRepository repository;
  final TenantContext context;
  final PrefsStore prefs;

  static const String _recentKey = 'recent_tenants';
  static const int _recentLimit = 5;

  /// Монотонный токен попытки выбора точки. Нужен для параллельных смен
  /// (cold-start `restoreFor` и ручной переключатель): устаревшая попытка
  /// не должна откатывать контекст/состояние поверх более новой.
  int _selectionGeneration = 0;

  /// Загрузка и выбор точки по slug; ошибка — в state.error (rethrow для UI).
  Future<TenantInfo> selectBySlug(String slug) async {
    final trimmed = slug.trim();
    // Интерсептор Dio проставляет X-Tenant-Slug из context.slug и
    // перезаписывает per-request заголовок. При СМЕНЕ точки в контексте
    // ещё старый слаг — поэтому обновляем контекст до запроса, иначе
    // /tenant/info вернёт старую точку. При сбое откатываем контекст.
    final generation = ++_selectionGeneration;
    final previousSlug = context.slug;
    context.slug = trimmed;
    state = TenantState(
      tenant: state.tenant,
      loading: true,
      error: null,
      recentSlugs: state.recentSlugs,
    );
    try {
      final info = await repository.getBySlug(trimmed);
      context.slug = info.slug;
      _remember(info.slug);
      state = TenantState(tenant: info, recentSlugs: state.recentSlugs);
      return info;
    } catch (error) {
      // Откат и ошибка глобального состояния — только для последней попытки:
      // параллельная более новая смена уже владеет контекстом, а устаревший
      // откат (например, cold-start restoreFor vs переключатель) её перетрёт.
      if (generation == _selectionGeneration) {
        context.slug = previousSlug;
        state = TenantState(
          tenant: state.tenant,
          error: ApiError.from(error).message,
          recentSlugs: state.recentSlugs,
        );
      }
      rethrow;
    }
  }

  /// Тихое восстановление точки авторизованного пользователя
  /// (user.tenantSlug); сбой — null, UI сам решит (экран выбора).
  Future<TenantInfo?> restoreFor(String? slug) async {
    if (slug == null || slug.isEmpty) {
      return null;
    }
    try {
      return await selectBySlug(slug);
    } catch (_) {
      return null;
    }
  }

  /// Гость без точки: по умолчанию тихо открывается последняя
  /// использованная витрина (сбой — null, UI покажет экран выбора).
  Future<TenantInfo?> restoreLast() async {
    if (state.recentSlugs.isEmpty) {
      return null;
    }
    return restoreFor(state.recentSlugs.first);
  }

  /// Смена точки (профиль): контекст гасится, недавние сохраняются.
  void clear() {
    context.slug = null;
    state = TenantState(recentSlugs: state.recentSlugs);
  }

  void _remember(String slug) {
    final updated = <String>[
      slug,
      ...state.recentSlugs.where((entry) => entry != slug),
    ].take(_recentLimit).toList();
    state = TenantState(
      tenant: state.tenant,
      loading: state.loading,
      recentSlugs: updated,
    );
    prefs.setStringList(_recentKey, updated);
  }
}

final tenantControllerProvider =
    StateNotifierProvider<TenantController, TenantState>((ref) {
  return TenantController(
    ref.watch(tenantRepositoryProvider),
    ref.watch(tenantContextProvider),
    ref.watch(prefsProvider),
  );
});