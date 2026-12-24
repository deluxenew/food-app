import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/error_view.dart';
import '../../domain/courier_task.dart';
import '../courier_controller.dart';

/// Русский лейбл статуса задания доставки (ARB-ключи по статусам backend).
String courierTaskStatusLabel(AppLocalizations l10n, CourierTaskStatus status) {
  switch (status) {
    case CourierTaskStatus.waiting:
      return l10n.courierStatusWaiting;
    case CourierTaskStatus.assigned:
      return l10n.courierStatusAssigned;
    case CourierTaskStatus.pickedUp:
      return l10n.courierStatusPickedUp;
    case CourierTaskStatus.delivering:
      return l10n.courierStatusDelivering;
    case CourierTaskStatus.delivered:
      return l10n.courierStatusDelivered;
    case CourierTaskStatus.cancelled:
      return l10n.courierStatusCancelled;
  }
}

/// Цвет статуса: свободное — нейтральный, активная цепочка — тёплая
/// палитра, терминалы — зелёный/красный (семейство заказа).
Color courierTaskStatusColor(CourierTaskStatus status) {
  switch (status) {
    case CourierTaskStatus.waiting:
      return const Color(0xFF78909C);
    case CourierTaskStatus.assigned:
      return const Color(0xFF1E88E5);
    case CourierTaskStatus.pickedUp:
      return const Color(0xFFFB8C00);
    case CourierTaskStatus.delivering:
      return const Color(0xFF00897B);
    case CourierTaskStatus.delivered:
      return const Color(0xFF2E7D32);
    case CourierTaskStatus.cancelled:
      return const Color(0xFFE53935);
  }
}

/// Чип статуса задания доставки.
class CourierTaskStatusChip extends StatelessWidget {
  const CourierTaskStatusChip({required this.status, super.key});

  final CourierTaskStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = courierTaskStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        courierTaskStatusLabel(l10n, status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }
}

/// Кабинет курьера (R1.1b): лента заданий (свои + свободные WAITING),
/// «Принять» и цепочка статусов ASSIGNED → PICKED_UP → DELIVERING →
/// DELIVERED, блок заработка. Зеркало web `/courier`.
class CourierScreen extends ConsumerStatefulWidget {
  const CourierScreen({super.key});

  @override
  ConsumerState<CourierScreen> createState() => _CourierScreenState();
}

class _CourierScreenState extends ConsumerState<CourierScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() => ref.read(courierControllerProvider.notifier).load();

  Future<void> _accept(CourierTask task) =>
      ref.read(courierControllerProvider.notifier).accept(task);

  Future<void> _advance(CourierTask task) =>
      ref.read(courierControllerProvider.notifier).advance(task);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(courierControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.courierCabinetTitle),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: state.loading ? null : _load,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _buildBody(l10n, state),
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n, CourierState state) {
    if (state.loading && state.tasks.isEmpty && state.error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null && state.tasks.isEmpty) {
      return ErrorView(message: state.error!, onRetry: _load);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        if (state.error != null) ...<Widget>[
          _ErrorBanner(message: state.error!),
          const SizedBox(height: 12),
        ],
        if (state.tasks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Text(
              l10n.courierEmptyFeed,
              textAlign: TextAlign.center,
              semanticsLabel: l10n.courierEmptyFeed,
            ),
          )
        else
          for (final task in state.tasks) ...<Widget>[
            _CourierTaskCard(
              task: task,
              onAccept: _accept,
              onAdvance: _advance,
            ),
            const SizedBox(height: 12),
          ],
        const SizedBox(height: 12),
        _EarningsCard(earnings: state.earnings),
      ],
    );
  }
}

/// Баннер ошибки поверх непустой ленты (мутация не удалась).
class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: TextStyle(color: theme.colorScheme.error),
      ),
    );
  }
}

/// Карточка задания: статус, адрес, суммы, клиент и действие цепочки.
class _CourierTaskCard extends StatelessWidget {
  const _CourierTaskCard({
    required this.task,
    required this.onAccept,
    required this.onAdvance,
  });

  final CourierTask task;
  final Future<void> Function(CourierTask) onAccept;
  final Future<void> Function(CourierTask) onAdvance;

  String _advanceLabel(AppLocalizations l10n) {
    switch (task.status) {
      case CourierTaskStatus.assigned:
        return l10n.courierPickUpButton;
      case CourierTaskStatus.pickedUp:
        return l10n.courierOnWayButton;
      case CourierTaskStatus.delivering:
        return l10n.courierDeliveredButton;
      default:
        return courierTaskStatusLabel(l10n, task.status);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final next = task.status.nextStatus();
    final hasCustomer =
        task.customerName != null && task.customerName!.isNotEmpty;
    final hasPhone =
        task.customerPhone != null && task.customerPhone!.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CourierTaskStatusChip(status: task.status),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    task.addressText ?? l10n.courierNoAddress,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.courierTaskMoneyLine(
                Money.format(task.amountCents),
                Money.format(task.tariffCents),
              ),
              style: theme.textTheme.bodySmall,
            ),
            if (hasCustomer) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                l10n.courierCustomerLine(task.customerName!),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (hasPhone) ...<Widget>[
              const SizedBox(height: 2),
              Text(task.customerPhone!, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                if (task.status == CourierTaskStatus.waiting)
                  FilledButton(
                    onPressed: () => onAccept(task),
                    child: Text(l10n.courierAcceptButton),
                  )
                else if (next != null)
                  FilledButton.tonal(
                    onPressed: () => onAdvance(task),
                    child: Text(_advanceLabel(l10n)),
                  ),
                const Spacer(),
                Text(
                  formatDateTime(task.createdAt),
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Блок заработка за период (GET /courier/earnings, по умолчанию 30 дней).
class _EarningsCard extends StatelessWidget {
  const _EarningsCard({required this.earnings});

  final CourierEarnings? earnings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final data = earnings;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(l10n.courierEarningsTitle, style: theme.textTheme.titleMedium),
            if (data != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                l10n.courierEarningsLine(
                  data.deliveriesCount,
                  Money.format(data.totalTariffCents),
                  Money.format(data.totalTipsCents),
                ),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.courierEarningsTotalLine(Money.format(data.totalCents)),
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.courierEarningsPeriodLine(
                  formatDate(data.periodFrom),
                  formatDate(data.periodTo),
                ),
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.outline),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
