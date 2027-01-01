import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../domain/address_suggestion.dart';

/// Поле адреса доставки с геоподсказками (backend `GET /geo/autocomplete`).
///
/// Дебаунс 350 мс: запрос уходит после паузы ввода; ответ устаревших
/// запросов отбрасывается по номеру последовательности. Сбой/пустой ответ —
/// подсказок просто нет, адрес можно ввести вручную. Выбор подсказки
/// заполняет текст + координаты ([onSelected]); ручной ввод координаты сбрасывает.
class AddressAutocompleteField extends ConsumerStatefulWidget {
  const AddressAutocompleteField({
    required this.controller,
    required this.onChanged,
    required this.onSelected,
    this.enabled = true,
    this.label,
    this.hintText,
    super.key,
  });

  final TextEditingController controller;

  /// Ручной ввод текста (координаты сбрасываются контроллером checkout).
  final ValueChanged<String> onChanged;

  /// Выбор подсказки: текст + координаты.
  final ValueChanged<AddressSuggestion> onSelected;

  final bool enabled;
  final String? label;
  final String? hintText;

  @override
  ConsumerState<AddressAutocompleteField> createState() =>
      _AddressAutocompleteFieldState();
}

class _AddressAutocompleteFieldState
    extends ConsumerState<AddressAutocompleteField> {
  static const Duration _debounce = Duration(milliseconds: 350);
  static const int _minQueryLength = 2;

  Timer? _debounceTimer;
  int _requestSeq = 0;
  List<AddressSuggestion> _suggestions = const <AddressSuggestion>[];
  bool _loading = false;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onChanged(String text) {
    widget.onChanged(text);
    _debounceTimer?.cancel();
    final query = text.trim();
    if (query.length < _minQueryLength) {
      setState(() {
        _suggestions = const <AddressSuggestion>[];
        _loading = false;
      });
      return;
    }
    _debounceTimer = Timer(_debounce, () => _fetch(query));
  }

  Future<void> _fetch(String query) async {
    final seq = ++_requestSeq;
    setState(() => _loading = true);
    try {
      final suggestions =
          await ref.read(ordersRepositoryProvider).autocompleteAddress(query: query);
      if (!mounted || seq != _requestSeq) {
        return;
      }
      setState(() {
        _suggestions = suggestions;
        _loading = false;
      });
    } catch (_) {
      // Подсказки не критичны: сбой сети/Photon не роняет checkout.
      if (!mounted || seq != _requestSeq) {
        return;
      }
      setState(() {
        _suggestions = const <AddressSuggestion>[];
        _loading = false;
      });
    }
  }

  void _select(AddressSuggestion suggestion) {
    _debounceTimer?.cancel();
    setState(() => _suggestions = const <AddressSuggestion>[]);
    widget.controller.text = suggestion.label;
    widget.onSelected(suggestion);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: widget.controller,
          enabled: widget.enabled,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hintText,
            prefixIcon: const Icon(Icons.location_on_outlined),
          ),
          onChanged: _onChanged,
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        if (_suggestions.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (final suggestion in _suggestions)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.place_outlined, size: 20),
                    title: Text(
                      suggestion.label,
                      style: theme.textTheme.bodyMedium,
                    ),
                    onTap: widget.enabled ? () => _select(suggestion) : null,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}