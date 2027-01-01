/// Подсказка адреса из геоподсказок backend (`GET /geo/autocomplete`):
/// метка для ввода + координаты для тарифа доставки.
class AddressSuggestion {
  const AddressSuggestion({
    required this.label,
    required this.lat,
    required this.lon,
  });

  final String label;
  final double lat;
  final double lon;

  /// Парсинг элемента ответа backend; null — некорректная запись (пропускаем).
  static AddressSuggestion? tryFromJson(Map<String, dynamic> json) {
    final label = json['label'];
    final lat = json['lat'];
    final lon = json['lon'];
    if (label is! String || label.trim().isEmpty) {
      return null;
    }
    if (lat is! num || lon is! num) {
      return null;
    }
    return AddressSuggestion(label: label, lat: lat.toDouble(), lon: lon.toDouble());
  }
}