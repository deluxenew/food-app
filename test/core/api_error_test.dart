import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/core/network/api_error.dart';

void main() {
  group('ApiError.fromResponse', () {
    test('конверт ошибки backend', () {
      final error = ApiError.fromResponse(422, <String, dynamic>{
        'error': <String, dynamic>{
          'code': 'VALIDATION_ERROR',
          'message': 'Проверьте поля',
          'requestId': 'req-1',
        },
      });
      expect(error.status, 422);
      expect(error.code, 'VALIDATION_ERROR');
      expect(error.message, 'Проверьте поля');
      expect(error.requestId, 'req-1');
      expect(error.isValidation, isTrue);
    });

    test('тело без конверта → fallback по статусу', () {
      expect(ApiError.fromResponse(404, null).message, 'Не найдено');
      expect(ApiError.fromResponse(409, 'text').isConflict, isTrue);
      expect(ApiError.fromResponse(500, null).message, contains('500'));
    });
  });

  group('ApiError.fromDio', () {
    test('badResponse разбирает конверт', () {
      final exception = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 401,
          data: <String, dynamic>{
            'error': <String, dynamic>{'code': 'UNAUTHORIZED', 'message': 'Нужен вход'},
          },
        ),
      );
      final error = ApiError.fromDio(exception);
      expect(error.isAuth, isTrue);
      expect(error.code, 'UNAUTHORIZED');
    });

    test('сетевые типы маппятся в константы', () {
      final connection = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.connectionError,
      );
      expect(ApiError.fromDio(connection).code, 'NETWORK');

      final timeout = DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.receiveTimeout,
      );
      expect(ApiError.fromDio(timeout).code, 'TIMEOUT');
    });
  });

  group('ApiError.from', () {
    test('ApiError проходит как есть', () {
      const original = ApiError(code: 'X', message: 'm', status: 400);
      expect(ApiError.from(original), same(original));
    });

    test('прочие ошибки → UNKNOWN', () {
      final error = ApiError.from(StateError('boom'));
      expect(error.code, 'UNKNOWN');
    });
  });
}