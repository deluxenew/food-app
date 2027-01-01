import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/money.dart';
import '../checkout_controller.dart';

/// Компактный блок промокода для checkout: поле ввода + «Применить»,
/// состояния idle/loading/error и карточка применённого кода со скидкой
/// и кнопкой удаления. Вся логика и запросы живут в [CheckoutController];
/// виджет только отображает [PromoState] и вызывает колбэки.
class PromoCodeField extends StatefulWidget {
  const PromoCodeField({
    super.key,
    required this.promo,
    required this.onApply,
    required this.onRemove,
    this.enabled = true,
  });

  final PromoState promo;

  /// Код введён и отправлен на проверку (trim уже выполнен).
  final ValueChanged<String> onApply;
  final VoidCallback onRemove;

  /// false во время оформления заказа — ввод и удаление блокируются.
  final bool enabled;

  @override
  State<PromoCodeField> createState() => _PromoCodeFieldState();
}

class _PromoCodeFieldState extends State<PromoCodeField> {
  final TextEditingController _codeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Кнопка «Применить» активна только при непустом поле — перерисовка
    // нужна на каждый ввод.
    _codeController.addListener(_handleTextChanged);
  }

  void _handleTextChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _codeController.removeListener(_handleTextChanged);
    _codeController.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _codeController.text.trim();
    if (!widget.enabled ||
        code.isEmpty ||
        widget.promo.status == PromoStatus.loading) {
      return;
    }
    widget.onApply(code);
  }

  void _remove() {
    _codeController.clear();
    widget.onRemove();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final promo = widget.promo;

    if (promo.isApplied) {
      return Container(
        key: const ValueKey<String>('promo-applied-tile'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.sell_outlined,
                size: 20, color: theme.colorScheme.onPrimaryContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.promoAppliedLine(
                  promo.appliedCode!,
                  Money.format(promo.discountKopecks),
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              key: const ValueKey<String>('promo-remove-button'),
              tooltip: l10n.promoRemoveButton,
              onPressed: widget.enabled ? _remove : null,
              icon: Icon(Icons.close,
                  size: 20, color: theme.colorScheme.onPrimaryContainer),
            ),
          ],
        ),
      );
    }

    final loading = promo.status == PromoStatus.loading;
    final canSubmit = widget.enabled &&
        !loading &&
        _codeController.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const ValueKey<String>('promo-code-input'),
                controller: _codeController,
                enabled: widget.enabled && !loading,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.characters,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: l10n.promoCodeLabel,
                  hintText: l10n.promoCodeHint,
                  prefixIcon: const Icon(Icons.confirmation_number_outlined),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 48,
              child: loading
                  ? const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
                    )
                  : FilledButton.tonal(
                      key: const ValueKey<String>('promo-apply-button'),
                      onPressed: canSubmit ? _submit : null,
                      child: Text(l10n.promoApplyButton),
                    ),
            ),
          ],
        ),
        if (promo.status == PromoStatus.error &&
            promo.errorMessage != null &&
            promo.errorMessage!.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            key: const ValueKey<String>('promo-error-text'),
            promo.errorMessage!,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.error),
          ),
        ],
      ],
    );
  }
}
