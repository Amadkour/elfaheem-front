// lib/features/courses/packages_desk/booking_accept_times_sheet.dart — Accept on an individual booking with weekly
// times (D-2936, D-2962): the student's times, each one editable before the teacher accepts.
//
//   agreed   the student proposed them: each row is a weekday + a start time (the time picker, the platform's wall
//            time, never converted)
//   slots    the student picked from the teacher's list: each row picks among the package's FREE slots only
//
// One primary «اقبل وأكّد المواعيد». Unchanged times are sent as no times at all (the same accept as before); a
// refusal (409 time_taken, 422 times_invalid, any other) is shown under the times and the sheet stays open.
// A package whose times the teacher set (an individual `fixed`, a group, D-3101) never opens it: Accept is one tap
// (`pkdAcceptAsksTimes`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/packages_desk/packages_desk_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_times_editor.dart' show PackageTimePicker, pickPackageTime;

/// Sends the accept: [times] null = the student's times unchanged. Resolves to the text of a refusal, null = done.
typedef PkdAcceptSubmit = Future<String?> Function(List<PkdTime>? times);

/// Accept opens this sheet only for times the student chose (slots) or proposed (agreed); `fixed` and a group's
/// schedule are the teacher's own, accepted in one tap (D-3101).
bool pkdAcceptAsksTimes(String? timeMode) => timeMode == 'slots' || timeMode == 'agreed';

/// [a] and [b] hold the same weekly times (in any order).
bool pkdSameTimes(List<PkdTime> a, List<PkdTime> b) => a.length == b.length && a.toSet().containsAll(b) && b.toSet().containsAll(a);

/// [l] by day, then start.
List<PkdTime> pkdSortTimes(Iterable<PkdTime> l) =>
    [...l]..sort((a, b) => a.day != b.day ? a.day - b.day : a.start.compareTo(b.start));

/// Opens the sheet; true = the request was accepted.
Future<bool> showBookingAcceptTimes(
  BuildContext context, {
  required PkdBooking booking,
  required String timeMode,
  List<PkdTime> freeSlots = const [],
  required PkdAcceptSubmit onSubmit,
}) async {
  final r = await showAppSheet<bool>(
    context,
    (_) => BookingAcceptTimesSheet(
      studentName: booking.studentName,
      times: booking.times,
      timeMode: timeMode,
      freeSlots: freeSlots,
      onSubmit: onSubmit,
      clashWarning: booking.clashes ? pkdClashText(booking) : null,
      clashTimes: booking.clashTimes,
    ),
  );
  return r == true;
}

class BookingAcceptTimesSheet extends StatefulWidget {
  const BookingAcceptTimesSheet({
    super.key,
    required this.times,
    required this.timeMode,
    required this.onSubmit,
    this.studentName = '',
    this.freeSlots = const [],
    this.pickTime,
    this.clashWarning,
    this.clashTimes = const [],
  });

  /// The student's times clash with another booking (the server's `clashes`): said above the times, and the
  /// clashing rows are marked until the teacher moves them.
  final String? clashWarning;
  final List<PkdTime> clashTimes;

  /// The student's times (proposed in agreed mode, picked in slots mode).
  final List<PkdTime> times;

  /// slots | agreed.
  final String timeMode;

  /// The package's slots nobody holds (slots mode): what a row may move to.
  final List<PkdTime> freeSlots;
  final PkdAcceptSubmit onSubmit;
  final String studentName;

  /// The time picker (tests inject one); default: the platform time picker, 5-minute steps.
  final PackageTimePicker? pickTime;

  @override
  State<BookingAcceptTimesSheet> createState() => _BookingAcceptTimesSheetState();
}

class _BookingAcceptTimesSheetState extends State<BookingAcceptTimesSheet> {
  late final List<PkdTime> _times = [...widget.times];
  String? _error;
  bool _busy = false;

  bool get _slots => widget.timeMode == 'slots';

  /// The choices of row [i] (slots mode): its own time, then every free slot no other row holds.
  List<PkdTime> _choices(int i) {
    final others = {for (var j = 0; j < _times.length; j++) if (j != i) _times[j]};
    return [
      _times[i],
      ...pkdSortTimes({for (final s in widget.freeSlots) if (s != _times[i] && !others.contains(s)) s}),
    ];
  }

  void _set(int i, PkdTime t) => setState(() {
        _times[i] = t;
        _error = null;
      });

  Future<void> _pickTime(int i) async {
    final start = await (widget.pickTime ?? pickPackageTime)(context, _times[i].day);
    if (start == null || !mounted) return;
    _set(i, PkdTime(_times[i].day, start));
  }

  Future<void> _submit() async {
    if (_times.toSet().length != _times.length) {
      setState(() => _error = 'pkd_times_duplicate'.tr);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSubmit(pkdSameTimes(_times, widget.times) ? null : List.unmodifiable(_times));
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Widget _row(BuildContext context, int i) {
    final label = 'pkd_accept_time_n'.tr.replaceAll('{n}', appNumber(i + 1));
    final t = _times[i];
    if (_slots) {
      return AppDropdown<PkdTime>(
        key: ValueKey('pkd.accept_times.slot.$i'),
        value: t,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final s in _choices(i))
            DropdownMenuItem(value: s, child: Text(s.label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: _busy ? null : (v) => v == null ? null : _set(i, v),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: AppType.label(context).copyWith(color: context.colors.textDark)),
      const SizedBox(height: AppSpace.xxs),
      // a 320 px phone: the time sits under the day, full width, so «٤:٠٠ م» is never cut
      LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < AppTouch.min * 7;
        final day = AppDropdown<int>(
          key: ValueKey('pkd.accept_times.day.$i'),
          value: t.day,
          decoration: InputDecoration(hintText: 'pkd_accept_day'.tr),
          items: [
            for (var d = 0; d < 7; d++)
              DropdownMenuItem(value: d, child: Text(pkdWeekday(d), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: _busy ? null : (v) => v == null ? null : _set(i, PkdTime(v, t.start)),
        );
        final time = AppButton.secondary(
          key: ValueKey('pkd.accept_times.time.$i'),
          label: AppTime.clock(t.start),
          icon: Icons.schedule_rounded,
          tooltip: 'pkd_accept_time'.tr,
          expand: true,
          onPressed: _busy ? null : () => _pickTime(i),
        );
        if (narrow) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            day,
            const SizedBox(height: AppSpace.xs),
            time,
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(flex: 3, child: day),
          const SizedBox(width: AppSpace.xs),
          Expanded(flex: 2, child: time),
        ]);
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSheetContent(
      title: 'pkd_accept_times_title'.tr,
      subtitle: widget.studentName.isEmpty ? null : widget.studentName,
      icon: Icons.event_available_rounded,
      footer: AppButtonRow(
        primary: AppButton.primary(
          key: const ValueKey('pkd.accept_times.confirm'),
          label: 'pkd_accept_times_confirm'.tr,
          icon: Icons.check_rounded,
          busy: _busy,
          onPressed: _busy ? null : _submit,
        ),
        secondary: [
          AppButton.ghost(label: 'cancel'.tr, onPressed: _busy ? null : () => Navigator.of(context).pop(false)),
        ],
      ),
      children: [
        Text(
          _slots ? 'pkd_accept_times_hint_slots'.tr : 'pkd_accept_times_hint_agreed'.tr,
          style: AppType.body(context).copyWith(color: c.textMedium),
        ),
        if (widget.clashWarning != null) ...[
          const SizedBox(height: AppSpace.sm),
          Row(key: const ValueKey('pkd.accept_times.clash'), crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(child: Icon(Icons.warning_amber_rounded, size: AppIconSize.sm, color: c.warning)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(widget.clashWarning!, style: AppType.meta(context).copyWith(color: c.textDark))),
          ]),
        ],
        const SizedBox(height: AppSpace.md),
        for (var i = 0; i < _times.length; i++) ...[
          _row(context, i),
          if (widget.clashTimes.contains(_times[i]))
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: Text('pkd_r2_clash_row'.tr,
                  key: ValueKey('pkd.accept_times.clash.$i'), style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: AppSpace.sm),
        ],
        if (_error != null)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(child: Icon(Icons.error_outline_rounded, size: AppIconSize.sm, color: c.danger)),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(
                _error!,
                key: const ValueKey('pkd.accept_times.error'),
                style: AppType.meta(context).copyWith(color: c.danger),
              ),
            ),
          ]),
      ],
    );
  }
}
