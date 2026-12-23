import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Hand-written dio-адаптер для тестов: без моков, явные сценарии.
/// Каждый запрос логируется; ответ — по решению [handler].
class FakeHttpClientAdapter implements HttpClientAdapter {
  FakeHttpClientAdapter(this.handler);

  final FakeResponse Function(RequestOptions options) handler;
  final List<RequestOptions> requests = <RequestOptions>[];
  final List<String> bodies = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final chunks = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        chunks.addAll(chunk);
      }
    }
    bodies.add(utf8.decode(chunks, allowMalformed: true));
    final response = handler(options);
    return ResponseBody.fromString(
      jsonEncode(response.body),
      response.statusCode,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        if (response.setCookie != null) 'set-cookie': <String>[response.setCookie!],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class FakeResponse {
  const FakeResponse({required this.statusCode, required this.body, this.setCookie});

  final int statusCode;
  final Object body;
  final String? setCookie;
}