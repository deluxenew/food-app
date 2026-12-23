import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Ключ-значение хранилище поверх SharedPreferences: корзины per-tenant,
/// гостевые токены заказов, недавние витрины, режим темы.
/// Секреты сюда НЕ кладём — только не-чувственные данные (см. secure store).
class PrefsStore {
  PrefsStore(this.prefs);

  final SharedPreferences prefs;

  String? getString(String key) => prefs.getString(key);

  Future<void> setString(String key, String value) => prefs.setString(key, value);

  Future<void> remove(String key) => prefs.remove(key);

  /// JSON-объект по ключу; повреждённые данные → null (старт с нуля).
  Map<String, dynamic>? getJson(String key) {
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> setJson(String key, Map<String, dynamic> value) =>
      prefs.setString(key, jsonEncode(value));

  List<String> getStringList(String key) => prefs.getStringList(key) ?? <String>[];

  Future<void> setStringList(String key, List<String> value) =>
      prefs.setStringList(key, value);
}