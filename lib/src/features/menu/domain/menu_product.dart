import '../../../core/utils/money.dart';

/// Публичное меню (GET /menu): категории → товары → группы модификаторов.
/// Деньги backend отдаёт строками рублей ("250.00") → копейки (Money).
/// Стоп-лист backend не отдаёт — все товары ответа доступны.

class ModifierOption {
  const ModifierOption({
    required this.id,
    required this.name,
    required this.priceDeltaCents,
    required this.isDefault,
  });

  final String id;
  final String name;
  final int priceDeltaCents;
  final bool isDefault;

  factory ModifierOption.fromJson(Map<String, dynamic> json) => ModifierOption(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        priceDeltaCents: Money.tryParse(json['priceDelta'] as String?) ?? 0,
        isDefault: json['isDefault'] as bool? ?? false,
      );
}

class ModifierGroup {
  const ModifierGroup({
    required this.id,
    required this.name,
    required this.isRequired,
    required this.maxSelect,
    required this.options,
  });

  final String id;
  final String name;
  final bool isRequired;

  /// > 1 — можно выбрать несколько (backend maxSelect).
  final int maxSelect;
  final List<ModifierOption> options;

  bool get allowsMultiple => maxSelect > 1;

  factory ModifierGroup.fromJson(Map<String, dynamic> json) {
    final optionsJson = json['options'];
    return ModifierGroup(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      isRequired: json['isRequired'] as bool? ?? false,
      maxSelect: json['maxSelect'] as int? ?? 1,
      options: optionsJson is List
          ? optionsJson
              .whereType<Map<String, dynamic>>()
              .map(ModifierOption.fromJson)
              .toList()
          : <ModifierOption>[],
    );
  }
}

class MenuProduct {
  const MenuProduct({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.slug,
    required this.description,
    required this.priceCents,
    required this.prepTimeMin,
    required this.modifierGroups,
    this.oldPriceCents,
    this.imageUrl,
    this.weightGrams,
    this.calories,
    this.tags = const <String>[],
  });

  final String id;
  final String categoryId;
  final String name;
  final String slug;
  final String? description;
  final int priceCents;
  final int? oldPriceCents;
  final String? imageUrl;
  final int prepTimeMin;
  final int? weightGrams;
  final int? calories;
  final List<String> tags;
  final List<ModifierGroup> modifierGroups;

  /// Цена единицы с учётом выбранных модификаторов (копейки).
  int unitPriceWith(Iterable<ModifierOption> selected) {
    var total = priceCents;
    for (final option in selected) {
      total += option.priceDeltaCents;
    }
    return total;
  }

  factory MenuProduct.fromJson(Map<String, dynamic> json, {required String categoryId}) {
    final modifiersJson = json['modifiers'];
    return MenuProduct(
      id: json['id'] as String? ?? '',
      categoryId: categoryId,
      name: json['name'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      description: json['description'] as String?,
      priceCents: Money.tryParse(json['price'] as String?) ?? 0,
      oldPriceCents: Money.tryParse(json['oldPrice'] as String?),
      imageUrl: json['imageUrl'] as String?,
      prepTimeMin: json['preparationTimeMin'] as int? ?? 0,
      weightGrams: json['weightGrams'] as int?,
      calories: json['calories'] as int?,
      tags: (json['tags'] as List?)?.whereType<String>().toList() ?? <String>[],
      modifierGroups: modifiersJson is List
          ? modifiersJson
              .whereType<Map<String, dynamic>>()
              .map(ModifierGroup.fromJson)
              .toList()
          : <ModifierGroup>[],
    );
  }
}

class MenuCategory {
  const MenuCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.sortOrder,
    required this.products,
    this.description,
  });

  final String id;
  final String name;
  final String slug;
  final String? description;
  final int sortOrder;
  final List<MenuProduct> products;

  factory MenuCategory.fromJson(Map<String, dynamic> json) {
    final productsJson = json['products'];
    final categoryId = json['id'] as String? ?? '';
    return MenuCategory(
      id: categoryId,
      name: json['name'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      description: json['description'] as String?,
      sortOrder: json['sortOrder'] as int? ?? 0,
      products: productsJson is List
          ? productsJson
              .whereType<Map<String, dynamic>>()
              .map((product) => MenuProduct.fromJson(product, categoryId: categoryId))
              .toList()
          : <MenuProduct>[],
    );
  }
}

/// Парсинг ответа GET /menu (список категорий).
List<MenuCategory> parseMenu(List<dynamic> rows) {
  final categories = rows
      .whereType<Map<String, dynamic>>()
      .map(MenuCategory.fromJson)
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return categories;
}