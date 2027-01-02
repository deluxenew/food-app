import 'package:intl/intl.dart';

/// Деньги: домен приложения — копейки (`int`, никогда float).
///
/// Публичный API backend отдаёт суммы строками рублей (`"250.00"`);
/// admin-CRUD и настройки тенанта — копейки числом. Строгий парсинг
/// через разбивание строки (без float-умножения), чтобы исключить
/// погрешности вида 250.00 * 100 = 25000.000000000004.
class Money {
  const Money._();

  /// `"250.00"` → 25000; `"250,5"` → 25050 (запятая нормализуется в точку —
  /// UX-ввод; контракт backend даёт только точку). Пробел-разделитель внутри
  /// числа не поддерживается.
  /// Более двух знаков дроби → [FormatException] (НЕ молчаливое обрезание:
  /// «250.005» — опечатка, а не округление денег).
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
    if (fraction.length > 2) {
      throw FormatException('Сумма "$value" имеет более двух знаков дроби');
    }
    final hundredths = int.parse(fraction.padRight(2, '0'));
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

  /// Группировка тысяч — только для целой рублёвой части (intl, ru-локаль).
  static final NumberFormat _ruGroup = NumberFormat('#,##0', 'ru_RU');

  /// 25000 → `"250,00 ₽"`; 123456700 → `"1 234 567,00 ₽"`; -5050 → `"-50,50 ₽"`.
  /// Целочисленная арифметика без float-деления `cents/100`: рубли = `abs ~/ 100`,
  /// копейки = `abs % 100` с padLeft(2, '0'); знак — отдельным префиксом.
  static String format(int cents) {
    final sign = cents < 0 ? '-' : '';
    final abs = cents.abs();
    final rubles = _ruGroup.format(abs ~/ 100);
    final kopecks = (abs % 100).toString().padLeft(2, '0');
    return '$sign$rubles,$kopecks ₽';
  }
}
