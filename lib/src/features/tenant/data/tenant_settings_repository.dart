import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';

/// Настройки точки (персонал): логотип.
///
/// - PATCH /tenant/settings {logoUrl} — запись (backend @Roles
///   TENANT_OWNER/MANAGER); null убирает логотип.
/// - POST /tenant/files/upload?category=logo — multipart-поле "file"
///   (jpeg/png/webp ≤5 МБ, magic bytes), ответ — запись реестра с `url`.
class TenantSettingsRepository {
  TenantSettingsRepository(this.api);

  final ApiClient api;

  /// Сохраняет URL логотипа; пустое значение (null) — удаление.
  /// Возвращает сохранённый URL из ответа backend.
  Future<String?> updateLogoUrl(String? logoUrl) async {
    final response = await api.dio.patch(
      '/tenant/settings',
      data: <String, dynamic>{'logoUrl': logoUrl},
    );
    final settings = api.unwrapObject(response);
    return settings['logoUrl'] as String?;
  }

  /// Загружает изображение в реестр файлов категории logo;
  /// возвращает URL записи (готов к сохранению через [updateLogoUrl]).
  /// contentType dio выводит из расширения filename (backend валидирует
  /// magic bytes: jpeg/png/webp ≤5 МБ).
  Future<String> uploadLogo({
    required String filename,
    required Uint8List bytes,
  }) async {
    final form = FormData.fromMap(<String, dynamic>{
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final response = await api.dio.post(
      '/tenant/files/upload',
      data: form,
      queryParameters: <String, dynamic>{'category': 'logo'},
      options: Options(contentType: 'multipart/form-data'),
    );
    final record = api.unwrapObject(response);
    final url = record['url'] as String?;
    if (url == null || url.isEmpty) {
      throw const ApiError(
        code: 'UNKNOWN',
        message: 'Ответ загрузки без URL файла',
      );
    }
    return url;
  }
}