// lib/features/teachers/centers/centers_parts.dart — what the centres' screens share: the week from Saturday, the open
// hours as short lines, the well a time is picked in and the chip of a day.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName, recurrenceTimeParse;
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';

/// The week as the timetable reads it, Saturday first (0 = Monday on the wire).
const List<int> kCenterWeek = [5, 6, 0, 1, 2, 3, 4];

/// [l] from Saturday to Friday, then by opening time (a new list).
List<CenterHours> centerHoursInOrder(Iterable<CenterHours> l) => [...l]..sort((a, b) {
    final d = kCenterWeek.indexOf(a.day) - kCenterWeek.indexOf(b.day);
    return d != 0 ? d : (recurrenceTimeParse(a.open) ?? 0) - (recurrenceTimeParse(b.open) ?? 0);
  });

/// The hours in as few lines as they need: the days that share a time together, days in a row as a range
/// («السبت – الخميس», «٤:٠٠ – ١٠:٠٠ م»).
List<({String days, String time})> centerHoursLines(List<CenterHours> hours) {
  final byTime = <(String, String), Set<int>>{};
  for (final h in centerHoursInOrder(hours)) {
    byTime.putIfAbsent((h.open, h.close), () => {}).add(h.day);
  }
  return [
    for (final e in byTime.entries) (days: _daysText(e.value), time: AppTime.clockRange(e.key.$1, e.key.$2)),
  ];
}

String _daysText(Set<int> days) {
  final at = [for (final d in days) kCenterWeek.indexOf(d)]..sort();
  final parts = <String>[];
  for (var i = 0; i < at.length;) {
    var j = i;
    while (j + 1 < at.length && at[j + 1] == at[j] + 1) {
      j++;
    }
    String name(int x) => recurrenceDayName(kCenterWeek[at[x]]);
    if (j - i >= 2) {
      parts.add('${name(i)} – ${name(j)}');
    } else {
      for (var x = i; x <= j; x++) {
        parts.add(name(x));
      }
    }
    i = j + 1;
  }
  return parts.join(AppConfig.lang == 'ar' ? '، ' : ', ');
}

/// The open hours, one line per time; nothing when the centre has none.
class CenterHoursView extends StatelessWidget {
  const CenterHoursView({super.key, required this.hours});

  final List<CenterHours> hours;

  @override
  Widget build(BuildContext context) {
    final lines = centerHoursLines(hours);
    if (lines.isEmpty) return const SizedBox.shrink();
    return CenterLine(
      icon: Icons.schedule_rounded,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        for (final l in lines)
          Wrap(spacing: AppSpace.xs, children: [
            Text(l.days, style: AppType.label(context)),
            Text(l.time, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700)),
          ]),
      ]),
    );
  }
}

/// A quiet glyph and its text.
class CenterLine extends StatelessWidget {
  const CenterLine({super.key, required this.icon, required this.child});

  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.hair),
            child: Icon(icon, size: AppIconSize.sm, color: context.colors.textMedium),
          ),
          AppSpace.gapXs,
          Expanded(child: child),
        ]),
      );
}

/// A weekday to switch on or off.
class CenterDayChip extends StatelessWidget {
  const CenterDayChip({super.key, required this.day, required this.selected, required this.onTap});

  final int day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? set.a : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.controlAll,
          side: BorderSide(color: selected ? set.a : c.kit.line, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(recurrenceDayName(day),
                    style: AppType.label(context).copyWith(color: selected ? c.onHero : c.textDark, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A clock to tap: opens the time picker.
class CenterTimeWell extends StatelessWidget {
  const CenterTimeWell({super.key, required this.time, required this.label, required this.onTap});

  /// "HH:MM"
  final String time;

  /// Before the time inside the well («من», «إلى»).
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: Material(
        color: c.inputBg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.controlAll,
          side: BorderSide(color: c.divider, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              child: Center(
                heightFactor: 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(label, style: AppType.meta(context)),
                    AppSpace.gapXs,
                    Text(AppTime.clock(time), style: AppType.bodyStrong(context)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
