/// Брендинг точки из `/tenant/info.settings.colors`.
class TenantBranding {
  const TenantBranding({
    this.logoUrl,
    required this.primaryColor,
    required this.accentColor,
  });

  final String? logoUrl;

  /// hex `#rrggbb`; дефолты web-фронта — #c2703d / #f4b04a.
  final String primaryColor;
  final String accentColor;
}

/// Окно работы: `[{day: "mon", open: "10:00", close: "23:00"}]`;
/// пусто/неизвестно → 24/7 (null).
class WorkingHoursEntry {
  const WorkingHoursEntry({
    required this.day,
    required this.opensAt,
    required this.closesAt,
  });

  final String day; // mon..sun
  final String opensAt; // "HH:mm"
  final String closesAt; // "HH:mm"
}

/// Публичная информация о тенанте (GET /tenant/info).
/// Деньги settings — копейки числом (deliveryBaseFeeKopecks и т.п.),
/// не строки рублей (это только публичный витринный API меню/заказов).
class TenantInfo {
  const TenantInfo({
    required this.id,
    required this.slug,
    required this.name,
    required this.status,
    required this.plan,
    required this.branding,
    required this.workingHours,
    required this.deliveryBaseFeeKopecks,
    required this.deliveryPerKmKopecks,
    required this.minOrderKopecks,
    required this.currency,
    required this.timezone,
    required this.acceptsOrders,
    this.phone,
  });

  final String id;
  final String slug;
  final String name;

  /// Backend enum: ACTIVE / PENDING / SUSPENDED / CANCELLED.
  final String status;
  final String plan;
  final String? phone;
  final TenantBranding branding;

  /// null → 24/7.
  final List<WorkingHoursEntry>? workingHours;
  final int deliveryBaseFeeKopecks;
  final int deliveryPerKmKopecks;
  final int minOrderKopecks;
  final String currency;
  final String timezone;
  final bool acceptsOrders;

  factory TenantInfo.fromJson(Map<String, dynamic> json) {
    final settings = json['settings'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final colors =
        settings['colors'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return TenantInfo(
      id: json['id'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      status: json['status'] as String? ?? 'ACTIVE',
      plan: json['plan'] as String? ?? '',
      phone: json['phone'] as String?,
      branding: TenantBranding(
        logoUrl: settings['logoUrl'] as String?,
        primaryColor: colors['primary'] as String? ?? '#c2703d',
        accentColor: colors['accent'] as String? ?? '#f4b04a',
      ),
      workingHours: parseWorkingHours(settings['workingHours']),
      deliveryBaseFeeKopecks: asInt(settings['deliveryBaseFeeKopecks']),
      deliveryPerKmKopecks: asInt(settings['deliveryPerKmKopecks']),
      minOrderKopecks: asInt(settings['minOrderKopecks']),
      currency: settings['currency'] as String? ?? 'RUB',
      timezone: settings['timezone'] as String? ?? 'UTC',
      acceptsOrders: settings['acceptsOrders'] as bool? ?? true,
    );
  }

  /// workingHours — jsonb: массив окон `[{day,open,close}]` либо
  /// map по дням; пустое/неизвестное → null (24/7).
  static List<WorkingHoursEntry>? parseWorkingHours(Object? raw) {
    final entries = <WorkingHoursEntry>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is! Map) {
          continue;
        }
        final day = item['day'] as String?;
        final opensAt = (item['open'] ?? item['opensAt']) as String?;
        final closesAt = (item['close'] ?? item['closesAt']) as String?;
        if (day == null || opensAt == null || closesAt == null) {
          continue;
        }
        entries.add(
          WorkingHoursEntry(day: day, opensAt: opensAt, closesAt: closesAt),
        );
      }
    } else if (raw is Map) {
      for (final entry in raw.entries) {
        final value = entry.value;
        if (value is! Map) {
          continue;
        }
        final open = value['open'] as String?;
        final close = value['close'] as String?;
        if (open == null || close == null) {
          continue;
        }
        entries.add(
          WorkingHoursEntry(
            day: entry.key.toString(),
            opensAt: open,
            closesAt: close,
          ),
        );
      }
    }
    return entries.isEmpty ? null : entries;
  }

  static int asInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.round();
    }
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  /// Открыто ли сейчас — грубая проверка по локальному времени;
  /// backend проверяет строго (422 ORDER_NOT_AVAILABLE при оформлении).
  bool get isOpenNow {
    if (!acceptsOrders) {
      return false;
    }
    final hours = workingHours;
    if (hours == null) {
      return true; // 24/7
    }
    const dayKeys = <String>['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final now = DateTime.now();
    final todayKey = dayKeys[now.weekday - 1];
    final nowMinutes = now.hour * 60 + now.minute;
    for (final entry in hours) {
      if (entry.day.toLowerCase() != todayKey) {
        continue;
      }
      final opens = parseTime(entry.opensAt);
      final closes = parseTime(entry.closesAt);
      if (opens == null || closes == null) {
        continue;
      }
      return nowMinutes >= opens && nowMinutes < closes;
    }
    // Расписание задано, но окна на сегодня нет — закрыто.
    return false;
  }

  static int? parseTime(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
    if (match == null) {
      return null;
    }
    final hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) {
      return null;
    }
    return hour * 60 + minute;
  }
}
