// Чистая логика предзаказа ко времени (без BuildContext/БД — для unit-тестов).
//
// Backend-окно (`backend/src/modules/orders/scheduling.ts`): не раньше чем
// через 15 минут и не более 7 дней вперёд. Пустое значение → заказ «сейчас».
// Метки пресетов локализуются на экране через ARB; здесь — только время.

/// Пресеты времени получения. [asap] = «как можно скорее» (scheduledAt = null).
enum SchedulePreset {
  asap,
  minutes30,
  hour1,
  hour2,
  hour4,
}

/// Один вариант времени: пресет + конкретный момент ([scheduledAt] == null для
/// asap). Моменты пресетов считаются от [now] и лежат внутри backend-окна.
class ScheduleSlot {
  const ScheduleSlot({required this.preset, required this.scheduledAt});

  final SchedulePreset preset;

  /// null = «как можно скорее» (backend: scheduledAt отсутствует).
  final DateTime? scheduledAt;
}

/// Пресеты в пределах окна backend (15 мин … 7 дней). Все зазоры ≥ 15 минут,
/// поэтому валидация backend не отклонит ни один пресет.
List<ScheduleSlot> buildScheduleSlots(DateTime now) {
  return <ScheduleSlot>[
    ScheduleSlot(preset: SchedulePreset.asap, scheduledAt: null),
    ScheduleSlot(
      preset: SchedulePreset.minutes30,
      scheduledAt: now.add(const Duration(minutes: 30)),
    ),
    ScheduleSlot(
      preset: SchedulePreset.hour1,
      scheduledAt: now.add(const Duration(hours: 1)),
    ),
    ScheduleSlot(
      preset: SchedulePreset.hour2,
      scheduledAt: now.add(const Duration(hours: 2)),
    ),
    ScheduleSlot(
      preset: SchedulePreset.hour4,
      scheduledAt: now.add(const Duration(hours: 4)),
    ),
  ];
}

/// Минимально допустимый момент предзаказа (backend: +15 минут от now).
DateTime earliestScheduled(DateTime now) =>
    now.add(const Duration(minutes: 15));

/// ISO-8601 (UTC) для backend `z.string().datetime()`; null → null.
/// Dart-формат `...00.000Z` backend принимает (проверено: zod 4 datetime()).
String? toApiIso(DateTime? value) => value?.toUtc().toIso8601String();
