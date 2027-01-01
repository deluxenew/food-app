import 'package:intl/intl.dart';

final DateFormat _dateTimeFormat = DateFormat('dd.MM.yyyy HH:mm', 'ru');
final DateFormat _timeFormat = DateFormat('HH:mm', 'ru');
final DateFormat _dayTimeFormat = DateFormat('dd.MM HH:mm', 'ru');

/// Метка времени для выбора слота предзаказа: сегодня → `"18:30"`,
/// другой день → `"03.01 18:30"` (локальная зона).
String formatScheduleLabel(DateTime value) {
  final local = value.toLocal();
  final now = DateTime.now();
  final sameDay = local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  return sameDay ? _timeFormat.format(local) : _dayTimeFormat.format(local);
}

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
