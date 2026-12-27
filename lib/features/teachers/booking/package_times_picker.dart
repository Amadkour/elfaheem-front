// lib/features/teachers/booking/package_times_picker.dart — the student picks the weekly times of an INDIVIDUAL package
// (D-2936), plain values:
//   slots   the teacher's available weekly times as chips: pick exactly `weekly_sessions` of them; a time another
//           student holds is shown disabled («محجوز»), a time the server just refused (409 time_taken) is marked too;
//   agreed  the student proposes `weekly_sessions` times of their own: one row each, a weekday and a time
//           (AppDropdown), the teacher confirms them on accepting.
// `bkTimesProblem` says what is still missing (null = ready).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName, recurrenceWeekOrder;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';

/// The times a student may propose in `agreed` mode: every half hour from 07:00 to 22:30.
final List<String> kBkProposeTimes = [
  for (var m = 7 * 60; m <= 22 * 60 + 30; m += 30) '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
];

/// «اختر ٣ أوقات» / «Pick 3 times».
String bkPickCountText(int n) => countText(n,
    ar1: 'pkb_pick_1'.tr,
    ar2: 'pkb_pick_2'.tr,
    arFew: 'pkb_pick_few'.tr.replaceAll('{n}', appNumber(n)),
    arMany: 'pkb_pick_many'.tr.replaceAll('{n}', appNumber(n)),
    en1: 'Pick 1 time',
    en: 'Pick $n times');

/// What the picked [times] still lack for [offer] (null = ready).
String? bkTimesProblem(PackageOffer offer, List<PackageTime?> times) {
  if (!offer.studentPicksTimes) return null;
  final picked = [for (final t in times) ?t];
  if (picked.length < offer.timesNeeded) return bkPickCountText(offer.timesNeeded);
  for (var i = 0; i < picked.length; i++) {
    if (picked.sublist(0, i).any(picked[i].same)) return 'pkb_times_twice'.tr;
  }
  if (offer.picksSlots) {
    final free = offer.freeTimes;
    if (picked.any((t) => !bkHasTime(free, t))) return 'pkb_err_time_taken'.tr;
  }
  return null;
}

class PackageTimesPicker extends StatelessWidget {
  const PackageTimesPicker({super.key, required this.offer, required this.times, required this.onChanged, this.refused = const []});

  final PackageOffer offer;

  /// slots: the picked times; agreed: one entry per row (null = the row is not filled yet).
  final List<PackageTime?> times;
  final ValueChanged<List<PackageTime?>> onChanged;

  /// Times the server just refused (409 time_taken): marked as taken whatever the offer says.
  final List<PackageTime> refused;

  @override
  Widget build(BuildContext context) => offer.picksSlots ? _slots(context) : _rows(context);

  Widget _slots(BuildContext context) {
    final c = context.colors;
    final need = offer.timesNeeded;
    final picked = [for (final t in times) ?t];
    final slots = sortPackageTimes(offer.timeSlots);
    final full = picked.length >= need;
    return Column(key: const ValueKey('pkb.times.slots'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text('${bkPickCountText(need)} · ${'pkb_picked'.tr.replaceAll('{n}', appNumber(picked.length)).replaceAll('{m}', appNumber(need))}',
          key: const ValueKey('pkb.times.count'), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
      AppSpace.gapXs,
      Text('pkb_slots_hint'.tr, style: AppType.meta(context)),
      AppSpace.gapSm,
      if (slots.isEmpty)
        Text('pkb_no_slots'.tr, style: AppType.body(context).copyWith(color: c.textMedium))
      else
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final s in slots)
            Builder(builder: (context) {
              final taken = s.taken || bkHasTime(refused, s);
              final on = bkHasTime(picked, s);
              final label = taken ? '${bkTimeLabel(s)} · ${'pkb_slot_taken'.tr}' : bkTimeLabel(s);
              return Semantics(
                selected: on,
                enabled: !taken,
                child: Opacity(
                  opacity: taken ? 0.45 : 1,
                  child: AppChip(
                    key: ValueKey('pkb.slot.${s.day}@${s.start}'),
                    label: label,
                    selected: on,
                    icon: on ? Icons.check_rounded : (taken ? Icons.block_rounded : Icons.schedule_rounded),
                    onTap: taken || (full && !on)
                        ? null
                        : () => onChanged(on ? [for (final t in picked) if (!t.same(s)) t] : [...picked, bkTime(s.day, s.start)]),
                  ),
                ),
              );
            }),
        ]),
    ]);
  }

  Widget _rows(BuildContext context) {
    final c = context.colors;
    final need = offer.timesNeeded;
    final rows = [for (var i = 0; i < need; i++) i < times.length ? times[i] : null];
    void set(int i, PackageTime? v) {
      final next = [...rows];
      next[i] = v;
      onChanged(next);
    }

    return Column(key: const ValueKey('pkb.times.agreed'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(bkPickCountText(need), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
      AppSpace.gapXs,
      Text('pkb_agreed_hint'.tr, style: AppType.meta(context)),
      for (var i = 0; i < need; i++) ...[
        AppSpace.gapSm,
        LayoutBuilder(builder: (context, box) {
          final day = AppDropdown<int>(
            key: ValueKey('pkb.row.$i.day'),
            value: rows[i]?.day,
            decoration: InputDecoration(labelText: 'pkb_day'.tr),
            items: [for (final d in recurrenceWeekOrder()) DropdownMenuItem(value: d, child: Text(recurrenceDayName(d)))],
            onChanged: (d) => d == null ? null : set(i, bkTime(d, rows[i]?.start ?? '17:00')),
          );
          final time = AppDropdown<String>(
            key: ValueKey('pkb.row.$i.time'),
            value: rows[i]?.start,
            enabled: rows[i] != null,
            decoration: InputDecoration(labelText: 'pkb_time'.tr),
            items: [for (final t in kBkProposeTimes) DropdownMenuItem(value: t, child: Text(appDigits(AppTime.clock(t))))],
            onChanged: (t) => t == null || rows[i] == null ? null : set(i, bkTime(rows[i]!.day, t)),
          );
          // a time is ONE row, the day beside the hour, on every phone; only a very narrow sheet (320 with large
          // text) puts the day above the time
          if (box.maxWidth < 264) return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [day, AppSpace.gapXs, time]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: day), AppSpace.gapSm, Expanded(child: time)]);
        }),
      ],
      AppSpace.gapSm,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: AppIconSize.sm, color: c.textMedium),
        const SizedBox(width: AppSpace.xxs),
        Expanded(child: Text('pkb_agreed_confirm'.tr, style: AppType.meta(context))),
      ]),
    ]);
  }
}
