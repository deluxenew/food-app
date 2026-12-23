import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money.dart';

/// «Мои заказы» — локальный список оформленных заказов устройства
/// (публичного endpoint списка заказов клиента backend не имеет).
class MyOrdersScreen extends ConsumerWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final savedOrders = ref.watch(savedOrdersStoreProvider).list();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myOrdersTitle)),
      body: savedOrders.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.receipt_long_outlined,
                      size: 56, color: theme.colorScheme.outline),
                  const SizedBox(height: 12),
                  Text(l10n.myOrdersEmpty, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(l10n.myOrdersEmptyHint, style: theme.textTheme.bodySmall),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                for (final saved in savedOrders)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      title: Text(l10n.orderTrackTitle(saved.number)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(formatDateTime(saved.createdAt),
                              style: theme.textTheme.bodySmall),
                          Text(saved.tenantSlug, style: theme.textTheme.bodySmall),
                        ],
                      ),
                      trailing: Text(
                        Money.format(saved.totalCents),
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      onTap: () {
                        final token = saved.guestToken;
                        final query = <String, String>{'tenant': saved.tenantSlug};
                        if (token != null && token.isNotEmpty) {
                          query['token'] = token;
                        }
                        // push (не go): список заказов остаётся в стеке,
                        // «назад» возвращает к нему.
                        context.push(
                          '/track/${saved.id}'
                          '?${query.entries.map((e) => '${e.key}=${e.value}').join('&')}',
                        );
                      },
                    ),
                  ),
                Text(l10n.myOrdersSavedHint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall),
              ],
            ),
    );
  }
}