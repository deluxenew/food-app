import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/utils/money.dart';

void main() {
  group('Money.fromRubles', () {
    test('целые рубли', () {
      expect(Money.fromRubles('250'), 25000);
      expect(Money.fromRubles('0'), 0);
    });

    test('копейки из строк', () {
      expect(Money.fromRubles('250.00'), 25000);
      expect(Money.fromRubles('250.50'), 25050);
      expect(Money.fromRubles('250.5'), 25050);
      expect(Money.fromRubles('0.99'), 99);
      expect(Money.fromRubles('1000.01'), 100001);
    });

    test('запятая как разделитель', () {
      expect(Money.fromRubles('250,50'), 25050);
    });

    test('отрицательные суммы', () {
      expect(Money.fromRubles('-50.00'), -5000);
    });

    test('некорректные строки → FormatException', () {
      expect(() => Money.fromRubles('abc'), throwsFormatException);
      expect(() => Money.fromRubles(''), throwsFormatException);
      expect(() => Money.fromRubles('1.2.3'), throwsFormatException);
      expect(() => Money.fromRubles('1 000'), throwsFormatException);
    });

    test('нет float-погрешности на крупных суммах', () {
      expect(Money.fromRubles('1234567.89'), 123456789);
    });
  });

  group('Money.tryParse', () {
    test('null/пусто → null', () {
      expect(Money.tryParse(null), isNull);
      expect(Money.tryParse(''), isNull);
    });

    test('некорректно → null', () {
      expect(Money.tryParse('oops'), isNull);
    });

    test('корректно → копейки', () {
      expect(Money.tryParse('250.00'), 25000);
    });
  });

  group('Money.format', () {
    test('рубли с копейками и символом валюты', () {
      final formatted = Money.format(25000);
      expect(formatted, contains('250'));
      expect(formatted, contains('00'));
      expect(formatted, endsWith('₽'));
    });

    test('разделитель тысяч — пробел (ru-локаль)', () {
      final formatted = Money.format(123456700);
      // 1 234 567,00 — неразрывный пробел (U+00A0) в ru-локали intl.
      expect(formatted, matches(RegExp(r'1[\s\u00A0]234[\s\u00A0]567')));
    });

    test('отрицательные', () {
      expect(Money.format(-5050), startsWith('-'));
    });
  });
}