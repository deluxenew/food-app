import 'package:intl/intl.dart';

final DateFormat _dateTimeFormat = DateFormat('dd.MM.yyyy HH:mm', 'ru');

/// ISO-дата (`YYYY-MM-DD` из query/периода backend) → `"25.11.2026"`.
/// Зону не сдвигаем: backend отдаёт UTC-даты, сдвиг сместил бы границу дня.
String formatDate(String? iso) {
  if (iso == null || iso.isEmpty) {
    return '';
  }
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(iso);
  if (match != null) {
    return '${match[3]}.${match[2]}.${match[1]}';
  }
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) {
    return iso;
  }
  return _dateTimeFormat.format(parsed.toLocal());
}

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
