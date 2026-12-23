import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/money.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../../cart/presentation/cart_controller.dart';
import '../../../tenant/presentation/tenant_controller.dart';
import '../../domain/order.dart';
import '../checkout_controller.dart';

/// Оформление: канал (самовывоз/доставка), контакты, адрес; Idempotency-Key
/// одной попытки оформляется контроллером (ретрай не плодит дубли).
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _noteController = TextEditingController();
  bool _filledFromSession = false;

  @override
  void initState() {
    super.initState();
    // Предзаполнение контактов из сессии (один раз, без перезаписи ввода).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = ref.read(sessionControllerProvider).user;
      if (user != null && !_filledFromSession) {
        _filledFromSession = true;
        _nameController.text = user.name;
        _phoneController.text = user.phone ?? '';
      }
      final cart = ref.read(cartControllerProvider);
      _noteController.text = cart.note ?? '';
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    final l10n = AppLocalizations.of(context);
    final tenant = ref.read(tenantControllerProvider).tenant;
    final cart = ref.read(cartControllerProvider);
    if (tenant == null || cart.isEmpty) {
      return;
    }
    if (!ref.read(checkoutControllerProvider.notifier).fieldsValid) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.requiredFieldsError)));
      return;
    }
    try {
      final order = await ref.read(checkoutControllerProvider.notifier)
          .placeOrder(tenantSlug: tenant.slug, cart: cart);
      // Успех: корзина чистая; следующая попытка получит новый ключ.
      await ref.read(cartControllerProvider.notifier).clear();
      ref.read(checkoutControllerProvider.notifier).resetAttempt();
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          icon: Icon(Icons.check_circle,
              color: Theme.of(dialogContext).colorScheme.primary),
          title: Text(l10n.orderPlacedTitle),
          content: Text(l10n.orderPlacedMessage(order.number)),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.trackOrderButton),
            ),
          ],
        ),
      );
      if (mounted) {
        _goTrack(order);
      }
    } on Object catch (_) {
      // Ошибка уже в state.error контроллера.
    }
  }

  void _goTrack(Order order) {
    final token = order.customerAccessToken;
    final query = <String, String>{'tenant': order.tenantSlug};
    if (token != null && token.isNotEmpty) {
      query['token'] = token;
    }
    // replace (не go): оформление заменяется трекингом, стрелка «назад»
    // ведёт в меню, а не к пустой форме уже оформленного заказа.
    context.replace('/track/${order.id}?${query.entries.map((e) => '${e.key}=${e.value}').join('&')}');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final cart = ref.watch(cartControllerProvider);
    final checkout = ref.watch(checkoutControllerProvider);
    final tenant = ref.watch(tenantControllerProvider).tenant;

    final belowMin = tenant != null &&
        tenant.minOrderKopecks > 0 &&
        cart.subtotalCents < tenant.minOrderKopecks;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.checkoutTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l10n.checkoutChannelTitle,
                      style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SegmentedButton<OrderChannel>(
                    segments: <ButtonSegment<OrderChannel>>[
                      ButtonSegment<OrderChannel>(
                        value: OrderChannel.pickup,
                        label: Text(l10n.channelPickup),
                        icon: const Icon(Icons.storefront_outlined),
                      ),
                      ButtonSegment<OrderChannel>(
                        value: OrderChannel.delivery,
                        label: Text(l10n.channelDelivery),
                        icon: const Icon(Icons.delivery_dining_outlined),
                      ),
                    ],
                    selected: <OrderChannel>{checkout.channel},
                    onSelectionChanged: checkout.submitting
                        ? null
                        : (selection) => ref
                            .read(checkoutControllerProvider.notifier)
                            .setChannel(selection.first),
                  ),
                  const SizedBox(height: 20),
                  Text(l10n.customerSectionTitle, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    enabled: !checkout.submitting,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.checkoutNameLabel,
                      prefixIcon: const Icon(Icons.badge_outlined),
                    ),
                    onChanged: (value) => ref
                        .read(checkoutControllerProvider.notifier)
                        .setName(value),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneController,
                    enabled: !checkout.submitting,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.checkoutPhoneLabel,
                      prefixIcon: const Icon(Icons.phone_outlined),
                    ),
                    onChanged: (value) => ref
                        .read(checkoutControllerProvider.notifier)
                        .setPhone(value),
                  ),
                  if (checkout.channel == OrderChannel.delivery) ...<Widget>[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _addressController,
                      enabled: !checkout.submitting,
                      decoration: InputDecoration(
                        labelText: l10n.checkoutAddressLabel,
                        hintText: l10n.checkoutAddressHint,
                        prefixIcon: const Icon(Icons.location_on_outlined),
                      ),
                      onChanged: (value) => ref
                          .read(checkoutControllerProvider.notifier)
                          .setAddress(value),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _noteController,
                    enabled: !checkout.submitting,
                    decoration: InputDecoration(
                      labelText: l10n.checkoutNoteLabel,
                      prefixIcon: const Icon(Icons.notes_outlined),
                    ),
                    onChanged: (value) => ref
                        .read(checkoutControllerProvider.notifier)
                        .setNote(value),
                  ),
                  if (belowMin) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.info_outline,
                              color: theme.colorScheme.onErrorContainer),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.belowMinOrderWarning(
                                Money.format(tenant.minOrderKopecks),
                              ),
                              style: TextStyle(
                                  color: theme.colorScheme.onErrorContainer),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (checkout.error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(checkout.error!,
                        style: TextStyle(color: theme.colorScheme.error)),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Text(l10n.totalLabel, style: theme.textTheme.titleMedium),
                      const SizedBox(width: 8),
                      Text(
                        Money.format(cart.subtotalCents),
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: checkout.submitting ? null : _placeOrder,
                    icon: const Icon(Icons.check),
                    label: checkout.submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.placeOrderButton),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}