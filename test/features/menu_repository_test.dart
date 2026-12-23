import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/menu/data/menu_repository.dart';

import '../fakes/fake_http_adapter.dart';

ApiClient _api(FakeHttpClientAdapter adapter) {
  final api = ApiClient(
    session: SessionStore(MemorySecureStore()),
    tenant: TenantContext()..slug = 'demo-shaurma',
  );
  api.dio.httpClientAdapter = adapter;
  return api;
}

const Map<String, dynamic> _categoryShawarma = <String, dynamic>{
  'id': 'cat-1',
  'name': 'Шаурма',
  'slug': 'shawarma',
  'sortOrder': 1,
  'products': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'p1',
      'name': 'Шаурма классическая',
      'slug': 'classic',
      'description': 'Курица, овощи, соус',
      'price': '250.00',
      'oldPrice': '300.00',
      'preparationTimeMin': 10,
      'weightGrams': 400,
      'calories': 700,
      'tags': <String>['хит'],
      'modifiers': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'mod-1',
          'name': 'Размер',
          'isRequired': true,
          'maxSelect': 1,
          'options': <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'opt-1',
              'name': 'Стандарт',
              'priceDelta': '0.00',
              'isDefault': true,
            },
            <String, dynamic>{
              'id': 'opt-2',
              'name': 'Большой',
              'priceDelta': '50.00',
              'isDefault': false,
            },
          ],
        },
      ],
    },
  ],
};

const Map<String, dynamic> _categoryDrinks = <String, dynamic>{
  'id': 'cat-2',
  'name': 'Напитки',
  'slug': 'drinks',
  'sortOrder': 2,
  'products': <Map<String, dynamic>>[
    <String, dynamic>{
      'id': 'p3',
      'name': 'Кола',
      'slug': 'cola',
      'price': '100.00',
      'preparationTimeMin': 2,
    },
  ],
};

void main() {
  group('MenuRepository.fetchMenu', () {
    test('GET /menu с tenant-заголовком, категории сортируются по sortOrder', () async {
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': <Map<String, dynamic>>[_categoryDrinks, _categoryShawarma],
            },
          ));
      final categories = await MenuRepository(_api(adapter)).fetchMenu();

      expect(categories.map((category) => category.name),
          <String>['Шаурма', 'Напитки']);
      expect(adapter.requests.single.method, 'GET');
      expect(adapter.requests.single.uri.path, '/api/v1/menu');
      expect(adapter.requests.single.headers['X-Tenant-Slug'], 'demo-shaurma');
    });

    test('товар: рубли-строки → копейки, модификаторы, теги', () async {
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': <Map<String, dynamic>>[_categoryShawarma],
            },
          ));
      final categories = await MenuRepository(_api(adapter)).fetchMenu();
      final product = categories.single.products.single;

      expect(product.priceCents, 25000);
      expect(product.oldPriceCents, 30000);
      expect(product.categoryId, 'cat-1');
      expect(product.tags, <String>['хит']);
      expect(product.weightGrams, 400);

      final group = product.modifierGroups.single;
      expect(group.isRequired, isTrue);
      expect(group.allowsMultiple, isFalse);
      expect(group.options.map((option) => option.priceDeltaCents),
          <int>[0, 5000]);
      expect(group.options[1].isDefault, isFalse);
      // Цена с модификатором «Большой»: 250.00 + 50.00 = 300.00.
      expect(product.unitPriceWith(group.options.where((option) => !option.isDefault)),
          30000);
    });

    test('битый data → пустой список категорий', () async {
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{'data': 'oops'},
          ));
      expect(await MenuRepository(_api(adapter)).fetchMenu(), isEmpty);
    });

    test('товар без цены → 0 копеек (защитный фоллбэк)', () async {
      final adapter = FakeHttpClientAdapter((options) => FakeResponse(
            statusCode: 200,
            body: <String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'cat-x',
                  'name': 'X',
                  'products': <Map<String, dynamic>>[
                    <String, dynamic>{'id': 'p-x', 'name': 'Без цены'},
                  ],
                },
              ],
            },
          ));
      final product =
          (await MenuRepository(_api(adapter)).fetchMenu()).single.products.single;
      expect(product.priceCents, 0);
      expect(product.modifierGroups, isEmpty);
    });
  });
}