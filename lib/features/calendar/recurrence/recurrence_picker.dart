// lib/features/calendar/recurrence/recurrence_picker.dart — the Repeat section of a meeting (and of the packages
// wizard): how it repeats, which weekdays, the step, start and end, the time, skipped weekdays and dates, and the
// live summary sentence (describeRule). Controlled: [RecurrencePicker.rule] in, [onChanged] out; null = "Does not
// repeat". Hidden by the kill switch `calendar.recurring` (D-1574).
//
//   RecurrencePicker          the section (plain values: pumped by the layout harness). [perDayTimes] (a group
//                             package, fx1229): a weekly rule shows one row per chosen day with ITS time, a new day
//                             starts with the previous day's time (no repeat choice, no shared time, D-3150), "Ends" reads «8 أسابيع · 16 حصة · آخر حصة …» and
//                             a short hint sits under the end line; the start line says the first class's date.
//                             [dayErrors]: a clash marked on its own day's row
//   RecurrenceDayTimeRow      one day's row: «السبت · من 5:00 م إلى 7:00 م» (plain values)
//   RecurrenceReminderField   "Remind me n minutes before" (default 15), for a single meeting too
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

/// The Repeat section. [start] is the first date and the default clock when a repeat is switched on (wall clock).
/// [withDateTime] false: the host form owns the first date and the from–to (the meeting form), so the section
/// shows neither.
/// [fixedCount] (a package: its number of sessions, D-1647): the rule always ends after that many dates, so "Ends"
/// is a read-only line ("After 8 sessions") instead of a choice, and the summary says "for 8 sessions".
/// [enabled] false (a package someone joined): every control is drawn disabled and nothing can be changed.
/// [perDayTimes] (a group package): each weekday of a rule in weeks has its own start, on its own row; the length is
/// the rule's (the package's session length), so a row asks for the start only. [hint]: one line under the end.
/// [dayErrors] (per-day rows): the problem of a wire weekday, said under its row; [errorKey] marks the first of them
/// (the host scrolls to it).
class RecurrencePicker extends StatefulWidget {
  const RecurrencePicker({
    super.key,
    required this.rule,
    required this.onChanged,
    required this.start,
    this.end,
    this.withDateTime = true,
    this.fixedCount,
    this.enabled = true,
    this.label,
    this.perDayTimes = false,
    this.hint,
    this.dayErrors = const {},
    this.errorKey,
  });

  final RecurrenceRule? rule;
  final ValueChanged<RecurrenceRule?> onChanged;
  final DateTime start;
  final DateTime? end;
  final bool withDateTime;
  final int? fixedCount;
  final bool enabled;

  /// The Repeat field's label (default "Repeat"); the host never labels the section a second time.
  final String? label;
  final bool perDayTimes;
  final String? hint;
  final Map<int, String> dayErrors;
  final GlobalKey? errorKey;

  @override
  State<RecurrencePicker> createState() => _RecurrencePickerState();
}

class _RecurrencePickerState extends State<RecurrencePicker> {
  /// The last rule, so "Does not repeat" and back keeps what was picked.
  RecurrenceRule? _last;

  RecurrenceRule? get _r => widget.rule;

  /// A fixed count wins over whatever the rule carried (an end date is dropped: the sessions end it).
  RecurrenceRule _fixed(RecurrenceRule r) {
    final n = widget.fixedCount;
    return n == null || (r.count == n && r.endDate == null) ? r : r.copyWith(count: n, clearEnd: true);
  }

  /// The start a newly picked day takes: the last time the teacher set here, else the last day's (so the common
  /// case, the same time every day, costs nothing).
  int? _lastStart;

  int _newDayStart(RecurrenceRule r) {
    final shown = [for (final d in recurrenceWeekOrder()) if (r.meetingDays.contains(d)) d];
    return _lastStart ?? (shown.isEmpty ? null : r.startOn(shown.last)) ?? r.startTime ?? widget.start.hour * 60 + widget.start.minute;
  }

  void _set(RecurrenceRule? r) {
    if (!widget.enabled) return;
    if (r != null) {
      r = _fixed(r);
      // per-day times: every weekday of the rule carries its own start, a day taken off loses it
      if (widget.perDayTimes) r = r.withDayTimes(r.dayTimes);
      _last = r;
    }
    widget.onChanged(r);
  }

  String get _choice => switch (_r?.freq) {
        null => 'none',
        RecurrenceFreq.daily => 'daily',
        RecurrenceFreq.weekly => 'weekly',
        RecurrenceFreq.custom => 'custom',
      };

  void _pickFreq(String? v) {
    if (v == null || v == _choice) return;
    if (v == 'none') return _set(null);
    final freq = RecurrenceFreq.values.firstWhere((f) => f.name == v);
    final base = _r ?? _last ?? RecurrenceRule.from(widget.start, end: widget.end, freq: freq);
    final firstDay = [recurrenceWeekdayOf(base.startDate)];
    _set(switch (freq) {
      RecurrenceFreq.daily => base.copyWith(freq: freq, interval: 1, weekdays: const []),
      RecurrenceFreq.weekly =>
        base.copyWith(freq: freq, interval: 1, weekdays: base.weekdays.isEmpty ? firstDay : base.weekdays, skipWeekdays: const []),
      RecurrenceFreq.custom => base.copyWith(freq: freq, interval: base.interval < 2 ? 2 : base.interval),
    });
  }

  List<int> _toggle(List<int> list, int d) => list.contains(d) ? (List.of(list)..remove(d)) : [...list, d];

  Future<DateTime?> _date(DateTime initial, {DateTime? first}) => showDatePicker(
        context: context,
        initialDate: first != null && initial.isBefore(first) ? first : initial,
        firstDate: first ?? DateTime(initial.year - 1),
        lastDate: DateTime(initial.year + 3),
      );

  Future<int?> _time(int minutes, {String? help}) async {
    final tod = await showAppTimePicker(context: context, helpText: help, initialTime: TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60));
    return tod == null ? null : tod.hour * 60 + tod.minute;
  }

  /// How far a locked section fades (the disabled buttons' look).
  static const double _lockedOpacity = 0.45;

  @override
  Widget build(BuildContext context) {
    final section = widget.perDayTimes ? _packageSection(context) : _section(context);
    final child = widget.enabled
        ? section
        : Semantics(
            enabled: false,
            child: IgnorePointer(child: Opacity(opacity: _lockedOpacity, child: section)),
          );
    // a group package cannot open without its days, so the meetings' kill switch never hides them there
    return widget.perDayTimes ? child : ParentComponent(featureKey: kRecurringFeatureKey, child: child);
  }

  Widget _section(BuildContext context) {
    final r = _r == null ? null : _fixed(_r!);
    return Column(
      key: const ValueKey('recurrence.picker'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppDropdown<String>(
          key: const ValueKey('recurrence.freq'),
          value: _choice,
          enabled: widget.enabled,
          decoration: InputDecoration(labelText: widget.label ?? 'cal_recur_repeat'.tr, prefixIcon: const Icon(Icons.repeat_rounded)),
          items: [
            DropdownMenuItem(value: 'none', child: Text('cal_recur_none'.tr)),
            DropdownMenuItem(value: 'daily', child: Text('cal_recur_daily'.tr)),
            DropdownMenuItem(value: 'weekly', child: Text('cal_recur_weekly'.tr)),
            DropdownMenuItem(value: 'custom', child: Text('cal_recur_custom'.tr)),
          ],
          onChanged: _pickFreq,
        ),
        if (r != null) ...[
          if (r.freq == RecurrenceFreq.custom) ...[
            const SizedBox(height: AppSpace.sm),
            _intervalRow(context, r),
          ],
          if (r.unit == RecurrenceUnit.weeks) ...[
            const SizedBox(height: AppSpace.sm),
            AppFieldLabel('cal_recur_on_days'.tr),
            _WeekdayChips(
              keyPrefix: 'recurrence.day',
              selected: r.weekdays,
              onToggle: (d) {
                final next = _toggle(r.weekdays, d);
                if (next.isEmpty) return; // a weekly rule keeps one day at least
                _set(r.copyWith(weekdays: next));
              },
            ),
          ] else ...[
            const SizedBox(height: AppSpace.sm),
            AppFieldLabel('cal_recur_skip_days'.tr),
            _WeekdayChips(
              keyPrefix: 'recurrence.skip_day',
              selected: r.skipWeekdays,
              onToggle: (d) {
                final next = _toggle(r.skipWeekdays, d);
                if (next.length < 7) _set(r.copyWith(skipWeekdays: next)); // never every day skipped
              },
            ),
          ],
          if (widget.withDateTime) ...[
            const SizedBox(height: AppSpace.sm),
            _startBox(r),
          ],
          const SizedBox(height: AppSpace.sm),
          if (widget.fixedCount != null)
            _fixedEndBox(r)
          else
          AppDropdown<String>(
            key: const ValueKey('recurrence.ends'),
            value: r.endDate != null ? 'date' : (r.count != null ? 'count' : 'never'),
            decoration: InputDecoration(labelText: 'cal_recur_ends'.tr, prefixIcon: const Icon(Icons.flag_rounded)),
            items: [
              DropdownMenuItem(value: 'never', child: Text('cal_recur_no_end'.tr)),
              DropdownMenuItem(value: 'date', child: Text('cal_recur_end_on'.tr)),
              DropdownMenuItem(value: 'count', child: Text('cal_recur_end_after'.tr)),
            ],
            onChanged: (v) async {
              if (v == null) return;
              if (v == 'never') return _set(r.copyWith(clearEnd: true, clearCount: true));
              if (v == 'count') return _set(r.copyWith(clearEnd: true, count: r.count ?? 10));
              final d = await _date(r.startDate.add(const Duration(days: 30)), first: r.startDate);
              if (d != null) _set(r.copyWith(endDate: d, clearCount: true));
            },
          ),
          if (widget.fixedCount == null && r.count != null && r.endDate == null) ...[
            const SizedBox(height: AppSpace.xs),
            _countRow(context, r),
          ],
          if (r.endDate != null) ...[
            const SizedBox(height: AppSpace.xs),
            _Box(
              key: const ValueKey('recurrence.end_date'),
              icon: Icons.event_available_rounded,
              label: 'cal_recur_end_date'.tr,
              value: AppTime.wall(r.endDate!, pattern: 'EEE d MMM y'),
              onTap: () async {
                final d = await _date(r.endDate!, first: r.startDate);
                if (d != null) _set(r.copyWith(endDate: d));
              },
            ),
          ],
          if (widget.withDateTime) ...[
            const SizedBox(height: AppSpace.xs),
            AppSwitchTile(
              key: const ValueKey('recurrence.any_time'),
              title: 'cal_recur_any_time'.tr,
              icon: Icons.all_inclusive_rounded,
              value: r.allDay,
              onChanged: (v) => _set(r.copyWith(
                  allDay: v,
                  startTime: r.startTime ?? widget.start.hour * 60 + widget.start.minute,
                  endTime: r.endTime ?? (widget.start.hour * 60 + widget.start.minute + 60) % 1440)),
            ),
            if (!r.allDay)
              _fromTo(r),
          ],
          const SizedBox(height: AppSpace.sm),
          ..._skipDatesAndSummary(context, r),
        ],
      ],
    );
  }

  Widget _startBox(RecurrenceRule r) => _Box(
      key: const ValueKey('recurrence.start_date'),
      icon: Icons.event_rounded,
      label: 'cal_recur_starts'.tr,
      // a package starts with its first class: the first chosen day on or after the start date
      value: AppTime.wall((widget.perDayTimes ? r.firstDate() : null) ?? r.startDate, pattern: 'EEE d MMM y'),
      onTap: () async {
        final d = await _date(r.startDate);
        if (d == null) return;
        final end = r.endDate;
        _set(end != null && end.isBefore(d) ? r.copyWith(startDate: d, clearEnd: true) : r.copyWith(startDate: d));
      },
    );

  Widget _fixedEndBox(RecurrenceRule r) => _Box(
      key: const ValueKey('recurrence.ends.fixed'),
      icon: Icons.flag_rounded,
      label: 'cal_recur_ends'.tr,
      label2: widget.perDayTimes ? 'w29d_end_label'.tr : null,
      value: widget.perDayTimes
          ? recurrenceEndLine(r)
          : countText(widget.fixedCount!,
              ar1: 'بعد حصة وحدة', ar2: 'بعد حصتين', arFew: 'بعد {n} حصص', arMany: 'بعد {n} حصة',
              en1: 'After 1 session', en: 'After {n} sessions'),
      wrap: widget.perDayTimes,
    );

  List<Widget> _skipDatesAndSummary(BuildContext context, RecurrenceRule r) {
    final c = context.colors;
    return [
      AppFieldLabel('cal_recur_skip_dates'.tr),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final d in r.skipDates)
          InputChip(
            key: ValueKey('recurrence.skip_date.${recurrenceDateWire(d)}'),
            label: Text(AppTime.wall(d, pattern: 'EEE d MMM'), style: appText(12, c: c.textDark)),
            deleteButtonTooltipMessage: 'cal_recur_remove_date'.tr,
            onDeleted: () => _set(r.copyWith(skipDates: [
              for (final x in r.skipDates)
                if (recurrenceDateWire(x) != recurrenceDateWire(d)) x,
            ])),
          ),
        ActionChip(
          key: const ValueKey('recurrence.add_skip_date'),
          avatar: Icon(Icons.add_rounded, size: AppIconSize.sm, color: c.primary),
          label: Text('cal_recur_add_date'.tr, style: appText(12, w: FontWeight.w700, c: c.primary)),
          onPressed: () async {
            final d = await _date(r.startDate.add(const Duration(days: 7)), first: r.startDate);
            if (d == null || r.skipDates.any((x) => recurrenceDateWire(x) == recurrenceDateWire(d))) return;
            _set(r.copyWith(skipDates: [...r.skipDates, d]..sort()));
          },
        ),
      ]),
      const SizedBox(height: AppSpace.sm),
      AppBanner(
        key: const ValueKey('recurrence.summary'),
        icon: Icons.repeat_rounded,
        color: c.primary,
        text: describeRule(r, AppConfig.lang, sessions: widget.fixedCount != null),
      ),
    ];
  }

  /// A package's rule as it is drawn: days of the week, each with its time. An older «every day» rule reads as the
  /// weekdays it meets on, and an any-time one gets the default clock; the stored rule changes only when the teacher
  /// changes something here.
  RecurrenceRule? get _packageRule {
    var r = _r == null ? null : _fixed(_r!);
    if (r == null) return null;
    if (r.unit == RecurrenceUnit.days && r.interval <= 1) {
      r = r.copyWith(freq: RecurrenceFreq.weekly, weekdays: [for (var d = 0; d < 7; d++) if (!r.skipWeekdays.contains(d)) d], skipWeekdays: const []);
    }
    if (r.allDay || r.startTime == null) {
      final end = widget.end ?? widget.start.add(const Duration(hours: 1));
      r = r.copyWith(allDay: false, startTime: widget.start.hour * 60 + widget.start.minute, endTime: end.hour * 60 + end.minute);
    }
    return r;
  }

  void _toggleDay(int d) {
    final r = _packageRule;
    if (r == null) {
      final base = _last ?? RecurrenceRule.from(widget.start, end: widget.end);
      final at = _lastStart ?? base.startTime ?? widget.start.hour * 60 + widget.start.minute;
      return _set(base.copyWith(freq: RecurrenceFreq.weekly, interval: 1, weekdays: [d], skipWeekdays: const [], dayTimes: {d: at}));
    }
    final next = _toggle(r.meetingDays, d);
    if (next.isEmpty) return _set(null); // no day left: the form asks for one before the package opens
    final added = !r.meetingDays.contains(d);
    _set(r.copyWith(weekdays: next, dayTimes: added ? {...r.dayTimes, d: _newDayStart(r)} : null));
  }

  /// A group package: the days, each chosen day's own time right under them, then the first class and the end. No
  /// repeat choice and no shared time (D-3150); only an older «every n days» rule keeps its step and its one time.
  Widget _packageSection(BuildContext context) {
    final c = context.colors;
    final r = _packageRule;
    final everyDays = r != null && r.unit == RecurrenceUnit.days;
    final firstError = r == null ? null : recurrenceWeekOrder().where((d) => r.meetingDays.contains(d) && widget.dayErrors.containsKey(d)).firstOrNull;
    return Column(
      key: const ValueKey('recurrence.picker'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (everyDays) ...[
          Text('w31_legacy_days'.tr, key: const ValueKey('recurrence.legacy_days'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          const SizedBox(height: AppSpace.xs),
          _intervalRow(context, r),
          const SizedBox(height: AppSpace.xs),
          _fromTo(r),
        ] else ...[
          AppFieldLabel('w31_days_label'.tr),
          Text('w31_days_hint'.tr, key: const ValueKey('recurrence.days_hint'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          const SizedBox(height: AppSpace.xs),
          if (r != null && r.interval > 1) ...[_intervalRow(context, r), const SizedBox(height: AppSpace.xs)],
          _WeekdayChips(keyPrefix: 'recurrence.day', selected: r?.meetingDays ?? const [], onToggle: _toggleDay),
          if (r != null) ...[
            const SizedBox(height: AppSpace.sm),
            for (final d in recurrenceWeekOrder())
              if (r.meetingDays.contains(d))
                Padding(
                  key: d == firstError ? widget.errorKey : null,
                  padding: const EdgeInsets.only(bottom: AppSpace.xs),
                  child: RecurrenceDayTimeRow(
                    key: ValueKey('recurrence.day_time.$d'),
                    day: d,
                    start: r.startOn(d) ?? 0,
                    minutes: r.lengthMinutes,
                    error: widget.dayErrors[d],
                    onTap: !widget.enabled
                        ? null
                        : () async {
                            final m = await _time(r.startOn(d) ?? 0, help: recurrenceDayName(d));
                            if (m == null || !mounted) return;
                            _lastStart = m;
                            _set(r.copyWith(dayTimes: {...r.dayTimes, d: m}));
                          },
                  ),
                ),
          ],
        ],
        if (r != null) ...[
          const SizedBox(height: AppSpace.sm),
          _startBox(r),
          if (widget.fixedCount != null) ...[
            const SizedBox(height: AppSpace.sm),
            _fixedEndBox(r),
          ],
          if (widget.hint != null && !everyDays) ...[
            const SizedBox(height: AppSpace.xs),
            Text(widget.hint!, key: const ValueKey('recurrence.hint'), style: AppType.meta(context).copyWith(color: c.textMedium)),
          ],
          const SizedBox(height: AppSpace.sm),
          ..._skipDatesAndSummary(context, r),
        ],
      ],
    );
  }

  /// One from–to for every date of the rule.
  Widget _fromTo(RecurrenceRule r) => Row(children: [
    Expanded(
      child: _Box(
        key: const ValueKey('recurrence.from'),
        icon: Icons.schedule_rounded,
        label: 'cal_recur_from'.tr,
        value: AppTime.clockMinutes(r.startTime ?? 0),
        onTap: () async {
          final m = await _time(r.startTime ?? 0);
          if (m == null) return;
          final len = ((r.endTime ?? m + 60) - (r.startTime ?? m)).clamp(15, 1440);
          _set(r.copyWith(startTime: m, endTime: (m + len) % 1440));
        },
      ),
    ),
    const SizedBox(width: AppSpace.xs),
    Expanded(
      child: _Box(
        key: const ValueKey('recurrence.to'),
        icon: Icons.schedule_rounded,
        label: 'cal_recur_to'.tr,
        value: AppTime.clockMinutes(r.endTime ?? 0),
        onTap: () async {
          final m = await _time(r.endTime ?? 0);
          if (m != null) _set(r.copyWith(endTime: m));
        },
      ),
    ),
  ]);

  /// "After [–] n [+] times" (1..365).
  Widget _countRow(BuildContext context, RecurrenceRule r) {
    final c = context.colors;
    final n = r.count ?? 1;
    return Row(children: [
      Flexible(child: Text('cal_recur_after'.tr, style: appText(14, w: FontWeight.w600, c: c.textDark))),
      IconButton(
        key: const ValueKey('recurrence.count_down'),
        tooltip: 'cal_recur_less'.tr,
        onPressed: n > 1 ? () => _set(r.copyWith(count: n - 1)) : null,
        icon: const Icon(Icons.remove_circle_outline_rounded),
      ),
      Text('$n', key: const ValueKey('recurrence.count'), style: appText(16, w: FontWeight.w800, c: c.textDark)),
      IconButton(
        key: const ValueKey('recurrence.count_up'),
        tooltip: 'cal_recur_more'.tr,
        onPressed: n < 365 ? () => _set(r.copyWith(count: n + 1)) : null,
        icon: const Icon(Icons.add_circle_outline_rounded),
      ),
      Flexible(
        child: Text(countText(n, ar1: 'مرة', ar2: 'مرتين', arFew: 'مرات', arMany: 'مرة', en1: 'time', en: 'times'),
            style: appText(14, c: c.textMedium)),
      ),
    ]);
  }

  Widget _intervalRow(BuildContext context, RecurrenceRule r) {
    final c = context.colors;
    final n = r.interval;
    // the step on one line, its unit under it: a narrow phone at a large text size keeps both readable
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
      Flexible(child: Text('cal_recur_every'.tr, style: appText(14, w: FontWeight.w600, c: c.textDark))),
      IconButton(
        key: const ValueKey('recurrence.interval_down'),
        tooltip: 'cal_recur_less'.tr,
        onPressed: n > 1 ? () => _set(r.copyWith(interval: n - 1)) : null,
        icon: const Icon(Icons.remove_circle_outline_rounded),
      ),
      Text('$n', key: const ValueKey('recurrence.interval'), style: appText(16, w: FontWeight.w800, c: c.textDark)),
      IconButton(
        key: const ValueKey('recurrence.interval_up'),
        tooltip: 'cal_recur_more'.tr,
        onPressed: n < 30 ? () => _set(r.copyWith(interval: n + 1)) : null,
        icon: const Icon(Icons.add_circle_outline_rounded),
      ),
      ]),
      AppDropdown<RecurrenceUnit>(
          key: const ValueKey('recurrence.unit'),
          value: r.unit,
          items: [
            DropdownMenuItem(
                value: RecurrenceUnit.days,
                child: Text(countText(n, ar1: 'يوم', ar2: 'يومين', arFew: 'أيام', arMany: 'يوم', en1: 'day', en: 'days'))),
            DropdownMenuItem(
                value: RecurrenceUnit.weeks,
                child: Text(countText(n, ar1: 'أسبوع', ar2: 'أسبوعين', arFew: 'أسابيع', arMany: 'أسبوع', en1: 'week', en: 'weeks'))),
          ],
          onChanged: (u) {
            if (u == null || u == r.unit) return;
            _set(u == RecurrenceUnit.weeks
                ? r.copyWith(weekdays: [recurrenceWeekdayOf(r.startDate)], skipWeekdays: const [])
                : r.copyWith(weekdays: const []));
          },
        ),
    ]);
  }
}

/// The seven weekday chips in the locale's order ([recurrenceWeekOrder]).
class _WeekdayChips extends StatelessWidget {
  const _WeekdayChips({required this.keyPrefix, required this.selected, required this.onToggle});
  final String keyPrefix;
  final List<int> selected;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final d in recurrenceWeekOrder())
          AppChoiceChip(
            key: ValueKey('$keyPrefix.$d'),
            label: recurrenceDayName(d),
            selected: selected.contains(d),
            onTap: () => onToggle(d),
          ),
      ]);
}

/// The end of a rule that ends, in one line: «8 أسابيع · 16 حصة · آخر حصة الاثنين 24 مارس» (the weeks are the
/// calendar weeks from the first class to the last one). Without a last date (no count, no end): the count alone.
String recurrenceEndLine(RecurrenceRule r) {
  final n = r.count ?? 0;
  final first = r.firstDate(), last = r.lastDate();
  final classes = countText(n, ar1: 'حصة وحدة', ar2: 'حصتين', arFew: '{n} حصص', arMany: '{n} حصة', en1: '1 class', en: '{n} classes');
  if (first == null || last == null) return classes;
  int days(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day, 12).difference(DateTime.utc(a.year, a.month, a.day, 12)).inDays;
  final weeks = days(first, last) ~/ 7 + 1;
  return [
    countText(weeks, ar1: 'أسبوع واحد', ar2: 'أسبوعين', arFew: '{n} أسابيع', arMany: '{n} أسبوع', en1: '1 week', en: '{n} weeks'),
    if (n > 0) classes,
    'w29d_last_class'.tr.replaceAll('{d}', AppTime.wall(last, pattern: 'EEE d MMM')),
  ].join(' · ');
}

/// One weekday of a weekly rule with its own time: «السبت · من 5:00 م إلى 7:00 م». Tapping it asks for the start;
/// the end follows the length. [onTap] null: read-only.
class RecurrenceDayTimeRow extends StatelessWidget {
  const RecurrenceDayTimeRow({super.key, required this.day, required this.start, required this.minutes, this.onTap, this.error});

  /// Wire weekday (0 = Monday).
  final int day;

  /// Minutes after midnight, and the class length in minutes.
  final int start, minutes;
  final VoidCallback? onTap;

  /// Why this time cannot be used (it clashes with another package's), said under the row.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = recurrenceDayName(day);
    final range = 'w29d_from_to'.tr.replaceAll('{a}', AppTime.clockMinutes(start)).replaceAll('{b}', AppTime.clockMinutes(start + minutes));
    final row = Semantics(
      button: onTap != null,
      label: '$name، $range',
      hint: onTap == null ? null : 'w29d_change_time'.tr,
      excludeSemantics: true,
      child: Material(
        color: c.inputBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: error == null ? BorderSide.none : BorderSide(color: c.danger, width: AppBorder.strong),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.control),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: Row(children: [
                Icon(Icons.schedule_rounded, size: AppIconSize.md, color: c.primary),
                const SizedBox(width: AppSpace.xs),
                // the day keeps its name whole; its time reads right after it (never across a wide row) and wraps at a
                // large text size
                Text(name, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(range, key: ValueKey('recurrence.day_time.$day.range'), textAlign: TextAlign.start, style: AppType.body(context).copyWith(color: c.textMedium)),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: AppSpace.xs),
                  Icon(Icons.edit_outlined, size: AppIconSize.sm, color: c.textLight),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
    if (error == null) return row;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      row,
      const SizedBox(height: AppSpace.xxs),
      Text(error!, key: ValueKey('recurrence.day_error.$day'), style: AppType.meta(context).copyWith(color: c.danger)),
    ]);
  }
}

/// A tappable value well (a date, a clock) in the field look.
class _Box extends StatelessWidget {
  const _Box({super.key, required this.icon, required this.label, required this.value, this.onTap, this.label2, this.wrap = false});
  final IconData icon;
  final String label, value;

  /// Replaces [label] when set; [wrap]: the value may take two lines (a long end line on a narrow phone).
  final String? label2;
  final bool wrap;

  /// Null: a read-only value (no ink, no button semantics).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.inputBg,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(children: [
              Icon(icon, size: AppIconSize.md, color: c.primary),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(label2 ?? label, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(11, c: c.textLight)),
                  Text(value, maxLines: wrap ? 3 : 1, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w700, c: c.textDark)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "n minutes before" in the open language (0 = at the start).
String recurrenceReminderLabel(int minutes) {
  if (minutes <= 0) return 'cal_recur_remind_at_start'.tr;
  if (minutes % 1440 == 0) {
    return countText(minutes ~/ 1440,
        ar1: 'قبلها بيوم', ar2: 'قبلها بيومين', arFew: 'قبلها بـ{n} أيام', arMany: 'قبلها بـ{n} يومًا',
        en1: '1 day before', en: '{n} days before');
  }
  if (minutes % 60 == 0) {
    return countText(minutes ~/ 60,
        ar1: 'قبلها بساعة', ar2: 'قبلها بساعتين', arFew: 'قبلها بـ{n} ساعات', arMany: 'قبلها بـ{n} ساعة',
        en1: '1 hour before', en: '{n} hours before');
  }
  return countText(minutes,
      ar1: 'قبلها بدقيقة', ar2: 'قبلها بدقيقتين', arFew: 'قبلها بـ{n} دقائق', arMany: 'قبلها بـ{n} دقيقة',
      en1: '1 minute before', en: '{n} minutes before');
}

/// The reminder lead time of a meeting or a series (default 15 minutes).
class RecurrenceReminderField extends StatelessWidget {
  const RecurrenceReminderField({super.key, required this.minutes, required this.onChanged});
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final choices = {...recurrenceReminderChoices, minutes}.toList()..sort();
    return AppDropdown<int>(
      key: const ValueKey('recurrence.reminder'),
      value: minutes,
      decoration: InputDecoration(labelText: 'cal_recur_reminder'.tr, prefixIcon: const Icon(Icons.notifications_active_rounded)),
      items: [for (final m in choices) DropdownMenuItem(value: m, child: Text(recurrenceReminderLabel(m)))],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}
