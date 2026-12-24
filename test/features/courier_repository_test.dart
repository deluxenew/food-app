import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/delivery/data/courier_repository.dart';
import 'package:food_app/src/features/delivery/domain/courier_task.dart';

import '../fakes/fake_http_adapter.dart';

/// Кабинет курьера: лента, деталь с историей, accept, цепочка статусов,
/// заработок. Контракт — backend delivery.controller (R1.1a/R1.1b).

CourierRepository _repo(FakeHttpClientAdapter adapter) {
  final api = ApiClient(
    session: SessionStore(MemorySecureStore()),
    tenant: TenantContext()..slug = 'demo-shaurma',
  );
  api.dio.httpClientAdapter = adapter;
  return CourierRepository(api);
}

Map<String, dynamic> _taskJson({String status = 'WAITING'}) => <String, dynamic>{
      'deliveryId': 'd1',
      'id': 'd1',
      'orderId': 'o1',
      'status': status,
      'courierId': null,
      'courierName': null,
      'customerName': 'Иван',
      'customerPhone': '+7 900 000-00-00',
      'fee': '200.00',
      'tariff': '200.00',
      'amount': '750.00',
      'deliveryAddress': <String, dynamic>{'text': 'ул. Ленина, 1'},
      'deliveryAddressText': 'ул. Ленина, 1',
      'lat': 55.75,
      'lon': 37.62,
      'createdAt': '2026-12-24T10:00:00.000Z',
    };

void main() {
  group('CourierTaskStatus: цепочка статусов', () {
    test('WAITING → null (принимается через accept); assigned→picked_up→delivering→delivered', () {
      expect(CourierTaskStatus.waiting.nextStatus(), isNull);
      expect(CourierTaskStatus.assigned.nextStatus(), CourierTaskStatus.pickedUp);
      expect(CourierTaskStatus.pickedUp.nextStatus(), CourierTaskStatus.delivering);
      expect(CourierTaskStatus.delivering.nextStatus(), CourierTaskStatus.delivered);
      expect(CourierTaskStatus.delivered.nextStatus(), isNull);
      expect(CourierTaskStatus.cancelled.nextStatus(), isNull);
    });

    test('fromApi: неизвестное значение → waiting (не роняем UI)', () {
      expect(CourierTaskStatus.fromApi('PICKED_UP'), CourierTaskStatus.pickedUp);
      expect(CourierTaskStatus.fromApi('WHATEVER'), CourierTaskStatus.waiting);
      expect(CourierTaskStatus.fromApi(null), CourierTaskStatus.waiting);
    });
  });

  test('listTasks: GET /courier/delivery, конверт {data:[…]} → домен', () async {
    final adapter = FakeHttpClientAdapter((options) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{
            'data': <Map<String, dynamic>>[_taskJson(), _taskJson(status: 'DELIVERED')],
          },
        ));

    final tasks = await _repo(adapter).listTasks();

    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.uri.path, endsWith('/courier/delivery'));
    expect(adapter.requests.single.headers['X-Tenant-Slug'], 'demo-shaurma');
    expect(tasks.length, 2);
    final waiting = tasks.first;
    expect(waiting.deliveryId, 'd1');
    expect(waiting.orderId, 'o1');
    expect(waiting.status, CourierTaskStatus.waiting);
    expect(waiting.customerName, 'Иван');
    expect(waiting.customerPhone, '+7 900 000-00-00');
    expect(waiting.addressText, 'ул. Ленина, 1');
    expect(waiting.lat, 55.75);
    expect(waiting.lon, 37.62);
    expect(waiting.amountCents, 75000);
    expect(waiting.tariffCents, 20000);
    expect(waiting.history, isEmpty);
    expect(tasks.last.status, CourierTaskStatus.delivered);
  });

  test('тариф: фоллбэк на fee, если tariff отсутствует (как web-маппер)', () async {
    final json = _taskJson()..remove('tariff');
    final adapter = FakeHttpClientAdapter((options) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': <Map<String, dynamic>>[json]},
        ));

    final tasks = await _repo(adapter).listTasks();

    expect(tasks.single.tariffCents, 20000);
  });

  test('detail: GET /courier/delivery/:id, история статусов парсится', () async {
    final adapter = FakeHttpClientAdapter((options) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{
            'data': <String, dynamic>{
              ..._taskJson(status: 'PICKED_UP'),
              'history': <Map<String, dynamic>>[
                <String, dynamic>{'status': 'WAITING', 'at': '2026-12-24T10:00:00.000Z'},
                <String, dynamic>{'status': 'ASSIGNED', 'at': '2026-12-24T10:05:00.000Z'},
                <String, dynamic>{'status': 'PICKED_UP', 'at': '2026-12-24T10:20:00.000Z'},
              ],
            },
          },
        ));

    final task = await _repo(adapter).detail('d1');

    expect(adapter.requests.single.method, 'GET');
    expect(adapter.requests.single.uri.path, endsWith('/courier/delivery/d1'));
    expect(task.status, CourierTaskStatus.pickedUp);
    expect(task.history.length, 3);
    expect(task.history.first.status, CourierTaskStatus.waiting);
    expect(task.history.first.at, '2026-12-24T10:00:00.000Z');
    expect(task.history.last.status, CourierTaskStatus.pickedUp);
  });

  test('accept: POST /courier/delivery/:id/accept', () async {
    final adapter = FakeHttpClientAdapter((options) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': _taskJson(status: 'ASSIGNED')},
        ));

    final task = await _repo(adapter).accept('d1');

    expect(adapter.requests.single.method, 'POST');
    expect(adapter.requests.single.uri.path, endsWith('/courier/delivery/d1/accept'));
    expect(task.status, CourierTaskStatus.assigned);
  });

  test('updateStatus: PATCH /tenant/delivery/:id/status {status}', () async {
    final adapter = FakeHttpClientAdapter((options) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{'data': _taskJson(status: 'PICKED_UP')},
        ));

    await _repo(adapter).updateStatus('d1', CourierTaskStatus.pickedUp);

    final request = adapter.requests.single;
    expect(request.method, 'PATCH');
    expect(request.uri.path, endsWith('/tenant/delivery/d1/status'));
    final body = jsonDecode(adapter.bodies.single) as Map<String, dynamic>;
    expect(body['status'], 'PICKED_UP');
  });

  test('earnings: агрегат и период; from/to уходят в query', () async {
    final adapter = FakeHttpClientAdapter((options) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{
            'data': <String, dynamic>{
              'deliveriesCount': 3,
              'totalTariff': '600.00',
              'totalTips': '50.00',
              'total': '650.00',
              'period': <String, dynamic>{'from': '2026-11-25', 'to': '2026-12-24'},
            },
          },
        ));

    final earnings = await _repo(adapter).earnings(from: '2026-11-25', to: '2026-12-24');

    expect(adapter.requests.single.uri.path, endsWith('/courier/earnings'));
    expect(adapter.requests.single.uri.queryParameters['from'], '2026-11-25');
    expect(adapter.requests.single.uri.queryParameters['to'], '2026-12-24');
    expect(earnings.deliveriesCount, 3);
    expect(earnings.totalTariffCents, 60000);
    expect(earnings.totalTipsCents, 5000);
    expect(earnings.totalCents, 65000);
    expect(earnings.periodFrom, '2026-11-25');
    expect(earnings.periodTo, '2026-12-24');
  });

  test('earnings: без from/to — query пустой (backend отдаёт последние 30 дней)', () async {
    final adapter = FakeHttpClientAdapter((options) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{
            'data': <String, dynamic>{
              'deliveriesCount': 0,
              'totalTariff': '0.00',
              'totalTips': '0.00',
              'total': '0.00',
              'period': <String, dynamic>{'from': '2026-11-25', 'to': '2026-12-24'},
            },
          },
        ));

    await _repo(adapter).earnings();

    expect(adapter.requests.single.uri.queryParameters, isEmpty);
  });
}