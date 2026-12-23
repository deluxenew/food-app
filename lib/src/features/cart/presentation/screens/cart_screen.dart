import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/quantity_stepper.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../../tenant/presentation/tenant_controller.dart';

/// Корзина точки: позиции со степперами, заметка заказа, итог, оформление.
class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: ref.read(cartControllerProvider).note ?? '');
    // Загрузка после первого кадра: state= в initState во время билда
    // запрещает Riverpod (у бейджа корзины есть свой listener).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tenant = ref.read(tenantControllerProvider).tenant;
      if (tenant != null) {
        ref.read(cartControllerProvider.notifier).loadFor(tenant.slug);
      }
      _noteController.text = ref.read(cartControllerProvider).note ?? '';
    });
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.clearCartButton),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancelButton),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.confirmButton),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _noteController.clear();
      await ref.read(cartControllerProvider.notifier).clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cart = ref.watch(cartControllerProvider);

    if (cart.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.shopping_cart_outlined,
                size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(l10n.cartEmpty, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(l10n.cartEmptyHint, style: theme.textTheme.bodySmall),
          ],
        ),
      );
    }

    return Column(
      children: <Widget>[
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              for (final line in cart.lines)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(line.name,
                                  style: theme.textTheme.titleSmall),
                            ),
                            QuantityStepper(
                              quantity: line.quantity,
                              min: 0,
                              onChanged: (value) => ref
                                  .read(cartControllerProvider.notifier)
                                  .setQuantity(line.lineId, value),
                            ),
                          ],
                        ),
                        if (line.modifiers.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              line.modifiers
                                  .map((modifier) => modifier.name)
                                  .join(' · '),
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        if (line.note != null && line.note!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(line.note!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                    fontStyle: FontStyle.italic)),
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Text(Money.format(line.unitPriceCents),
                                style: theme.textTheme.bodySmall),
                            const Spacer(),
                            Text(
                              Money.format(line.lineTotalCents),
                              style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              TextField(
                controller: _noteController,
                onChanged: (value) => ref
                    .read(cartControllerProvider.notifier)
                    .setNote(value.trim().isEmpty ? null : value.trim()),
                decoration: InputDecoration(
                  labelText: l10n.noteLabel,
                  hintText: l10n.noteHint,
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _clear,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: Text(l10n.clearCartButton),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(l10n.cartItemsCount(cart.itemCount),
                        style: theme.textTheme.bodySmall),
                    const Spacer(),
                    Text(l10n.subtotalLabel,
                        style: theme.textTheme.titleMedium),
                    const SizedBox(width: 8),
                    Text(
                      Money.format(cart.subtotalCents),
                      style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => context.push('/checkout'),
                  icon: const Icon(Icons.receipt_long),
                  label: Text(l10n.checkoutButton),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}