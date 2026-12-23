import 'package:intl/intl.dart';

/// Деньги: домен приложения — копейки (`int`, никогда float).
///
/// Публичный API backend отдаёт суммы строками рублей (`"250.00"`);
/// admin-CRUD и настройки тенанта — копейки числом. Строгий парсинг
/// через разбивание строки (без float-умножения), чтобы исключить
/// погрешности вида 250.00 * 100 = 25000.000000000004.
class Money {
  const Money._();

  /// `"250.00"` → 25000; `"250,5"` → 25050; запятая и пробел-разделитель
  /// внутри числа не поддерживаются (контракт backend их не даёт).
  /// Некорректная строка → [FormatException].
  static int fromRubles(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    if (!RegExp(r'^-?\d+(?:\.\d+)?$').hasMatch(normalized)) {
      throw FormatException('Некорректная сумма: "$value"');
    }
    final negative = normalized.startsWith('-');
    final unsigned = normalized.replaceFirst('-', '');
    final parts = unsigned.split('.');
    final rubles = int.parse(parts[0]);
    final fraction = parts.length > 1 ? parts[1] : '';
    final hundredths = int.parse(fraction.padRight(2, '0').substring(0, 2));
    final cents = rubles * 100 + hundredths;
    return negative ? -cents : cents;
  }

  /// Мягкий парсинг: null/пусто → null; некорректно → null.
  static int? tryParse(String? value) {
    if (value == null || value.isEmpty) {
      return null;
    }
    try {
      return fromRubles(value);
    } on FormatException {
      return null;
    }
  }

  static final NumberFormat _ruFormat = NumberFormat('#,##0.00', 'ru_RU');

  /// 25000 → `"250,00 ₽"`; 123456700 → `"1 234 567,00 ₽"`.
  static String format(int cents) {
    final sign = cents < 0 ? '-' : '';
    return '$sign${_ruFormat.format(cents.abs() / 100)} ₽';
  }
}
