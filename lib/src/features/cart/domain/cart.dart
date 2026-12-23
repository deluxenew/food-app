import '../../../core/utils/uuid.dart';

/// Модификатор позиции корзины (пара modifierId/optionId — контракт backend).
class CartModifier {
  const CartModifier({
    required this.optionId,
    required this.modifierId,
    required this.name,
    required this.priceDeltaCents,
  });

  final String optionId;
  final String modifierId;
  final String name;
  final int priceDeltaCents;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'optionId': optionId,
        'modifierId': modifierId,
        'name': name,
        'priceDelta': priceDeltaCents,
      };

  factory CartModifier.fromJson(Map<String, dynamic> json) => CartModifier(
        optionId: json['optionId'] as String? ?? '',
        modifierId: json['modifierId'] as String? ?? '',
        name: json['name'] as String? ?? '',
        priceDeltaCents: json['priceDelta'] is int
            ? json['priceDelta'] as int
            : int.tryParse('${json['priceDelta']}') ?? 0,
      );
}

/// Позиция корзины: unitPrice — цена единицы С модификаторами (копейки).
class CartLine {
  const CartLine({
    required this.lineId,
    required this.productId,
    required this.name,
    required this.slug,
    required this.quantity,
    required this.unitPriceCents,
    required this.modifiers,
    this.imageUrl,
    this.note,
  });

  final String lineId;
  final String productId;
  final String name;
  final String slug;
  final int quantity;
  final int unitPriceCents;
  final String? imageUrl;
  final List<CartModifier> modifiers;
  final String? note;

  int get lineTotalCents => unitPriceCents * quantity;

  /// Ключ слияния: одинаковый товар + модификаторы + заметка → одна позиция.
  String get mergeKey {
    final modifierIds = modifiers.map((m) => '${m.modifierId}:${m.optionId}').toList()
      ..sort();
    return '$productId|${modifierIds.join(',')}|${note ?? ''}';
  }

  CartLine copyWith({int? quantity, String? note}) => CartLine(
        lineId: lineId,
        productId: productId,
        name: name,
        slug: slug,
        quantity: quantity ?? this.quantity,
        unitPriceCents: unitPriceCents,
        imageUrl: imageUrl,
        modifiers: modifiers,
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'lineId': lineId,
        'productId': productId,
        'name': name,
        'slug': slug,
        'quantity': quantity,
        'unitPrice': unitPriceCents,
        'imageUrl': imageUrl,
        'modifiers': modifiers.map((m) => m.toJson()).toList(),
        'note': note,
      };

  factory CartLine.fromJson(Map<String, dynamic> json) {
    final modifiersJson = json['modifiers'];
    return CartLine(
      lineId: json['lineId'] as String? ?? uuidV4(),
      productId: json['productId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      quantity: json['quantity'] is int ? json['quantity'] as int : 1,
      unitPriceCents: json['unitPrice'] is int
          ? json['unitPrice'] as int
          : int.tryParse('${json['unitPrice']}') ?? 0,
      imageUrl: json['imageUrl'] as String?,
      modifiers: modifiersJson is List
          ? modifiersJson
              .whereType<Map<String, dynamic>>()
              .map(CartModifier.fromJson)
              .toList()
          : <CartModifier>[],
      note: json['note'] as String?,
    );
  }
}

/// Корзина одной точки: персист per-tenant (ключ `cart.<slug>`).
class Cart {
  const Cart({required this.tenantSlug, required this.lines, this.note});

  final String tenantSlug;
  final List<CartLine> lines;

  /// Комментарий ко всему заказу (checkout note).
  final String? note;

  bool get isEmpty => lines.isEmpty;

  int get itemCount =>
      lines.fold(0, (sum, line) => sum + line.quantity);

  int get subtotalCents =>
      lines.fold(0, (sum, line) => sum + line.lineTotalCents);

  Cart copyWith({List<CartLine>? lines, String? note}) => Cart(
        tenantSlug: tenantSlug,
        lines: lines ?? this.lines,
        note: note ?? this.note,
      );

  /// Добавление позиции: идентичная (товар+модификаторы+заметка) — сливается.
  Cart addLine({
    required String productId,
    required String name,
    required String slug,
    required int quantity,
    required int unitPriceCents,
    required List<CartModifier> modifiers,
    String? imageUrl,
    String? note,
  }) {
    final line = CartLine(
      lineId: uuidV4(),
      productId: productId,
      name: name,
      slug: slug,
      quantity: quantity,
      unitPriceCents: unitPriceCents,
      imageUrl: imageUrl,
      modifiers: modifiers,
      note: note,
    );
    final existingIndex =
        lines.indexWhere((entry) => entry.mergeKey == line.mergeKey);
    if (existingIndex >= 0) {
      final merged = lines[existingIndex].copyWith(
        quantity: lines[existingIndex].quantity + quantity,
      );
      final updated = [...lines]..[existingIndex] = merged;
      return Cart(tenantSlug: tenantSlug, lines: updated, note: note);
    }
    return Cart(
      tenantSlug: tenantSlug,
      lines: <CartLine>[...lines, line],
      note: note,
    );
  }

  /// Изменение количества; quantity <= 0 — удаление позиции.
  Cart setQuantity(String lineId, int quantity) {
    if (quantity <= 0) {
      return Cart(
        tenantSlug: tenantSlug,
        lines: lines.where((line) => line.lineId != lineId).toList(),
        note: note,
      );
    }
    return Cart(
      tenantSlug: tenantSlug,
      lines: lines
          .map((line) => line.lineId == lineId ? line.copyWith(quantity: quantity) : line)
          .toList(),
      note: note,
    );
  }

  Cart removeLine(String lineId) => Cart(
        tenantSlug: tenantSlug,
        lines: lines.where((line) => line.lineId != lineId).toList(),
        note: note,
      );

  Cart clearLines() => Cart(tenantSlug: tenantSlug, lines: <CartLine>[], note: null);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'tenantSlug': tenantSlug,
        'note': note,
        'lines': lines.map((line) => line.toJson()).toList(),
      };

  factory Cart.fromJson(Map<String, dynamic> json) {
    final linesJson = json['lines'];
    return Cart(
      tenantSlug: json['tenantSlug'] as String? ?? '',
      note: json['note'] as String?,
      lines: linesJson is List
          ? linesJson
              .whereType<Map<String, dynamic>>()
              .map(CartLine.fromJson)
              .toList()
          : <CartLine>[],
    );
  }
}