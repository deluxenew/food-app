import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/error_view.dart';
import '../../../../widgets/status_chip.dart';
import '../../../tenant/presentation/tenant_controller.dart';
import '../../domain/order.dart';
import '../staff_orders_controller.dart';

/// Очередь заказов точки (персонал): фильтр по статусу, пагинация,
/// переходы статуса с optimistic-lock (version), 409 → «обновите список».
class StaffOrdersScreen extends ConsumerStatefulWidget {
  const StaffOrdersScreen({super.key});

  @override
  ConsumerState<StaffOrdersScreen> createState() => _StaffOrdersScreenState();
}

class _StaffOrdersScreenState extends ConsumerState<StaffOrdersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(1));
  }

  String get _tenantSlug =>
      ref.read(tenantControllerProvider).tenant?.slug ?? '';

  void _load(int page) {
    ref.read(staffOrdersControllerProvider.notifier).load(_tenantSlug, page: page);
  }

  Future<void> _setStatusFilter(OrderStatus? status) async {
    await ref
        .read(staffOrdersControllerProvider.notifier)
        .setStatusFilter(_tenantSlug, status);
  }

  Future<void> _advance(Order order) async {
    final ok = await ref.read(staffOrdersControllerProvider.notifier).advance(_tenantSlug, order);
    if (!ok && mounted) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.versionConflictMessage)));
    }
  }

  Future<void> _cancel(Order order) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.cancelOrderButton),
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
    if (confirmed != true || !mounted) {
      return;
    }
    final ok = await ref.read(staffOrdersControllerProvider.notifier).cancel(_tenantSlug, order);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.versionConflictMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final staff = ref.watch(staffOrdersControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.staffOrdersTitle),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: staff.loading ? null : () => _load(staff.page),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: <Widget>[
                FilterChip(
                  label: Text(l10n.statusFilterAll),
                  selected: staff.statusFilter == null,
                  onSelected: (_) => _setStatusFilter(null),
                ),
                for (final status in OrderStatus.values)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: FilterChip(
                      label: Text(orderStatusLabel(l10n, status)),
                      selected: staff.statusFilter == status,
                      onSelected: (_) => _setStatusFilter(status),
                    ),
                  ),
              ],
            ),
          ),
          if (staff.versionConflict)
            Material(
              color: theme.colorScheme.errorContainer,
              child: ListTile(
                dense: true,
                leading: Icon(Icons.warning_amber,
                    color: theme.colorScheme.onErrorContainer),
                title: Text(l10n.versionConflictMessage,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer)),
                trailing: TextButton(
                  onPressed: () {
                    ref.read(staffOrdersControllerProvider.notifier).clearConflict();
                    _load(staff.page);
                  },
                  child: Text(l10n.retryButton),
                ),
              ),
            ),
          if (staff.error != null)
            Padding(padding: const EdgeInsets.all(12), child: ErrorView(message: staff.error!, onRetry: () => _load(staff.page))),
          Expanded(
            child: staff.loading && staff.orders.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : staff.orders.isEmpty
                    ? Center(child: Text(l10n.staffOrdersEmpty))
                    : RefreshIndicator(
                        onRefresh: () async => _load(staff.page),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: staff.orders.length,
                          itemBuilder: (context, index) {
                            final order = staff.orders[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Text(l10n.orderTrackTitle(order.number),
                                            style: theme.textTheme.titleSmall),
                                        const SizedBox(width: 8),
                                        OrderStatusChip(status: order.status, compact: true),
                                        const Spacer(),
                                        Text(formatDateTime(order.createdAt),
                                            style: theme.textTheme.bodySmall),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      order.items
                                          .map((item) => '${item.quantity} × ${item.name}')
                                          .join(', '),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                    if (order.customerName != null ||
                                        order.customerPhone != null)
                                      Text(
                                        [
                                          if (order.customerName != null) order.customerName!,
                                          if (order.customerPhone != null) order.customerPhone!,
                                        ].join(' · '),
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    if (order.deliveryAddress != null)
                                      Text(order.deliveryAddress!,
                                          style: theme.textTheme.bodySmall),
                                    if (order.note != null && order.note!.isNotEmpty)
                                      Text(order.note!,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(fontStyle: FontStyle.italic)),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: <Widget>[
                                        Text(Money.format(order.totalCents),
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(fontWeight: FontWeight.w700)),
                                        const Spacer(),
                                        if (order.status.isActive)
                                          FilledButton.tonal(
                                            onPressed: () => _advance(order),
                                            child: Text(l10n.nextStatusButton),
                                          ),
                                        if (order.status.isActive) ...<Widget>[
                                          const SizedBox(width: 8),
                                          OutlinedButton(
                                            onPressed: () => _cancel(order),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: theme.colorScheme.error,
                                            ),
                                            child: Text(l10n.cancelOrderButton),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: <Widget>[
                  Text(l10n.pageIndicator(staff.page, staff.totalPages),
                      style: theme.textTheme.bodySmall),
                  const Spacer(),
                  TextButton(
                    onPressed: staff.page > 1 && !staff.loading
                        ? () => _load(staff.page - 1)
                        : null,
                    child: Text(l10n.prevPageButton),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: staff.page < staff.totalPages && !staff.loading
                        ? () => _load(staff.page + 1)
                        : null,
                    child: Text(l10n.nextPageButton),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}