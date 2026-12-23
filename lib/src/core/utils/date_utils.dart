import 'package:intl/intl.dart';

final DateFormat _dateTimeFormat = DateFormat('dd.MM.yyyy HH:mm', 'ru');

/// ISO 8601 (UTC) → `"23.12.2026 14:06"` в локальной зоне.
/// Некорректная строка возвращается как есть (не роняем UI).
String formatDateTime(String? iso) {
  if (iso == null || iso.isEmpty) {
    return '';
  }
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) {
    return iso;
  }
  return _dateTimeFormat.format(parsed.toLocal());
}
