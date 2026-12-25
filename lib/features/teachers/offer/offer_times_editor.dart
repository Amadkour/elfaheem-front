// lib/features/teachers/offer/offer_times_editor.dart — the times of a one-to-one package (D-2936, D-2953).
//
//   PackageTimeModeQuestion  «أنا أحدد الأوقات المتاحة» (slots) · «بالاتفاق مع الطالب» (agreed) + «عدد الحصص في
//                            الأسبوع» (1..7)
//   PackageSlotsEditor       the teacher's weekly times: per weekday a wrap of time chips and «أضف وقت» (the time
//                            picker, 5-minute steps); a chip is removed with its ×, a booked one shows a lock and
//                            stays; one line «أضفت N من الأوقات، وكل طالب يختار M منها» and the problem when fewer
//                            than the weekly number. Plain values: [onChanged] gets the new list.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName, recurrenceTimeWire;
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_labels.dart';
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show kPackageLockedOpacity;

/// Picks a start time on [day] ("HH:MM"), null = cancelled. The default: the platform time picker, rounded to 5 min.
typedef PackageTimePicker = Future<String?> Function(BuildContext context, int day);

/// "HH:MM" of [h]:[m], the minutes rounded to the nearest 5.
String packageRoundedClock(int h, int m) {
  var total = h * 60 + ((m / 5).round() * 5);
  total %= 1440;
  return recurrenceTimeWire(total);
}

Future<String?> pickPackageTime(BuildContext context, int day) async {
  final t = await showTimePicker(
    context: context,
    initialTime: const TimeOfDay(hour: 17, minute: 0),
    helpText: recurrenceDayName(day),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: AppTime.use24h),
      child: child!,
    ),
  );
  return t == null ? null : packageRoundedClock(t.hour, t.minute);
}

/// Slots or by agreement, and the weekly number. [locked]: drawn faded, nothing changes.
class PackageTimeModeQuestion extends StatelessWidget {
  const PackageTimeModeQuestion({
    super.key,
    required this.mode,
    required this.weekly,
    required this.onMode,
    required this.onWeekly,
    this.locked = false,
    this.error,
    this.weeklyError,
  });

  /// slots | agreed
  final String mode;
  final int weekly;
  final ValueChanged<String> onMode;
  final ValueChanged<int> onWeekly;
  final bool locked;
  final String? error, weeklyError;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget option(String k, String title, String hint, IconData icon) => TeaOption(
          key: ValueKey('package.time_mode.$k'),
          icon: icon,
          title: title,
          hint: hint,
          selected: mode == k,
          onTap: locked ? () {} : () => onMode(k),
        );
    return TeaLabeled(
      'pko_times_q'.tr,
      Opacity(
        opacity: locked ? kPackageLockedOpacity : 1,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          TeaGrid(min: 200, children: [
            option('slots', 'pko_time_slots'.tr, 'pko_time_slots_sub'.tr, Icons.event_available_outlined),
            option('agreed', 'pko_time_agreed'.tr, 'pko_time_agreed_sub'.tr, Icons.handshake_outlined),
          ]),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text(error!, key: const ValueKey('package.error.time_mode'), style: AppType.meta(context).copyWith(color: c.danger)),
            ),
          const SizedBox(height: AppSpace.sm),
          IgnorePointer(
            ignoring: locked,
            child: AppDropdown<int>(
              key: const ValueKey('package.weekly'),
              decoration: InputDecoration(labelText: 'pko_weekly'.tr, errorText: weeklyError),
              value: weekly.clamp(1, kPackageMaxWeekly),
              items: [
                for (var n = 1; n <= kPackageMaxWeekly; n++)
                  DropdownMenuItem(value: n, child: Text(packageWeeklyText(n), overflow: TextOverflow.ellipsis)),
              ],
              onChanged: locked ? null : (v) => onWeekly(v ?? weekly),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The teacher's weekly times. [weekly] = how many each student picks.
class PackageSlotsEditor extends StatefulWidget {
  const PackageSlotsEditor({super.key, required this.slots, required this.weekly, required this.onChanged, this.error, this.pickTime, this.confirmRemove});

  final List<PackageTime> slots;
  final int weekly;
  final ValueChanged<List<PackageTime>> onChanged;
  final String? error;
  final PackageTimePicker? pickTime;

  /// Asked before a time an open request picked is removed (the request then has to choose again); null = removed
  /// without asking.
  final Future<bool> Function(PackageTime t)? confirmRemove;

  @override
  State<PackageSlotsEditor> createState() => _PackageSlotsEditorState();
}

class _PackageSlotsEditorState extends State<PackageSlotsEditor> {
  bool _picking = false;

  Future<void> _add(int day) async {
    if (_picking) return;
    if (widget.slots.length >= kPackageMaxSlots) {
      showAppNotice('pko_slots_max'.tr, error: true);
      return;
    }
    setState(() => _picking = true);
    try {
      final start = await (widget.pickTime ?? pickPackageTime)(context, day);
      if (start == null || !mounted) return;
      final t = PackageTime(day: day, start: start);
      if (widget.slots.any(t.same)) {
        showAppNotice('pko_time_exists'.tr);
        return;
      }
      widget.onChanged(sortPackageTimes([...widget.slots, t]));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _remove(PackageTime t) async {
    if (t.taken) return;
    if (t.requested && widget.confirmRemove != null && !await widget.confirmRemove!(t)) return;
    if (!mounted) return;
    widget.onChanged([for (final s in widget.slots) if (!s.same(t)) s]);
  }

  Widget _chip(BuildContext context, PackageTime t) {
    final c = context.colors;
    final label = AppTime.clock(t.start);
    return Semantics(
      label: t.taken
          ? '${packageTimeText(t)}. ${'pko_time_taken'.tr}'
          : t.requested
              ? '${packageTimeText(t)}. ${'pko_time_requested'.tr}'
              : packageTimeText(t),
      excludeSemantics: true,
      child: Container(
        key: ValueKey('package.slot.${t.day}.${t.start}'),
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        padding: const EdgeInsetsDirectional.only(start: AppSpace.sm),
        decoration: BoxDecoration(
          color: t.taken ? c.kit.well : c.inputBg,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: t.requested && !t.taken ? c.primary : c.kit.line, width: AppBorder.strong),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (t.requested && !t.taken) ...[
            Tooltip(
              message: 'pko_time_requested'.tr,
              child: Icon(Icons.mark_email_unread_outlined, key: ValueKey('package.slot.${t.day}.${t.start}.requested'), size: AppIconSize.sm, color: c.primary),
            ),
            const SizedBox(width: AppSpace.xxs),
          ],
          Text(label, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
          if (t.taken)
            Tooltip(
              message: 'pko_time_taken'.tr,
              child: SizedBox(
                width: AppTouch.min,
                height: AppTouch.min,
                child: Icon(Icons.lock_outline_rounded, key: ValueKey('package.slot.${t.day}.${t.start}.lock'), size: AppIconSize.sm, color: c.textMedium),
              ),
            )
          else
            IconButton(
              key: ValueKey('package.slot.${t.day}.${t.start}.remove'),
              tooltip: 'pko_remove_time'.tr,
              constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
              onPressed: () => _remove(t),
              icon: Icon(Icons.close_rounded, size: AppIconSize.sm, color: c.textMedium),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = widget.slots.length, m = widget.weekly;
    final few = n < m;
    final line = n == 0
        ? 'pko_slots_none'.tr
        : 'pko_slots_count'.tr.replaceAll('{n}', appNumber(n)).replaceAll('{m}', appNumber(m));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var day = 0; day < 7; day++) ...[
        if (day > 0) Divider(height: AppSpace.md, thickness: AppBorder.hairline, color: c.kit.line),
        Wrap(
          key: ValueKey('package.slots.day.$day'),
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(recurrenceDayName(day), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            for (final t in widget.slots)
              if (t.day == day) _chip(context, t),
            AppButton.ghost(
              key: ValueKey('package.slots.add.$day'),
              label: 'pko_add_time'.tr,
              icon: Icons.add_rounded,
              size: AppButtonSize.sm,
              onPressed: _picking ? null : () => _add(day),
            ),
          ],
        ),
      ],
      const SizedBox(height: AppSpace.sm),
      Text(line, key: const ValueKey('package.slots.line'), style: AppType.meta(context).copyWith(color: c.textMedium)),
      if (widget.slots.any((s) => s.requested && !s.taken))
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Text('pko_slots_requested_note'.tr, key: const ValueKey('package.slots.requested'), style: AppType.meta(context).copyWith(color: c.textMedium)),
        ),
      if (widget.error != null || (few && n > 0))
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Text(
            widget.error ?? 'pko_slots_few'.tr.replaceAll('{m}', appNumber(m)),
            key: const ValueKey('package.error.time_slots'),
            style: AppType.meta(context).copyWith(color: c.danger),
          ),
        ),
    ]);
  }
}
