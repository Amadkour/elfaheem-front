// lib/features/home/student/schedule/day_card.dart — "Today's plan" on the student home (home v2).
//
//   StudentDayCard   the planner's day (day_planner.dart) from plain values: it reads what the student set on this
//                    device (DayPlanStore: done marks, conflict choices, daily hours), plans the day and draws it.
//   DayCardView      the drawing alone (plain values in, callbacks out; this is what the layout harness tests).
//
// One card: a head on the hero colour (the ring of done time, the counts, "Change hours") over the day's lines.
// A line says its state by shape, words and colour together, never colour alone:
//   done       a filled check, the title struck through, the "Done" tag;
//   now        the accent frame, the "Now" pill with its dot, the "Start" button (one line at most);
//   upcoming   an empty box and a chevron.
// The box at the start of a line is its own 48 px button (mark done / not done); the rest of the line opens the
// lesson, the event or the games. A conflict is one line with the recommended option and its reason; a tap lists
// every option. The planner never moves a fixed event.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf, courseToneKeyOf;

import 'day_plan_data.dart';
import 'day_planner.dart';

enum DayLineState { done, now, next }

/// Each line's state: done by the student's mark or, for a fixed event, once it ended; "now" is the fixed event
/// running at [now], else the first line not done (a fixed event that has not started is never "now"). Pure.
List<DayLineState> dayLineStates(List<PlanItem> items, Set<String> done, DateTime now) {
  final out = <DayLineState>[
    for (final i in items)
      done.contains(planItemKey(i)) || (i.isFixed && i.end != null && !i.end!.isAfter(now)) ? DayLineState.done : DayLineState.next,
  ];
  var at = -1;
  for (var k = 0; k < items.length; k++) {
    final i = items[k];
    if (out[k] == DayLineState.next && i.isFixed && i.start != null && !i.start!.isAfter(now)) at = k;
  }
  if (at < 0) {
    for (var k = 0; k < items.length; k++) {
      if (out[k] == DayLineState.next && !items[k].isFixed) {
        at = k;
        break;
      }
    }
  }
  if (at >= 0) out[at] = DayLineState.now;
  return out;
}

/// "30 min" under an hour, "1:30 h" from one.
String planMinutesText(int m) {
  if (m < 60) return '${appDigits('$m')} ${'hv2_min'.tr}';
  return '${appDigits('${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}')} ${'hv2_hour'.tr}';
}

String planHoursText(int minutes) {
  final h = minutes ~/ 60;
  return countText(h, ar1: 'ساعة واحدة', ar2: 'ساعتان', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours');
}

String _reasonText(PlanReason r) => switch (r.code) {
      PlanReasonCode.examFirst => 'hv2_r_exam_first'.tr,
      PlanReasonCode.liveFirst => 'hv2_r_live_first'.tr,
      PlanReasonCode.startsFirst => 'hv2_r_starts_first'.tr,
      PlanReasonCode.noRoom => 'hv2_r_no_room'.tr,
      PlanReasonCode.examSoon => () {
          final days = countText(r.days, ar1: 'يوم واحد', ar2: 'يومين', arFew: '{n} أيام', arMany: '{n} يومًا', en1: '1 day', en: '{n} days');
          final left = countText(r.units, ar1: 'درس واحد', ar2: 'درسان', arFew: '{n} دروس', arMany: '{n} درسًا', en1: '1 lesson', en: '{n} lessons');
          return AppConfig.lang == 'ar' ? 'الامتحان بعد $days والمتبقي $left' : 'the exam is in $days and $left are left';
        }(),
    };

/// Whether the day holds anything but play time at the default budget: a fixed event, a lesson or an open
/// conflict. The home draws no day card otherwise (a day of games alone is not a plan).
bool dayPlanHasWork(DayPlanData data) {
  final plan = generateSchedule(data.input, data.input.today);
  return plan.conflicts.isNotEmpty || plan.items.any((i) => i.kind != PlanKind.game);
}

/// The card over the planner: see the file header.
class StudentDayCard extends StatefulWidget {
  const StudentDayCard({
    super.key,
    required this.data,
    required this.now,
    required this.store,
    this.onOpenCourse,
    this.onOpenEvent,
    this.onGames,
    this.onSchedule,
    this.onBudget,
  });

  final DayPlanData data;

  /// UTC.
  final DateTime now;
  final DayPlanStore store;
  final ValueChanged<int>? onOpenCourse;

  /// A fixed event or an exam, by its id (the home's event key).
  final ValueChanged<String>? onOpenEvent;
  final VoidCallback? onGames, onSchedule;

  /// Keeps the picked budget (minutes) on the account; true when the server took it. Null: this device only.
  final Future<bool> Function(int minutes)? onBudget;

  @override
  State<StudentDayCard> createState() => _StudentDayCardState();
}

class _StudentDayCardState extends State<StudentDayCard> {
  DayPlanPrefs _prefs = const DayPlanPrefs();

  String get _day => planDayKey(widget.data.input.today);

  @override
  void initState() {
    super.initState();
    widget.store.load().then((p) {
      if (!mounted) return;
      final server = widget.data.serverBudget;
      // the account's budget wins, unless a change made here has not reached it yet
      final q = p.dirty || server == null ? p : p.copyWith(budget: server.clamp(kPlanMinSlot, kPlanMaxBudget));
      setState(() => _prefs = q.onDay(_day));
      if (q.dirty) _pushBudget(q.budget);
    });
  }

  void _set(DayPlanPrefs p) {
    setState(() => _prefs = p);
    widget.store.save(p);
  }

  SchedulePlan _plan() {
    final i = widget.data.input;
    return generateSchedule(
      ScheduleInput(
        today: i.today,
        budgetMinutes: _prefs.budget,
        fixed: i.fixed,
        courses: i.courses,
        exams: i.exams,
        continueCourseId: i.continueCourseId,
        gamesCapMinutes: i.gamesCapMinutes,
        gamesDoneToday: i.gamesDoneToday,
        choices: _prefs.choices,
      ),
      i.today,
    );
  }

  Future<void> _pickHours() async {
    final picked = await showAppPickSheet<int>(
      context,
      title: 'hv2_pick_hours'.tr,
      options: {for (final m in kPlanBudgetChoices) m: planHoursText(m)},
      current: _prefs.budget,
    );
    if (picked == null || picked == _prefs.budget) return;
    _set(_prefs.copyWith(budget: picked, dirty: widget.onBudget != null));
    _pushBudget(picked);
  }

  Future<void> _pushBudget(int minutes) async {
    final push = widget.onBudget;
    if (push == null) return;
    var ok = false;
    try {
      ok = await push(minutes);
    } catch (_) {/* offline: it stays dirty and goes with the next home load */}
    if (ok && mounted && _prefs.budget == minutes) _set(_prefs.copyWith(dirty: false));
  }

  Future<void> _resolve(SchedulePlan plan, PlanConflict conflict) async {
    final picked = await showAppSheet<String>(context, (ctx) => _ConflictSheet(plan: plan, conflict: conflict, titles: _titles(plan)));
    if (picked != null) _set(_prefs.copyWith(choices: {..._prefs.choices, conflict.id: picked}));
  }

  Map<String, String> _titles(SchedulePlan plan) => {
        for (final f in widget.data.input.fixed) f.id: f.title,
        for (final e in widget.data.input.exams) e.id: e.title,
      };

  @override
  Widget build(BuildContext context) {
    final plan = _plan();
    final prefs = _prefs.onDay(_day);
    return DayCardView(
      plan: plan,
      done: prefs.done,
      now: AppTime.toZone(widget.now),
      startsUtc: widget.data.startsUtc,
      titles: _titles(plan),
      open: {for (final c in plan.conflicts) if (!prefs.choices.containsKey(c.id)) c},
      onToggle: (i) {
        final k = planItemKey(i);
        final next = {...prefs.done};
        next.contains(k) ? next.remove(k) : next.add(k);
        _set(prefs.copyWith(done: next));
      },
      onOpen: (i) => switch (i.kind) {
        PlanKind.game => widget.onGames?.call(),
        PlanKind.lesson => i.courseId == null ? null : widget.onOpenCourse?.call(i.courseId!),
        _ => i.refId == null ? null : widget.onOpenEvent?.call(i.refId!),
      },
      onHours: _pickHours,
      onConflict: (c) => _resolve(plan, c),
      onSchedule: widget.onSchedule,
    );
  }
}

/// The card's drawing (plain values).
class DayCardView extends StatelessWidget {
  const DayCardView({
    super.key,
    required this.plan,
    required this.done,
    required this.now,
    this.startsUtc = const {},
    this.titles = const {},
    this.open = const {},
    this.onToggle,
    this.onOpen,
    this.onHours,
    this.onConflict,
    this.onSchedule,
  });

  final SchedulePlan plan;
  final Set<String> done;

  /// The platform zone's wall time (the planner's clock).
  final DateTime now;
  final Map<String, DateTime> startsUtc;

  /// A fixed event's title by its id (the conflict lines name them).
  final Map<String, String> titles;

  /// The conflicts still waiting for an answer.
  final Set<PlanConflict> open;
  final ValueChanged<PlanItem>? onToggle, onOpen;
  final VoidCallback? onHours, onSchedule;
  final ValueChanged<PlanConflict>? onConflict;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final states = dayLineStates(plan.items, done, now);
    final doneMin = [for (final (k, i) in plan.items.indexed) if (states[k] == DayLineState.done) i.minutes].fold(0, (a, b) => a + b);
    int count(DayLineState s) => states.where((x) => x == s).length;
    final phone = MediaQuery.sizeOf(context).width < 700;
    final radius = BorderRadius.circular(phone ? StuHome.cardRadiusPhone : StuHome.cardRadiusWide);
    final pad = phone ? AppSpace.sm : AppSpace.md;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: radius,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          // ── the head, on the hero colour
          ColoredBox(
            color: c.blockForest,
            child: Padding(
              padding: EdgeInsets.all(phone ? StuHome.cardPadPhone : StuHome.cardPadWide),
              child: Row(children: [
                _Ring(done: doneMin, budget: plan.budgetMinutes),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpace.xs,
                      children: [
                        Semantics(
                          header: true,
                          child: Text('hv2_day_title'.tr, style: StuHomeType.cardTitle(context).copyWith(color: c.heroInk)),
                        ),
                        if (onHours != null) _HoursButton(onTap: onHours!),
                      ],
                    ),
                    const SizedBox(height: AppSpace.xxs),
                    Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, children: [
                      _Count(color: c.success, text: '${appDigits('${count(DayLineState.done)}')} ${'hv2_day_done'.tr}', dotOn: c.blockForest),
                      _Count(color: c.kit.hot, text: '${appDigits('${count(DayLineState.now)}')} ${'hv2_day_now'.tr}', dotOn: c.blockForest),
                      _Count(color: c.heroInk, text: '${appDigits('${count(DayLineState.next)}')} ${'hv2_day_next'.tr}', dotOn: c.blockForest),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
          // ── the day
          Padding(
            padding: EdgeInsets.all(pad),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (plan.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                  child: Text('hv2_day_empty'.tr, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
                ),
              for (final (k, i) in plan.items.indexed) ...[
                if (k > 0) const SizedBox(height: AppSpace.xs),
                _Line(
                  item: i,
                  state: states[k],
                  startUtc: i.refId == null ? null : startsUtc[i.refId],
                  onToggle: onToggle == null ? null : () => onToggle!(i),
                  onOpen: onOpen == null ? null : () => onOpen!(i),
                ),
              ],
              for (final x in open) ...[
                const SizedBox(height: AppSpace.xs),
                _ConflictLine(conflict: x, titles: titles, onTap: onConflict == null ? null : () => onConflict!(x)),
              ],
              for (final w in plan.warnings) ...[
                const SizedBox(height: AppSpace.xs),
                Text(
                  switch (w.code) {
                    PlanWarningCode.fixedOverBudget => 'hv2_w_fixed_over'.tr,
                    PlanWarningCode.examToday => 'hv2_w_exam_today'.tr,
                    PlanWarningCode.examShort => 'hv2_w_exam_short'.tr,
                  },
                  style: StuHomeType.meta(context).copyWith(color: c.textMedium),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _HoursButton extends StatelessWidget {
  const _HoursButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      key: const ValueKey('home.day.hours'),
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            decoration: ShapeDecoration(shape: StadiumBorder(side: BorderSide(color: c.heroGlassBorder))),
            child: Text('hv2_day_hours'.tr, maxLines: 1, style: StuHomeType.tag(context).copyWith(color: c.heroInk)),
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.color, required this.text, required this.dotOn});
  final Color color, dotOn;
  final String text;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSpace.hair))),
        const SizedBox(width: AppSpace.xxs),
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.meta(context).copyWith(color: context.colors.heroInkMuted))),
      ]);
}

/// The ring of the day: the done time over the budget, the figure in its middle.
class _Ring extends StatelessWidget {
  const _Ring({required this.done, required this.budget});
  final int done, budget;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = '${planMinutesText(done)} ${'hv2_day_of'.tr} ${planHoursText(budget)}';
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: SizedBox(
          width: StuHome.dayRing,
          height: StuHome.dayRing,
          child: CustomPaint(
            painter: _RingPainter(budget <= 0 ? 0 : (done / budget).clamp(0, 1).toDouble(), c.heroInk.withValues(alpha: .18), c.kit.hot),
            child: Padding(
              padding: const EdgeInsets.all(StuHome.dayRingStroke + AppSpace.xxs),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(appDigits('${done ~/ 60}:${(done % 60).toString().padLeft(2, '0')}'),
                      maxLines: 1, style: StuHomeType.agendaTime(context).copyWith(color: c.heroInk)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${'hv2_day_of'.tr} ${planHoursText(budget)}',
                      maxLines: 1, style: StuHomeType.ribbon(context).copyWith(color: c.heroInkMuted)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.part, this.track, this.fill);
  final double part;
  final Color track, fill;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(StuHome.dayRingStroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = StuHome.dayRingStroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = track);
    if (part > 0) canvas.drawArc(r, -math.pi / 2, math.pi * 2 * part, false, p..color = fill);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.part != part || old.track != track || old.fill != fill;
}

/// One line of the day.
class _Line extends StatelessWidget {
  const _Line({required this.item, required this.state, this.startUtc, this.onToggle, this.onOpen});

  final PlanItem item;
  final DayLineState state;
  final DateTime? startUtc;
  final VoidCallback? onToggle, onOpen;

  String _title() => item.kind == PlanKind.game ? 'hv2_day_game'.tr : item.title;

  String _note() => switch (item.kind) {
        PlanKind.game => 'hv2_day_game_sub'.tr,
        PlanKind.exam => 'hv2_day_exam'.tr,
        PlanKind.live => 'hv2_day_live'.tr,
        PlanKind.meeting => 'hv2_day_meeting'.tr,
        PlanKind.lesson => item.isContinue
            ? 'hv2_day_continue'.tr
            : item.forExamId != null
                ? 'hv2_day_for_exam'.tr
                : (item.subtitle ?? ''),
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDone = state == DayLineState.done, isNow = state == DayLineState.now;
    final hot = c.kit.hot;
    final title = _title();
    final subject = c.kit.subject(courseToneKeyOf(courseSubjectKeyOf(title), seed: '${item.courseId ?? title}')).tone.color;
    final sub = [if (startUtc != null) AppTime.time(startUtc!), planMinutesText(item.minutes), if (_note().isNotEmpty) _note()].join(' · ');
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.nav),
      side: BorderSide(color: isNow ? hot : (isDone ? c.successTint : c.divider), width: StuHome.dayLineEdge),
    );
    final stateWord = isDone ? 'hv2_day_tag_done'.tr : (isNow ? 'hv2_day_now'.tr : 'hv2_day_next'.tr);
    return Material(
      color: isNow ? Color.alphaBlend(hot.withValues(alpha: .10), c.cardBg) : (isDone ? Color.alphaBlend(c.successTint, c.cardBg) : c.cardBg),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: Row(children: [
        // the box: its own button
        Semantics(
          button: true,
          checked: isDone,
          label: '${(isDone ? 'hv2_day_unmark' : 'hv2_day_mark').tr}: $title',
          child: InkWell(
            key: ValueKey('home.day.box.${planItemKey(item)}'),
            onTap: onToggle,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: AppTouch.min,
              height: AppTouch.min,
              child: Center(
                child: ExcludeSemantics(
                  child: AnimatedContainer(
                    duration: AppMotion.of(context).fast,
                    width: StuHome.dayBox,
                    height: StuHome.dayBox,
                    decoration: BoxDecoration(
                      color: isDone ? c.success : c.cardBg,
                      borderRadius: BorderRadius.circular(AppSpace.xs),
                      border: Border.all(color: isDone ? c.success : (isNow ? hot : c.controlEdge), width: 2),
                    ),
                    child: isDone ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: appInkOnFill(context, c.success)) : null,
                  ),
                ),
              ),
            ),
          ),
        ),
        // the rest: opens it
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              button: onOpen != null,
              label: '$title, $sub, $stateWord',
              child: InkWell(
                onTap: onOpen,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.primary),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpace.sm, top: AppSpace.xs, bottom: AppSpace.xs),
                    child: ExcludeSemantics(
                      child: IntrinsicHeight(
                        child: Row(children: [
                          Container(
                            width: StuHome.agendaBarW,
                            margin: const EdgeInsets.symmetric(vertical: AppSpace.hair),
                            decoration: BoxDecoration(color: isDone ? c.divider : subject, borderRadius: BorderRadius.circular(StuHome.agendaBarRadius)),
                          ),
                          const SizedBox(width: AppSpace.xs),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                              Text(title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: StuHomeType.agendaTitle(context).copyWith(
                                    color: isDone ? c.textMedium : c.textDark,
                                    decoration: isDone ? TextDecoration.lineThrough : null,
                                    decorationColor: c.textLight,
                                  )),
                              const SizedBox(height: AppSpace.hair),
                              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xxs, runSpacing: AppSpace.hair, children: [
                                if (isNow) const _NowPill(),
                                Text(sub, style: StuHomeType.agendaSub(context).copyWith(color: c.textMedium)),
                              ]),
                            ]),
                          ),
                          const SizedBox(width: AppSpace.xs),
                          if (isDone)
                            ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: StuHome.dayTagMax),
                                child: _Tag(text: 'hv2_day_tag_done'.tr, fill: Color.alphaBlend(c.success.withValues(alpha: .18), c.cardBg), ink: c.textDark))
                          else if (isNow)
                            ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: StuHome.dayTagMax), child: _Tag(text: 'hv2_day_start'.tr, fill: hot, ink: c.kit.hotFg, strong: true))
                          else
                            Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.fill, required this.ink, this.strong = false});
  final String text;
  final Color fill, ink;
  final bool strong;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: strong ? AppSpace.sm : AppSpace.xs, vertical: strong ? AppSpace.xs : AppSpace.xxs),
        decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: (strong ? StuHomeType.verb(context) : StuHomeType.tag(context)).copyWith(color: ink)),
      );
}

/// "Now", with a dot that breathes (still under Reduce motion).
class _NowPill extends StatefulWidget {
  const _NowPill();
  @override
  State<_NowPill> createState() => _NowPillState();
}

class _NowPillState extends State<_NowPill> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: StuHome.dayDotPeriod);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    syncMotionLoop(context, _c, reverse: true);
    final c = context.colors;
    final fill = Color.alphaBlend(c.kit.hot.withValues(alpha: .28), c.cardBg);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        FadeTransition(
          opacity: Tween<double>(begin: .35, end: 1).animate(_c),
          child: Container(width: 6, height: 6, decoration: BoxDecoration(color: c.danger, shape: BoxShape.circle)),
        ),
        const SizedBox(width: AppSpace.xxs),
        Flexible(child: Text('hv2_day_now'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.tag(context).copyWith(color: c.textDark))),
      ]),
    );
  }
}

String _conflictText(PlanConflict x, Map<String, String> titles) {
  final rec = x.recommended;
  final head = x.kind == PlanConflictKind.overlap ? 'hv2_conf_overlap'.tr : 'hv2_conf_tight'.tr;
  return '$head ${'hv2_rec'.tr}: ${_optionText(rec, titles)}${rec.reason == null ? '' : '، ${_reasonText(rec.reason!)}'}';
}

String _optionText(PlanOption o, Map<String, String> titles) => switch (o.kind) {
      PlanOptionKind.attend => '${'hv2_o_attend'.tr} ${titles[o.refId] ?? ''}'.trim(),
      PlanOptionKind.raise => '${'hv2_o_raise'.tr} ${planMinutesText(o.minutes)} ${'hv2_o_raise_each'.tr}',
      PlanOptionKind.keep => 'hv2_o_keep'.tr,
    };

class _ConflictLine extends StatelessWidget {
  const _ConflictLine({required this.conflict, required this.titles, this.onTap});
  final PlanConflict conflict;
  final Map<String, String> titles;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hot = c.kit.hot;
    return Material(
      color: Color.alphaBlend(hot.withValues(alpha: .08), c.cardBg),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.nav), side: BorderSide(color: hot.withValues(alpha: .45))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('home.day.conflict.${conflict.id}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            child: Row(children: [
              Icon(Icons.error_outline_rounded, size: AppIconSize.md, color: c.textDark),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(_conflictText(conflict, titles), style: StuHomeType.agendaSub(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700))),
              Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textMedium),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Every option of a conflict; the recommended one first, tagged, with its one-line reason.
class _ConflictSheet extends StatelessWidget {
  const _ConflictSheet({required this.plan, required this.conflict, required this.titles});
  final SchedulePlan plan;
  final PlanConflict conflict;
  final Map<String, String> titles;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final options = [...conflict.options]..sort((a, b) => (b.recommended ? 1 : 0) - (a.recommended ? 1 : 0));
    return Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(
          header: true,
          child: Text((conflict.kind == PlanConflictKind.overlap ? 'hv2_conf_overlap' : 'hv2_conf_tight').tr, style: AppType.section(context)),
        ),
        const SizedBox(height: AppSpace.sm),
        for (final o in options) ...[
          AppCard(
            key: ValueKey('home.day.option.${o.id}'),
            variant: o.recommended ? AppCardVariant.tint : AppCardVariant.raised,
            onTap: () async => Navigator.of(context).pop(o.id),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(_optionText(o, titles), style: AppType.tileTitle(context).copyWith(color: c.textDark)),
                  if (o.reason != null)
                    Text(_reasonText(o.reason!), style: AppType.meta(context).copyWith(color: c.textMedium)),
                ]),
              ),
              if (o.recommended) ...[
                const SizedBox(width: AppSpace.xs),
                _Tag(text: 'hv2_rec'.tr, fill: c.kit.hot, ink: c.kit.hotFg),
              ],
            ]),
          ),
          const SizedBox(height: AppSpace.xs),
        ],
      ]),
    );
  }
}
