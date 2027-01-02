import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/status_chip.dart';
import '../../../tenant/presentation/tenant_controller.dart';
import '../../domain/order.dart';
import '../order_track_controller.dart';

/// Трекинг заказа: гость (?token=) или авторизованный клиент.
/// Обновление, отмена (активные статусы), оценка выполненных.
class OrderTrackScreen extends ConsumerStatefulWidget {
  const OrderTrackScreen({
    required this.orderId,
    required this.tenantSlug,
    this.guestToken,
    super.key,
  });

  final String orderId;
  final String? tenantSlug;
  final String? guestToken;

  @override
  ConsumerState<OrderTrackScreen> createState() => _OrderTrackScreenState();
}

class _OrderTrackScreenState extends ConsumerState<OrderTrackScreen> {
  late final OrderTrackArgs _args;

  @override
  void initState() {
    super.initState();
    _args = OrderTrackArgs(
      orderId: widget.orderId,
      tenantSlug: widget.tenantSlug ??
          ref.read(tenantControllerProvider).tenant?.slug ??
          '',
      guestToken: widget.guestToken,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final track = ref.watch(orderTrackControllerProvider(_args));
    final order = track.order;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          order != null ? l10n.orderTrackTitle(order.number) : l10n.orderTrackTitle(0),
        ),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: l10n.orderRefreshButton,
            onPressed: () => ref.read(orderTrackControllerProvider(_args).notifier)
                .load(),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (track.loading && order == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (order == null) {
            return ErrorCentered(
              message: track.error ?? l10n.ordersLoadError,
              onRetry: () =>
                  ref.read(orderTrackControllerProvider(_args).notifier).load(),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Row(
                children: <Widget>[
                  OrderStatusChip(status: order.status),
                  const Spacer(),
                  Text(formatDateTime(order.createdAt),
                      style: theme.textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 16),
              Text(l10n.orderItemsTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: <Widget>[
                      for (final item in order.items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: <Widget>[
                              Text('${item.quantity} ×',
                                  style: theme.textTheme.bodyMedium),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(item.name,
                                        style: theme.textTheme.bodyMedium),
                                    if (item.note != null &&
                                        item.note!.isNotEmpty)
                                      Text(item.note!,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                  fontStyle: FontStyle.italic)),
                                  ],
                                ),
                              ),
                              Text(Money.format(item.lineTotalCents),
                                  style: theme.textTheme.bodyMedium),
                            ],
                          ),
                        ),
                      const Divider(),
                      _totalRow(theme, l10n.subtotalLabel, order.subtotalCents),
                      if (order.discountCents > 0)
                        _totalRow(theme, l10n.discountLabel, -order.discountCents),
                      if (order.deliveryFeeCents > 0)
                        _totalRow(theme, l10n.deliveryFeeLabel, order.deliveryFeeCents),
                      const SizedBox(height: 4),
                      _totalRow(theme, l10n.totalLabel, order.totalCents,
                          bold: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (order.customerName != null || order.customerPhone != null)
                Text(
                  [
                    if (order.customerName != null) order.customerName!,
                    if (order.customerPhone != null) order.customerPhone!,
                  ].join(' · '),
                  style: theme.textTheme.bodySmall,
                ),
              if (order.deliveryAddress != null)
                Text(order.deliveryAddress!, style: theme.textTheme.bodySmall),
              if (order.note != null && order.note!.isNotEmpty)
                Text(order.note!,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(fontStyle: FontStyle.italic)),
              // T07: предзаказ / QR-стол / промокод — показываем, если есть.
              if (order.scheduledAt != null && order.scheduledAt!.isNotEmpty)
                Text(
                  '${l10n.orderScheduledAtLabel}: ${formatDateTime(order.scheduledAt)}',
                  style: theme.textTheme.bodySmall,
                ),
              if (order.tableLabel != null && order.tableLabel!.isNotEmpty)
                Text(
                  '${l10n.orderTableLabelLabel}: ${order.tableLabel}',
                  style: theme.textTheme.bodySmall,
                ),
              if (order.promoCode != null && order.promoCode!.isNotEmpty)
                Text(
                  '${l10n.promoCodeLabel}: ${order.promoCode}',
                  style: theme.textTheme.bodySmall,
                ),
              const SizedBox(height: 16),
              if (order.status.cancellableByCustomer)
                OutlinedButton.icon(
                  onPressed: () => _showCancelDialog(),
                  icon: const Icon(Icons.cancel_outlined),
                  label: Text(l10n.orderCancelTitle),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                ),
              if (order.status == OrderStatus.completed && !track.rated) ...<Widget>[
                const SizedBox(height: 16),
                _RatingCard(
                  onSubmit: (stars, text) =>
                      ref.read(orderTrackControllerProvider(_args).notifier)
                          .rate(stars, text: text),
                ),
              ],
              if (track.rated) ...<Widget>[
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Icon(Icons.star, color: Colors.amber.shade700, size: 20),
                    const SizedBox(width: 8),
                    Text(l10n.ratingThanks, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _totalRow(
    ThemeData theme,
    String label,
    int cents, {
    bool bold = false,
  }) {
    final style = bold
        ? theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          Text(label, style: style),
          const Spacer(),
          Text(Money.format(cents), style: style),
        ],
      ),
    );
  }

  Future<void> _showCancelDialog() async {
    final l10n = AppLocalizations.of(context);
    final reasonController = TextEditingController();
    var reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.orderCancelTitle),
        content: TextField(
          controller: reasonController,
          maxLength: 200,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: l10n.cancelReasonLabel,
            hintText: l10n.cancelReasonHint,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancelButton),
          ),
          FilledButton(
            onPressed: () {
              final trimmed = reasonController.text.trim();
              if (trimmed.isEmpty || trimmed.length > 200) {
                return;
              }
              reason = trimmed;
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(l10n.confirmButton),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (confirmed != true || !mounted) {
      return;
    }
    final result = await ref
        .read(orderTrackControllerProvider(_args).notifier)
        .cancel(reason);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? l10n.orderCancelledMessage
              : result.message ?? l10n.orderCancelUnavailable,
        ),
      ),
    );
  }
}

/// Загрузка ошибки по центру с кнопкой «Повторить».
class ErrorCentered extends StatelessWidget {
  const ErrorCentered({required this.message, this.onRetry, super.key});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.error_outline,
                size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...<Widget>[
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: onRetry, child: Text(l10n.retryButton)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Отзыв о выполненном заказе: 1–5 звёзд + необязательный текст.
/// Отправка идёт через `POST /tenant/reviews` (контроллер трекинга).
class _RatingCard extends StatefulWidget {
  const _RatingCard({required this.onSubmit});

  final Future<bool> Function(int stars, String? text) onSubmit;

  @override
  State<_RatingCard> createState() => _RatingCardState();
}

class _RatingCardState extends State<_RatingCard> {
  static const int _maxTextLength = 1000;

  int _stars = 5;
  bool _busy = false;
  final _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.rateOrderTitle, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    onPressed: _busy ? null : () => setState(() => _stars = star),
                    icon: Icon(
                      star <= _stars ? Icons.star : Icons.star_border,
                      color: Colors.amber.shade700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _textController,
              enabled: !_busy,
              maxLength: _maxTextLength,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: l10n.reviewTextLabel,
                hintText: l10n.reviewTextHint,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        final text = _textController.text.trim();
                        await widget.onSubmit(_stars, text.isEmpty ? null : text);
                        if (mounted) {
                          setState(() => _busy = false);
                        }
                      },
                child: Text(l10n.rateSubmitButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}