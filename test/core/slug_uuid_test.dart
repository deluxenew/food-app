import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/utils/slug.dart';
import 'package:food_app/src/core/utils/uuid.dart';

void main() {
  group('slugify', () {
    test('латиница и цифры проходят как есть', () {
      expect(slugify('demo-shawarma'), 'demo-shawarma');
      expect(slugify('Shawarma 1'), 'shawarma-1');
    });

    test('кириллица транслитерируется', () {
      expect(slugify('Шаурма'), 'shaurma');
      expect(slugify('Шаурма №1'), 'shaurma-1');
      expect(slugify('Шимшир'), 'shimshir');
    });

    test('спецсимволы → дефисы, сворачиваются', () {
      expect(slugify('a   b!!c'), 'a-b-c');
      expect(slugify('--a--'), 'a');
    });

    test('пустой результат → tenant', () {
      expect(slugify(''), 'tenant');
      expect(slugify('!!!'), 'tenant');
    });
  });

  group('uuidV4', () {
    test('формат UUID v4', () {
      expect(uuidV4(), matches(RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      )));
    });

    test('уникальность', () {
      final ids = <String>{for (var i = 0; i < 100; i++) uuidV4()};
      expect(ids.length, 100);
    });
  });
}