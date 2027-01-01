import 'package:flutter_test/flutter_test.dart';
import 'package:food_app/src/features/orders/domain/schedule_slot.dart';

void main() {
  final now = DateTime.utc(2027, 1, 2, 12, 0);

  group('buildScheduleSlots', () {
    test('первый слот — asap без момента (scheduledAt = null)', () {
      final slots = buildScheduleSlots(now);

      expect(slots.first.preset, SchedulePreset.asap);
      expect(slots.first.scheduledAt, isNull);
    });

    test('пресеты смещают момент от now на 30 мин / 1 ч / 2 ч / 4 ч', () {
      final slots = buildScheduleSlots(now);

      expect(slots.map((slot) => slot.preset), <SchedulePreset>[
        SchedulePreset.asap,
        SchedulePreset.minutes30,
        SchedulePreset.hour1,
        SchedulePreset.hour2,
        SchedulePreset.hour4,
      ]);
      expect(slots[1].scheduledAt, now.add(const Duration(minutes: 30)));
      expect(slots[2].scheduledAt, now.add(const Duration(hours: 1)));
      expect(slots[3].scheduledAt, now.add(const Duration(hours: 2)));
      expect(slots[4].scheduledAt, now.add(const Duration(hours: 4)));
    });

    test('все моменты внутри backend-окна (≥15 мин, ≤7 дней)', () {
      final slots = buildScheduleSlots(now);
      final earliest = earliestScheduled(now);
      final latest = now.add(const Duration(days: 7));

      for (final slot in slots) {
        final at = slot.scheduledAt;
        if (at == null) {
          continue;
        }
        expect(at.isAfter(earliest) || at.isAtSameMomentAs(earliest), isTrue,
            reason: 'пресет ${slot.preset.name} раньше backend-minimum');
        expect(at.isBefore(latest) || at.isAtSameMomentAs(latest), isTrue,
            reason: 'пресет ${slot.preset.name} дальше backend-maximum');
      }
    });
  });

  group('toApiIso', () {
    test('null → null (заказ «сейчас», поле не отправляется)', () {
      expect(toApiIso(null), isNull);
    });

    test('UTC-момент → формат, который принимает zod datetime()', () {
      expect(toApiIso(DateTime.utc(2027, 1, 5, 15, 30)),
          '2027-01-05T15:30:00.000Z');
    });

    test('локальный момент конвертируется в UTC (независимо от зоны машины)', () {
      // Момент 15:30Z, показанный в локальной зоне, обратно даёт 15:30Z.
      final local = DateTime.utc(2027, 1, 5, 15, 30).toLocal();
      expect(toApiIso(local), '2027-01-05T15:30:00.000Z');
    });
  });
}