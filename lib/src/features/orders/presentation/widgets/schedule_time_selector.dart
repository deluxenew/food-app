import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/utils/date_utils.dart';
import '../../domain/schedule_slot.dart';

/// Выбор времени предзаказа: пресеты «как можно скорее» / +30 мин / +1 ч /
/// +2 ч / +4 ч. Выбранный пресет хранит виджет; контроллер получает
/// конкретный момент ([DateTime] либо null для asap).
///
/// Слоты считаются один раз при создании (initState) — метки не «плывут»
/// под пальтом; окно пресетов заведомо внутри backend-окна (15 мин…7 дней).
class ScheduleTimeSelector extends StatefulWidget {
  const ScheduleTimeSelector({
    required this.onSelected,
    this.enabled = true,
    super.key,
  });

  /// null = «как можно скорее» (scheduledAt отсутствует).
  final ValueChanged<DateTime?> onSelected;
  final bool enabled;

  @override
  State<ScheduleTimeSelector> createState() => _ScheduleTimeSelectorState();
}

class _ScheduleTimeSelectorState extends State<ScheduleTimeSelector> {
  late final List<ScheduleSlot> _slots;
  SchedulePreset _selected = SchedulePreset.asap;

  @override
  void initState() {
    super.initState();
    _slots = buildScheduleSlots(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(l10n.scheduleTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final slot in _slots)
              ChoiceChip(
                selected: _selected == slot.preset,
                onSelected: widget.enabled
                    ? (_) {
                        setState(() => _selected = slot.preset);
                        widget.onSelected(slot.scheduledAt);
                      }
                    : null,
                label: Text(
                  slot.preset == SchedulePreset.asap
                      ? l10n.scheduleAsap
                      : formatScheduleLabel(slot.scheduledAt!),
                  key: ValueKey<String>('schedule-chip-${slot.preset.name}'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}