import 'package:dio/dio.dart';

/// Нормализованная ошибка API.
///
/// Backend отдаёт конверт `{error:{code,message,details,requestId}}`
/// (422/401/403/409/410/413/415/429/402); сетевые сбои маппятся в те же
/// типы с кодами NETWORK/TIMEOUT/CANCELLED. UI показывает [message].
class ApiError implements Exception {
  const ApiError({
    required this.code,
    required this.message,
    this.status,
    this.details,
    this.requestId,
  });

  final String code;
  final String message;
  final int? status;
  final Object? details;
  final String? requestId;

  /// Разбор тела ответа backend (конверт ошибки или неизвестная форма).
  factory ApiError.fromResponse(int? status, Object? body) {
    if (body is Map) {
      final error = body['error'];
      if (error is Map) {
        return ApiError(
          code: error['code'] as String? ?? 'UNKNOWN',
          message: error['message'] as String? ?? 'Ошибка запроса',
          status: status,
          details: error['details'],
          requestId: error['requestId'] as String?,
        );
      }
    }
    return ApiError(
      code: 'UNKNOWN',
      message: _fallbackMessage(status),
      status: status,
    );
  }

  /// DioException → ApiError (сетевые типы в константы, ответы — в конверт).
  factory ApiError.fromDio(DioException exception) {
    switch (exception.type) {
      case DioExceptionType.badResponse:
        return ApiError.fromResponse(
          exception.response?.statusCode,
          exception.response?.data,
        );
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiError(
          code: 'TIMEOUT',
          message: 'Сервер не отвечает. Попробуйте позже',
        );
      case DioExceptionType.cancel:
        return const ApiError(code: 'CANCELLED', message: 'Запрос отменён');
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return const ApiError(
          code: 'NETWORK',
          message: 'Проблемы с сетью. Проверьте подключение',
        );
    }
  }

  /// Любая ошибка (ApiError/DioException/прочее) → ApiError.
  factory ApiError.from(Object error) {
    if (error is ApiError) {
      return error;
    }
    if (error is DioException) {
      return ApiError.fromDio(error);
    }
    return ApiError(
      code: 'UNKNOWN',
      message: 'Что-то пошло не так',
    );
  }

  static String _fallbackMessage(int? status) {
    if (status == null) {
      return 'Проблемы с сетью. Проверьте подключение';
    }
    return switch (status) {
      401 => 'Нужна авторизация',
      403 => 'Доступ запрещён',
      404 => 'Не найдено',
      409 => 'Конфликт данных',
      422 => 'Проверьте заполненные поля',
      429 => 'Слишком много запросов. Подождите',
      _ => 'Ошибка сервера ($status)',
    };
  }

  bool get isAuth => status == 401;
  bool get isForbidden => status == 403;
  bool get isNotFound => status == 404;
  bool get isConflict => status == 409;
  bool get isValidation => status == 422;
  bool get isThrottled => status == 429;
  bool get isGone => status == 410;

  @override
  String toString() => 'ApiError($status/$code): $message';
}
