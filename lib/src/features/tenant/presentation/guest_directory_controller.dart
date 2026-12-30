import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../data/tenant_directory_repository.dart';
import '../domain/tenant_directory_entry.dart';

/// Состояние гостевого каталога: популярные + результаты поиска.
class GuestDirectoryState {
  const GuestDirectoryState({
    this.popularLoading = false,
    this.popular = const <TenantDirectoryEntry>[],
    this.popularLoaded = false,
    this.searchLoading = false,
    this.query = '',
    this.results = const <TenantDirectoryEntry>[],
    this.searched = false,
    this.error,
  });

  final bool popularLoading;
  final bool popularLoaded;
  final List<TenantDirectoryEntry> popular;

  final bool searchLoading;
  final String query;
  final List<TenantDirectoryEntry> results;

  /// Поиск с непустым запросом уже выполнен (нужен для пустого состояния).
  final bool searched;
  final String? error;

  GuestDirectoryState copyWith({
    bool? popularLoading,
    bool? popularLoaded,
    List<TenantDirectoryEntry>? popular,
    bool? searchLoading,
    String? query,
    List<TenantDirectoryEntry>? results,
    bool? searched,
    String? error,
    bool clearError = false,
  }) {
    return GuestDirectoryState(
      popularLoading: popularLoading ?? this.popularLoading,
      popularLoaded: popularLoaded ?? this.popularLoaded,
      popular: popular ?? this.popular,
      searchLoading: searchLoading ?? this.searchLoading,
      query: query ?? this.query,
      results: results ?? this.results,
      searched: searched ?? this.searched,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Загрузка популярных и поиск точек для гостевого экрана выбора.
class GuestDirectoryController extends StateNotifier<GuestDirectoryState> {
  GuestDirectoryController(this._repository) : super(const GuestDirectoryState());

  final TenantDirectoryRepository _repository;

  Future<void> loadPopular({bool force = false}) async {
    if (state.popularLoading || (state.popularLoaded && !force)) {
      return;
    }
    state = state.copyWith(popularLoading: true, clearError: true);
    try {
      final items = await _repository.list(popular: true, limit: 6);
      state = state.copyWith(
        popularLoading: false,
        popularLoaded: true,
        popular: items,
      );
    } catch (_) {
      // Секция популярных — вспомогательная: при сбое просто скрываем её,
      // ручной поиск/ввод слага остаются доступны.
      state = state.copyWith(popularLoading: false, popularLoaded: true);
    }
  }

  Future<void> search(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      // Возврат к обзору: популярные сохраняем, результаты поиска сбрасываем.
      state = state.copyWith(
        query: '',
        results: const <TenantDirectoryEntry>[],
        searched: false,
        searchLoading: false,
        clearError: true,
      );
      return;
    }

    state = state.copyWith(
      searchLoading: true,
      query: query,
      searched: true,
      clearError: true,
    );
    try {
      final items = await _repository.list(query: query, limit: 20);
      // Защита от гонки: ответ устаревшего запроса не перезаписывает новый.
      if (state.query != query) {
        return;
      }
      state = state.copyWith(searchLoading: false, results: items);
    } catch (error) {
      if (state.query != query) {
        return;
      }
      state = state.copyWith(
        searchLoading: false,
        results: const <TenantDirectoryEntry>[],
        error: error.toString(),
      );
    }
  }
}

final guestDirectoryProvider =
    StateNotifierProvider<GuestDirectoryController, GuestDirectoryState>((ref) {
  return GuestDirectoryController(ref.watch(tenantDirectoryRepositoryProvider));
});
