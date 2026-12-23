import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/network/api_error.dart';
import '../data/menu_repository.dart';
import '../domain/menu_product.dart';

class MenuState {
  const MenuState({
    this.categories = const <MenuCategory>[],
    this.loading = false,
    this.error,
    this.query = '',
  });

  final List<MenuCategory> categories;
  final bool loading;
  final String? error;

  /// Поиск по имени/описанию (клиентский, как на web: весь список в ответе).
  final String query;

  List<MenuCategory> get visible {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) {
      return categories;
    }
    final filtered = <MenuCategory>[];
    for (final category in categories) {
      final products = category.products
          .where((product) =>
              product.name.toLowerCase().contains(needle) ||
              (product.description?.toLowerCase().contains(needle) ?? false))
          .toList();
      if (products.isNotEmpty) {
        filtered.add(
          MenuCategory(
            id: category.id,
            name: category.name,
            slug: category.slug,
            description: category.description,
            sortOrder: category.sortOrder,
            products: products,
          ),
        );
      }
    }
    return filtered;
  }

  MenuProduct? productById(String id) {
    for (final category in categories) {
      for (final product in category.products) {
        if (product.id == id) {
          return product;
        }
      }
    }
    return null;
  }
}

class MenuController extends StateNotifier<MenuState> {
  MenuController(this.repository) : super(const MenuState());

  final MenuRepository repository;

  Future<void> load() async {
    state = MenuState(
      categories: state.categories,
      loading: true,
      error: null,
      query: state.query,
    );
    try {
      final categories = await repository.fetchMenu();
      state = MenuState(categories: categories, query: state.query);
    } catch (error) {
      state = MenuState(
        categories: state.categories,
        error: ApiError.from(error).message,
        query: state.query,
      );
    }
  }

  void setQuery(String query) {
    state = MenuState(
      categories: state.categories,
      loading: state.loading,
      error: state.error,
      query: query,
    );
  }
}

final menuControllerProvider =
    StateNotifierProvider<MenuController, MenuState>((ref) {
  return MenuController(ref.watch(menuRepositoryProvider));
});