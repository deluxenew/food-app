import 'dart:math';

/// UUID v4 без внешних зависимостей: Idempotency-Key (POST /orders —
/// обязателен на backend) и X-Request-ID (трассировка запросов).
final Random _secureRandom = Random.secure();

String uuidV4() {
  final bytes = List<int>.generate(16, (_) => _secureRandom.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // версия 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // вариант RFC 4122
  const hexDigits = '0123456789abcdef';
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(hexDigits[bytes[i] >> 4]);
    buffer.write(hexDigits[bytes[i] & 0x0f]);
    if (i == 3 || i == 5 || i == 7 || i == 9) {
      buffer.write('-');
    }
  }
  return buffer.toString();
}
