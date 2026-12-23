import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/quantity_stepper.dart';
import '../../../cart/domain/cart.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../domain/menu_product.dart';

/// Модалка товара: количество, группы модификаторов (required/maxSelect),
/// заметка к позиции → добавление в корзину.
class ProductSheet extends ConsumerStatefulWidget {
  const ProductSheet({required this.product, super.key});

  final MenuProduct product;

  @override
  ConsumerState<ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends ConsumerState<ProductSheet> {
  int _quantity = 1;
  final Map<String, Set<String>> _selected = <String, Set<String>>{};
  final TextEditingController _noteController = TextEditingController();
  bool _requiredError = false;

  @override
  void initState() {
    super.initState();
    // Опции по умолчанию — в выбор (зеркало web-корзины).
    for (final group in widget.product.modifierGroups) {
      final defaults = group.options
          .where((option) => option.isDefault)
          .map((option) => option.id)
          .toSet();
      if (defaults.isNotEmpty) {
        _selected[group.id] = defaults;
      }
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  bool _groupValid(ModifierGroup group) {
    final selected = _selected[group.id] ?? <String>{};
    if (group.isRequired && selected.isEmpty) {
      return false;
    }
    if (selected.length > group.maxSelect) {
      return false;
    }
    return true;
  }

  List<CartModifier> _collectModifiers() {
    final result = <CartModifier>[];
    for (final group in widget.product.modifierGroups) {
      final selected = _selected[group.id] ?? <String>{};
      for (final option in group.options) {
        if (selected.contains(option.id)) {
          result.add(CartModifier(
            optionId: option.id,
            modifierId: group.id,
            name: '${group.name}: ${option.name}',
            priceDeltaCents: option.priceDeltaCents,
          ));
        }
      }
    }
    return result;
  }

  void _addToCart() {
    final l10n = AppLocalizations.of(context);
    final allValid =
        widget.product.modifierGroups.every(_groupValid);
    if (!allValid) {
      setState(() => _requiredError = true);
      return;
    }
    final modifiers = _collectModifiers();
    final note = _noteController.text.trim();
    ref.read(cartControllerProvider.notifier).addLine(
      productId: widget.product.id,
      name: widget.product.name,
      slug: widget.product.slug,
      quantity: _quantity,
      unitPriceCents: widget.product.unitPriceWith(
        modifiers
            .map((modifier) => ModifierOption(
                  id: modifier.optionId,
                  name: modifier.name,
                  priceDeltaCents: modifier.priceDeltaCents,
                  isDefault: false,
                ))
            .toList(),
      ),
      modifiers: modifiers,
      imageUrl: widget.product.imageUrl,
      note: note.isEmpty ? null : note,
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${widget.product.name} — ${l10n.navCart}')),
    );
  }

  void _toggle(ModifierGroup group, ModifierOption option) {
    setState(() {
      _requiredError = false;
      final selected = _selected.putIfAbsent(group.id, () => <String>{});
      if (group.allowsMultiple) {
        if (selected.contains(option.id)) {
          selected.remove(option.id);
        } else if (selected.length < group.maxSelect) {
          selected.add(option.id);
        }
      } else {
        if (selected.contains(option.id)) {
          selected.remove(option.id);
        } else {
          selected
            ..clear()
            ..add(option.id);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final product = widget.product;
    final unitPrice = product.unitPriceWith(
      _collectModifiers().map((modifier) => ModifierOption(
            id: modifier.optionId,
            name: modifier.name,
            priceDeltaCents: modifier.priceDeltaCents,
            isDefault: false,
          )).toList(),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Контент скроллится; кнопка добавления прижата к низу —
            // при длинных списках модификаторов не переполняет sheet.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(product.name, style: theme.textTheme.titleLarge),
                    if (product.description != null &&
                        product.description!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(product.description!, style: theme.textTheme.bodyMedium),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Text(
                          Money.format(unitPrice),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        QuantityStepper(
                          quantity: _quantity,
                          onChanged: (value) => setState(() => _quantity = value),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (product.weightGrams != null || product.calories != null)
                      Text(
                        [
                          if (product.weightGrams != null)
                            l10n.weightLabel(product.weightGrams!),
                          if (product.calories != null)
                            l10n.caloriesLabel(product.calories!),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    for (final group in product.modifierGroups) ...<Widget>[
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Text(group.name, style: theme.textTheme.titleSmall),
                          if (group.isRequired) ...<Widget>[
                            const SizedBox(width: 8),
                            Badge(
                              label: Text(l10n.requiredBadge),
                              backgroundColor: theme.colorScheme.error,
                              textColor: theme.colorScheme.onError,
                            ),
                          ],
                        ],
                      ),
                      if (group.allowsMultiple)
                        Text(
                          'max ${group.maxSelect}',
                          style: theme.textTheme.bodySmall,
                        ),
                      for (final option in group.options)
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(option.name),
                          subtitle: option.priceDeltaCents != 0
                              ? Text(Money.format(option.priceDeltaCents))
                              : null,
                          value: (_selected[group.id] ?? <String>{}).contains(option.id),
                          onChanged: (_) => _toggle(group, option),
                        ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _noteController,
                      decoration: InputDecoration(
                        labelText: l10n.noteLabel,
                        hintText: l10n.noteHint,
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_requiredError)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l10n.modifierError,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _addToCart,
              icon: const Icon(Icons.add_shopping_cart),
              label: Text(l10n.addToCartButton),
            ),
          ],
        ),
      ),
    );
  }
}