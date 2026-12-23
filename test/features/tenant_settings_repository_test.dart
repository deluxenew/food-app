import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_client.dart';
import 'package:food_app/src/core/network/api_error.dart';
import 'package:food_app/src/core/network/tenant_context.dart';
import 'package:food_app/src/core/storage/secure_key_value_store.dart';
import 'package:food_app/src/features/auth/data/session_store.dart';
import 'package:food_app/src/features/tenant/data/tenant_settings_repository.dart';

import '../fakes/fake_http_adapter.dart';

/// Логотип точки: PATCH /tenant/settings {logoUrl} и
/// multipart-загрузка POST /tenant/files/upload?category=logo.
void main() {
  ApiClient buildApi(String slug, FakeResponse Function(RequestOptions) handler) {
    final api = ApiClient(
      session: SessionStore(MemorySecureStore()),
      tenant: TenantContext()..slug = slug,
    );
    api.dio.httpClientAdapter = FakeHttpClientAdapter(handler);
    return api;
  }

  test('updateLogoUrl: PATCH /tenant/settings с телом {logoUrl} и X-Tenant-Slug', () async {
    final adapter = FakeHttpClientAdapter((_) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{
            'data': <String, dynamic>{'logoUrl': 'https://storage.test/logo.png'},
          },
        ));
    final api = ApiClient(
      session: SessionStore(MemorySecureStore()),
      tenant: TenantContext()..slug = 'demo-shaurma',
    );
    api.dio.httpClientAdapter = adapter;

    final saved = await TenantSettingsRepository(api)
        .updateLogoUrl('https://storage.test/logo.png');

    expect(saved, 'https://storage.test/logo.png');
    final request = adapter.requests.single;
    expect(request.method, 'PATCH');
    expect(request.uri.path, '/api/v1/tenant/settings');
    expect(request.headers['X-Tenant-Slug'], 'demo-shaurma');
    expect(jsonDecode(adapter.bodies.single)['logoUrl'],
        'https://storage.test/logo.png');
  });

  test('updateLogoUrl: null убирает логотип (тело {logoUrl: null})', () async {
    final adapter = FakeHttpClientAdapter((_) => FakeResponse(
          statusCode: 200,
          body: <String, dynamic>{
            'data': <String, dynamic>{'logoUrl': null},
          },
        ));
    final api = ApiClient(
      session: SessionStore(MemorySecureStore()),
      tenant: TenantContext()..slug = 'demo-shaurma',
    );
    api.dio.httpClientAdapter = adapter;

    final saved =
        await TenantSettingsRepository(api).updateLogoUrl(null);

    expect(saved, isNull);
    expect(jsonDecode(adapter.bodies.single)['logoUrl'], isNull);
  });

  test('uploadLogo: multipart POST /tenant/files/upload?category=logo → url', () async {
    final adapter = FakeHttpClientAdapter((_) => FakeResponse(
          statusCode: 201,
          body: <String, dynamic>{
            'data': <String, dynamic>{
              'id': 'f-1',
              'category': 'logo',
              'url': 'https://storage.test/logo.png',
              'contentType': 'image/png',
              'sizeBytes': 8,
            },
          },
        ));
    final api = ApiClient(
      session: SessionStore(MemorySecureStore()),
      tenant: TenantContext()..slug = 'demo-shaurma',
    );
    api.dio.httpClientAdapter = adapter;

    // PNG magic bytes — backend валидирует их на своей стороне.
    final url = await TenantSettingsRepository(api).uploadLogo(
      filename: 'logo.png',
      bytes: Uint8List.fromList(<int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
    );

    expect(url, 'https://storage.test/logo.png');
    final request = adapter.requests.single;
    expect(request.method, 'POST');
    expect(request.uri.path, '/api/v1/tenant/files/upload');
    expect(request.uri.queryParameters['category'], 'logo');
    final contentType = request.headers.entries
        .firstWhere((entry) => entry.key.toLowerCase() == 'content-type',
            orElse: () => const MapEntry<String, String>('', ''))
        .value;
    expect(contentType, contains('multipart/form-data'));
    // Имя файла доехало в multipart-теле (поле "file").
    expect(adapter.bodies.single, contains('logo.png'));
  });

  test('updateLogoUrl: 403 (не TENANT_OWNER/MANAGER) → DioException → ApiError-сообщение', () async {
    final api = buildApi('demo-shaurma', (_) => FakeResponse(
          statusCode: 403,
          body: <String, dynamic>{
            'error': <String, dynamic>{
              'code': 'FORBIDDEN',
              'message': 'Недостаточно прав',
            },
          },
        ));

    // Репозиторий пробрасывает DioException; UI нормализует через ApiError.from.
    await expectLater(
      TenantSettingsRepository(api).updateLogoUrl('https://x/logo.png'),
      throwsA(isA<DioException>().having(
        (error) => ApiError.from(error).message,
        'message',
        'Недостаточно прав',
      )),
    );
  });
}