// lib/features/calendar/calendar_views.dart — the day/week time grid and the month grid of the calendar.
//
// Both are pure views over a list of CalEvent: colour per kind, side-by-side overlaps (calLayoutDay), the answer
// marker of meetings, one-date changes (online · substitute · cancelled, struck through), live rooms, exam-window
// pauses (a strip under the day headers / a tinted month cell), a "now" line, tap a free slot to add, drag your own
// meetings to move them (long-press on touch, plain drag with a mouse). The schedule page (schedule_page.dart) does
// the loading and the conflict checks.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/schedule_parts.dart' show CalLiveDot, calPickFill, calRangeTint, calTeacherTone, calTint;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf;
import 'package:flutter_education_app/config/app_config.dart';

/// Lays [child] out with unbounded height and clips it to the box: text scaled up never throws an overflow.
class _Clip extends StatelessWidget {
  const _Clip({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: OverflowBox(
          alignment: AlignmentDirectional.topStart,
          minHeight: 0,
          maxHeight: double.infinity,
          child: child,
        ),
      );
}

Widget _draggable(CalEvent e, Size size, Widget child) {
  // a closed meeting stays where it happened; a cancelled date of a series is not moved
  if (!e.editable || (e.meetingId == null && !e.recurring) || e.ended || e.cancelled) return child;
  final feedback = Material(
    color: Colors.transparent,
    child: Opacity(opacity: 0.85, child: SizedBox(width: size.width, height: size.height, child: child)),
  );
  final ghost = Opacity(opacity: 0.3, child: child);
  return kIsWeb
      ? Draggable<CalEvent>(data: e, feedback: feedback, childWhenDragging: ghost, child: child)
      : LongPressDraggable<CalEvent>(data: e, feedback: feedback, childWhenDragging: ghost, child: child);
}

/// The coloured block of one event (time grid) or one chip (month grid).
class CalEventBlock extends StatelessWidget {
  const CalEventBlock({super.key, required this.event, this.compact = false, this.height = 60, this.live = false, this.solid = false});
  final CalEvent event;

  /// A student's block (Stu2Schedule `.sd-blk`): the subject's own colour as a fill, two lines in the on-fill ink.
  final bool solid;
  final bool compact;
  final double height;

  /// The room is open right now (a red dot before the title).
  final bool live;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = event;
    if (solid && !compact) return _solidBlock(context);
    final tone = calTeacherTone(context, e);
    if (tone != null) return _teacherBlock(context, tone);
    final struck = e.declined || e.cancelled;
    final muted = struck || e.ended;
    final color = muted ? c.textLight : calEventColor(c, e);
    final pending = e.myStatus == 'pending' || e.myStatus == 'proposed';
    final title = Text(
      e.title,
      maxLines: compact ? 1 : (height > 60 ? 2 : 1),
      overflow: TextOverflow.ellipsis,
      style: appText(compact ? 10 : 11.5, w: FontWeight.w600, c: muted ? c.textMedium : c.textDark).copyWith(
          decoration: struck ? TextDecoration.lineThrough : null, decorationColor: c.textLight, height: 1.2),
    );
    final ch = e.change;
    final markerIcon = e.ended
        ? Icons.task_alt_rounded
        : e.cancelled
        ? Icons.event_busy_rounded
        : (ch != null && ch.online)
            ? Icons.videocam_rounded
            : (ch != null && ch.substitute)
                ? Icons.person_pin_rounded
                : e.recurring
                    ? Icons.repeat_rounded // a date of a repeating meeting (D-1572)
                    : null;
    final marker = live
        ? const CalLiveDot(size: AppSpace.xxs + 2)
        : markerIcon != null
            ? Icon(markerIcon, size: 12, color: e.cancelled ? c.danger : appInk(context, color))
            : e.isMeeting && !e.isOwner && e.myStatus != null && !e.ended
                ? Icon(calStatusIcon(e.myStatus), size: 12, color: calStatusColor(c, e.myStatus))
                : null;
    return Container(
      decoration: BoxDecoration(
        color: calTint(c, color, muted ? 0.05 : (pending ? 0.09 : 0.14)),
        borderRadius: BorderRadius.circular(compact ? AppSpace.xxs + AppSpace.hair : AppRadius.chip - AppSpace.hair),
        border: BorderDirectional(start: BorderSide(color: color, width: compact ? AppBorder.focus + 0.5 : AppSpace.xxs - 1)),
      ),
      padding: EdgeInsetsDirectional.fromSTEB(compact ? 4 : 7, compact ? 1 : 4, 4, 1),
      child: _Clip(
        child: compact
            ? Row(children: [
                if (marker != null) ...[marker, const SizedBox(width: AppSpace.hair)],
                Expanded(child: title),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                LayoutBuilder(
                  // a block squeezed by overlaps (phone week) drops its marker rather than overflow
                  builder: (context, box) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: title),
                    if (marker != null && box.maxWidth > 40)
                      Padding(padding: const EdgeInsetsDirectional.only(start: AppSpace.hair, top: AppSpace.hair), child: marker),
                  ]),
                ),
                if (height > 34)
                  Text('${AppTime.time(e.start)} – ${AppTime.time(e.end)}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(10, w: FontWeight.w600, c: c.textMedium)),
                if (height > 52 && (e.location ?? e.subtitle ?? '').isNotEmpty)
                  Text(e.location ?? e.subtitle ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(10, c: c.textLight)),
                if (height > 70 && e.isOwner && e.counts.isNotEmpty) _Counts(counts: e.counts),
              ]),
      ),
    );
  }
}

extension on CalEventBlock {
  /// Tea2Schedule `.ts-ev`: the kind's tint with its ink on the start edge, the title and the start time; a live class
  /// is filled with the live red.
  Widget _teacherBlock(BuildContext context, KitTone tone) {
    final c = context.colors;
    final e = event;
    final struck = e.declined || e.cancelled;
    final ink = live ? c.onHero : (struck || e.ended ? c.textMedium : tone.ink);
    final style = appText(compact ? 10 : 11.5, w: FontWeight.w700, c: ink).copyWith(height: 1.35, decoration: struck ? TextDecoration.lineThrough : null);
    return Opacity(
      opacity: struck || e.ended ? .6 : 1,
      child: Container(
        padding: EdgeInsetsDirectional.fromSTEB(compact ? AppSpace.xxs : AppSpace.xs - 2, compact ? 1 : AppSpace.xxs, AppSpace.xxs, 1),
        decoration: BoxDecoration(
          color: live ? c.dangerBase : tone.tint,
          borderRadius: BorderRadius.circular(compact ? AppSpace.xxs + 2 : AppRadius.chip - 2),
          border: compact || live ? null : BorderDirectional(start: BorderSide(color: tone.ink, width: AppSpace.xxs - 1)),
        ),
        child: _Clip(
          child: compact
              ? Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)
              : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(e.title, maxLines: height > 48 ? 2 : 1, overflow: TextOverflow.ellipsis, style: style),
                  if (height > 34)
                    Text(AppTime.time(e.start), maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(10, c: live ? c.onHero : c.textMedium)),
                ]),
        ),
      ),
    );
  }

  Widget _solidBlock(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final e = event;
    final tone = e.isMeeting
        ? kit.accent(AppAccent.pink).color
        : e.source == 'exam'
            ? kit.accent(AppAccent.sun).color
            : kit.subject(courseSubjectKeyOf(e.title)).tone.color;
    // white on the colour as the design has it, the dark ink only where white would not read (a yellow exam)
    final ink = tone.computeLuminance() < .36 ? c.onHero : appInkOnFill(context, tone);
    final struck = e.declined || e.cancelled;
    final kind = e.source == 'exam'
        ? 'sa_home_tag_exam'.tr
        : e.isMeeting
            ? (e.isPackageClass ? 'sc2_tag_class' : 'sc2_tag_meeting').tr
            : '';
    final line = [AppTime.time(e.start), if (live) 'sc2_live'.tr else if (kind.isNotEmpty) kind].join(AppConfig.lang == 'ar' ? '، ' : ', ');
    Widget body = Container(
      decoration: BoxDecoration(
        color: tone,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        boxShadow: [BoxShadow(color: tone.withValues(alpha: .35), blurRadius: 14, offset: const Offset(0, 6), spreadRadius: -6)],
        border: live ? Border.all(color: c.cardBg, width: 3) : null,
      ),
      foregroundDecoration: live
          ? BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.chip), border: Border.all(color: kit.live.color, width: 2))
          : null,
      padding: const EdgeInsetsDirectional.fromSTEB(9, 6, 9, 6),
      child: _Clip(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(e.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: appText(12.5, w: FontWeight.w700, c: ink).copyWith(height: 1.3, decoration: struck ? TextDecoration.lineThrough : null)),
          if (height > 34)
            Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(12, c: ink.withValues(alpha: .92)).copyWith(height: 1.3)),
        ]),
      ),
    );
    if (e.ended || struck) body = Opacity(opacity: .55, child: body);
    return body;
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.counts});
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.hair),
      child: Wrap(spacing: 6, children: [
        for (final k in ['accepted', 'pending', 'proposed', 'declined'])
          if ((counts[k] ?? 0) > 0)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(calStatusIcon(k), size: 11, color: calStatusColor(c, k)),
              const SizedBox(width: AppSpace.hair),
              Text('${counts[k]}', style: appText(10, w: FontWeight.w600, c: calStatusColor(c, k))),
            ]),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Day / week time grid
// ═════════════════════════════════════════════════════════════════════════════

class CalTimeGrid extends StatefulWidget {
  const CalTimeGrid({
    super.key,
    required this.days,
    required this.events,
    required this.onTapEvent,
    required this.onTapSlot,
    required this.onMove,
    this.onOpenDay,
    this.now,
    this.hourHeight = 56,
    this.pauses = const [],
    this.isLive,
    this.showHeader = true,
    this.bottomPadding = 0,
    this.solid = false,
    this.hours,
  });

  /// Only these hours, at their full height (no scroll of its own: a page that scrolls as a whole).
  final (int, int)? hours;

  /// Solid subject-coloured blocks (a student's schedule).
  final bool solid;

  final List<DateTime> days; // wall days

  /// Room under the last hour, so a floating button never sits on 23:00 (H10).
  final double bottomPadding;
  final List<CalEvent> events;

  /// Exam windows pausing the weekly classes: a strip under the headers of the days they cover.
  final List<CalPause> pauses;
  final bool Function(CalEvent e)? isLive;

  /// The day headers (a single day under the phone's week strip needs none).
  final bool showHeader;
  final ValueChanged<CalEvent> onTapEvent;
  final ValueChanged<DateTime> onTapSlot; // wall start
  final void Function(CalEvent event, DateTime wallStart) onMove;
  final ValueChanged<DateTime>? onOpenDay;
  final DateTime? now; // wall; null = AppTime now
  final double hourHeight;

  @override
  State<CalTimeGrid> createState() => _CalTimeGridState();
}

class _CalTimeGridState extends State<CalTimeGrid> {
  /// Made at the first layout, when the viewport's height is known: it opens on the focus (calFocusMinute) with no
  /// jump — the next appointment on the 5th hour row of a desktop window, the 3rd on a phone (calFocusOffset).
  ScrollController? _scroll;
  Timer? _tick;
  double _viewport = 0;

  /// The person scrolled: nothing moves the grid by itself any more.
  bool _userScrolled = false;

  /// The offset the grid last focused on (it follows the data until the person scrolls, L14).
  double _focused = 0;

  DateTime get _nowWall => widget.now ?? AppTime.toZone(DateTime.now().toUtc());

  double _focusOffset(double viewport) => widget.hours != null ? widget.hours!.$1 * widget.hourHeight : calFocusOffset(
        calFocusMinute(widget.events, widget.days, _nowWall),
        hourHeight: widget.hourHeight,
        viewport: viewport,
        maxExtent: 24 * widget.hourHeight - viewport,
      );

  ScrollController _controllerFor(double viewport) {
    _viewport = viewport;
    return _scroll ??= () {
      _focused = _focusOffset(viewport);
      return ScrollController(initialScrollOffset: _focused);
    }();
  }

  /// The events arrived or changed after the grid opened (it was still loading, or held another range's data):
  /// follow the focus, unless the person moved the grid.
  @override
  void didUpdateWidget(covariant CalTimeGrid old) {
    super.didUpdateWidget(old);
    if (_scroll == null || (widget.hours == null && (_userScrolled || identical(widget.events, old.events)))) return;
    final target = _focusOffset(_viewport);
    if ((target - _focused).abs() < 1) return;
    _focused = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final s = _scroll;
      if (!mounted || s == null || !s.hasClients || (_userScrolled && widget.hours == null)) return;
      if (widget.hours != null) return s.jumpTo(target.clamp(0.0, s.position.maxScrollExtent));
      s.animateTo(target.clamp(0.0, s.position.maxScrollExtent), duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    });
  }

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = widget.now ?? AppTime.toZone(DateTime.now().toUtc());
    final today = calDay(now);
    final hh = widget.hourHeight;
    return LayoutBuilder(builder: (context, box) {
      const gutter = 52.0;
      final colW = (box.maxWidth - gutter) / widget.days.length;
      final paused = [for (final d in widget.days) widget.pauses.where((p) => p.covers(d)).firstOrNull];
      final strip = paused.any((p) => p != null);
      final hours = widget.hours;
      final viewport = hours != null ? (hours.$2 - hours.$1) * hh : box.maxHeight.isFinite
          ? box.maxHeight - (widget.showHeader ? 59 : 0) - (strip ? 24 : 0)
          : 10 * hh;
      final scroll = _controllerFor(viewport);
      Widget wrap(Widget grid) => hours == null
          ? Expanded(child: grid)
          : SizedBox(height: viewport, child: ScrollConfiguration(behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false), child: grid));
      return Column(mainAxisSize: hours == null ? MainAxisSize.max : MainAxisSize.min, children: [
        // sticky day headers
        if (widget.showHeader)
          Container(
            decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.divider))),
            child: Row(children: [
              const SizedBox(width: gutter),
              for (final d in widget.days)
                SizedBox(
                  width: colW,
                  height: 58,
                  child: InkWell(
                    onTap: widget.onOpenDay == null ? null : () => widget.onOpenDay!(d),
                    child: _DayHead(day: d, today: today),
                  ),
                ),
            ]),
          ),
        if (strip)
          Container(
            height: 24,
            decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.divider))),
            child: Row(children: [
              SizedBox(
                width: gutter,
                child: Center(child: Icon(Icons.pause_circle_rounded, size: 14, color: appInk(context, c.warning))),
              ),
              for (final p in paused)
                SizedBox(
                  width: colW,
                  child: p == null
                      ? null
                      : Container(
                          margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: AlignmentDirectional.centerStart,
                          decoration: BoxDecoration(color: calTint(c, c.warning, 0.16), borderRadius: BorderRadius.circular(5)),
                          child: Text(
                            p.name.isEmpty ? t('امتحانات', 'Exams') : p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appText(9.5, w: FontWeight.w600, c: appInk(context, c.warning)),
                          ),
                        ),
                ),
            ]),
          ),
        wrap(
          ColoredBox(
            color: c.cardBg,
            child: NotificationListener<UserScrollNotification>(
            onNotification: (n) {
              if (n.direction != ScrollDirection.idle) _userScrolled = true;
              return false;
            },
            child: Scrollbar(
            controller: scroll,
            child: SingleChildScrollView(
              controller: scroll,
              physics: hours == null ? null : const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.only(bottom: widget.bottomPadding),
              child: SizedBox(
                height: 24 * hh,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    width: gutter,
                    child: Stack(children: [
                      for (var h = 1; h < 24; h++)
                        PositionedDirectional(
                          top: h * hh - 7,
                          start: 0,
                          end: 4,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: Text(AppTime.clockMinutes(h * 60),
                                textAlign: TextAlign.end, maxLines: 1, style: appText(10, w: FontWeight.w600, c: c.textLight)),
                          ),
                        ),
                    ]),
                  ),
                  for (final d in widget.days)
                    SizedBox(
                      width: colW,
                      child: _DayColumn(
                        day: d,
                        width: colW,
                        hourHeight: hh,
                        events: widget.events,
                        now: d == today ? now : null,
                        onTapEvent: widget.onTapEvent,
                        onTapSlot: widget.onTapSlot,
                        onMove: widget.onMove,
                        isLive: widget.isLive,
                        solid: widget.solid,
                      ),
                    ),
                ]),
              ),
            ),
          ),
          ),
          ),
        ),
      ]);
    });
  }
}

/// A day's column header: the weekday, or Yesterday / Today / Tomorrow for the three days around today (the
/// rolling week opens on them, D-101); a past day is drawn quieter.
class _DayHead extends StatelessWidget {
  const _DayHead({required this.day, required this.today});
  final DateTime day;

  /// Today's wall date.
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final noon = AppTime.fromZone(DateTime(day.year, day.month, day.day, 12));
    final diff = DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    final isToday = diff == 0;
    final label = switch (diff) {
      -1 => t('أمس', 'Yesterday'),
      0 => t('اليوم', 'Today'),
      1 => t('غداً', 'Tomorrow'),
      _ => AppTime.date(noon, pattern: 'EEE'),
    };
    return Opacity(
      opacity: diff < 0 ? 0.6 : 1,
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 1),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: appText(11, w: FontWeight.w600, c: isToday ? appInk(context, c.primary) : c.textLight)),
          const SizedBox(height: 3),
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: isToday ? calPickFill(context) : Colors.transparent, shape: BoxShape.circle),
            child: Text(appDigits('${day.day}'), style: appText(15, w: FontWeight.w600, c: isToday ? context.colors.onHero : c.textDark)),
          ),
        ]),
      ),
    ),
    );
  }
}

class _DayColumn extends StatefulWidget {
  const _DayColumn({
    required this.day,
    required this.width,
    required this.hourHeight,
    required this.events,
    required this.onTapEvent,
    required this.onTapSlot,
    required this.onMove,
    this.now,
    this.isLive,
    this.solid = false,
  });

  final bool solid;
  final DateTime day;
  final double width, hourHeight;
  final List<CalEvent> events;
  final DateTime? now;
  final bool Function(CalEvent e)? isLive;
  final ValueChanged<CalEvent> onTapEvent;
  final ValueChanged<DateTime> onTapSlot;
  final void Function(CalEvent, DateTime) onMove;

  @override
  State<_DayColumn> createState() => _DayColumnState();
}

class _DayColumnState extends State<_DayColumn> {
  final _key = GlobalKey();
  int? _hover; // minutes of the drop preview

  int _minutesAt(Offset global) {
    final box = _key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return 0;
    return calSnap(box.globalToLocal(global).dy, widget.hourHeight);
  }

  DateTime _at(int minutes) => DateTime(widget.day.year, widget.day.month, widget.day.day, minutes ~/ 60, minutes % 60);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hh = widget.hourHeight;
    final placed = calLayoutDay(widget.events, widget.day);
    return DragTarget<CalEvent>(
      onWillAcceptWithDetails: (d) => d.data.editable,
      onMove: (d) {
        final m = _minutesAt(d.offset);
        if (m != _hover) setState(() => _hover = m);
      },
      onLeave: (_) => setState(() => _hover = null),
      onAcceptWithDetails: (d) {
        final m = _minutesAt(d.offset);
        setState(() => _hover = null);
        widget.onMove(d.data, _at(m));
      },
      builder: (context, candidates, _) => GestureDetector(
        key: _key,
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => widget.onTapSlot(_at(calSnap(d.localPosition.dy - hh / 4, hh, step: 30))),
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fill(child: CustomPaint(painter: _GridPainter(hh, c.divider, widget.now != null ? calRangeTint(context).withValues(alpha: 0.45) : null))),
          if (_hover != null && candidates.isNotEmpty)
            Positioned(
              top: _hover! / 60 * hh,
              left: 2,
              right: 2,
              height: (candidates.first!.duration.inMinutes / 60 * hh).clamp(16, 24 * hh),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.primaryFill.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: c.primary, width: 1.5),
                ),
                child: _Clip(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Text(AppTime.clockMinutes(_hover!), maxLines: 1, style: appText(10, w: FontWeight.w600, c: appInk(context, c.primary))),
                  ),
                ),
              ),
            ),
          for (final p in placed)
            Builder(builder: (context) {
              final w = widget.width - 4;
              final top = p.top / 60 * hh;
              final h = ((p.bottom - p.top) / 60 * hh - 2).clamp(16.0, 24 * hh);
              final left = 1 + w * p.col / p.cols;
              final bw = w / p.cols - 1;
              return PositionedDirectional(
                top: top,
                start: left,
                width: bw,
                height: h,
                child: _draggable(
                  p.event,
                  Size(bw, h),
                  GestureDetector(
                    onTap: () => widget.onTapEvent(p.event),
                    child: Semantics(
                      button: true,
                      label: p.event.title,
                      child: CalEventBlock(event: p.event, height: h, solid: widget.solid, live: widget.isLive?.call(p.event) ?? false),
                    ),
                  ),
                ),
              );
            }),
          if (widget.now != null)
            Positioned(
              top: (widget.now!.hour * 60 + widget.now!.minute) / 60 * hh - 1,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Row(children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: c.danger, shape: BoxShape.circle)),
                  Expanded(child: Container(height: 2, color: c.danger)),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.hh, this.line, this.fill);
  final double hh;
  final Color line;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (fill != null) canvas.drawRect(Offset.zero & size, Paint()..color = fill!);
    final p = Paint()
      ..color = line
      ..strokeWidth = 1;
    final half = Paint()
      ..color = line.withValues(alpha: line.a * 0.45)
      ..strokeWidth = 1;
    for (var h = 0; h < 24; h++) {
      canvas.drawLine(Offset(0, h * hh), Offset(size.width, h * hh), p);
      canvas.drawLine(Offset(0, h * hh + hh / 2), Offset(size.width, h * hh + hh / 2), half);
    }
    canvas.drawLine(const Offset(0, 0), Offset(0, size.height), p);
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.hh != hh || old.line != line || old.fill != fill;
}

// ═════════════════════════════════════════════════════════════════════════════
//  Month grid
// ═════════════════════════════════════════════════════════════════════════════

class CalMonthGrid extends StatelessWidget {
  const CalMonthGrid({
    super.key,
    required this.month,
    required this.days,
    required this.events,
    required this.onTapDay,
    required this.onTapEvent,
    required this.onMove,
    this.now,
    this.pauses = const [],
    this.selected,
  });

  /// The picked day (its events are listed under the grid); null: a tap opens the day.
  final DateTime? selected;

  final DateTime month;
  final List<DateTime> days; // 42
  final List<CalEvent> events;
  final List<CalPause> pauses;
  final ValueChanged<DateTime> onTapDay;
  final ValueChanged<CalEvent> onTapEvent;
  final void Function(CalEvent event, DateTime wallStart) onMove;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final today = calDay(now ?? AppTime.toZone(DateTime.now().toUtc()));
    return LayoutBuilder(builder: (context, box) {
      final colW = box.maxWidth / 7;
      final avail = box.maxHeight - 28;
      final cellH = (avail / 6).clamp(76.0, 160.0);
      final dense = colW < 76;
      final grid = Column(children: [
        for (var r = 0; r < 6; r++)
          SizedBox(
            height: cellH,
            child: Row(children: [
              for (var k = 0; k < 7; k++)
                SizedBox(
                  width: colW,
                  child: _MonthCell(
                    day: days[r * 7 + k],
                    inMonth: days[r * 7 + k].month == month.month,
                    today: days[r * 7 + k] == today,
                    paused: pauses.where((p) => p.covers(days[r * 7 + k])).firstOrNull,
                    events: calEventsOnDay(events, days[r * 7 + k]),
                    height: cellH,
                    dense: dense,
                    onTapDay: onTapDay,
                    selected: days[r * 7 + k] == selected,
                    onTapEvent: onTapEvent,
                    onMove: onMove,
                  ),
                ),
            ]),
          ),
      ]);
      return Column(children: [
        Container(
          height: 28,
          decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.divider))),
          child: Row(children: [
            for (var k = 0; k < 7; k++)
              SizedBox(
                width: colW,
                child: Center(
                  child: Text(AppTime.date(AppTime.fromZone(DateTime(days[k].year, days[k].month, days[k].day, 12)), pattern: 'EEE'),
                      maxLines: 1, overflow: TextOverflow.clip, style: appText(11, w: FontWeight.w600, c: c.textLight)),
                ),
              ),
          ]),
        ),
        Expanded(child: 6 * cellH > avail + 0.5 ? SingleChildScrollView(child: grid) : grid),
      ]);
    });
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.day,
    required this.inMonth,
    required this.today,
    required this.events,
    required this.height,
    required this.dense,
    required this.onTapDay,
    required this.onTapEvent,
    required this.onMove,
    this.paused,
    this.selected = false,
  });

  final DateTime day;
  final bool inMonth, today, dense, selected;
  final CalPause? paused;
  final List<CalEvent> events;
  final double height;
  final ValueChanged<DateTime> onTapDay;
  final ValueChanged<CalEvent> onTapEvent;
  final void Function(CalEvent, DateTime) onMove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fit = ((height - 30) / 19).floor().clamp(0, 6);
    final shown = events.length > fit ? events.take((fit - 1).clamp(0, fit)).toList() : events;
    final more = events.length - shown.length;
    return DragTarget<CalEvent>(
      onWillAcceptWithDetails: (d) => d.data.editable,
      onAcceptWithDetails: (d) {
        final w = d.data.wallStart;
        onMove(d.data, DateTime(day.year, day.month, day.day, w.hour, w.minute));
      },
      builder: (context, cand, _) => InkWell(
        onTap: () => onTapDay(day),
        child: Container(
          decoration: BoxDecoration(
            color: cand.isNotEmpty
                ? c.primary.withValues(alpha: 0.10)
                : paused != null
                    ? Color.alphaBlend(calTint(c, c.warning, 0.07), inMonth ? c.cardBg : c.background)
                    : today
                        ? calRangeTint(context)
                        : (inMonth ? c.cardBg : c.background),
            border: selected
                ? Border.all(color: calPickFill(context), width: AppBorder.focus)
                : Border.all(color: c.divider.withValues(alpha: 0.6), width: AppBorder.hairline / 2),
          ),
          padding: const EdgeInsets.all(3),
          child: _Clip(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: today ? calPickFill(context) : Colors.transparent, shape: BoxShape.circle),
                  child: Text(appDigits('${day.day}'),
                      style: appText(12, w: FontWeight.w600, c: today ? context.colors.onHero : (inMonth ? c.textDark : c.textLight))),
                ),
                if (paused != null && !dense)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4),
                      child: Row(children: [
                        Icon(Icons.pause_circle_rounded, size: 11, color: appInk(context, c.warning)),
                        const SizedBox(width: AppSpace.hair),
                        Flexible(
                          child: Text(paused!.name.isEmpty ? t('امتحانات', 'Exams') : paused!.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(9.5, w: FontWeight.w600, c: appInk(context, c.warning))),
                        ),
                      ]),
                    ),
                  ),
              ]),
              const SizedBox(height: AppSpace.hair),
              if (dense)
                Wrap(spacing: 3, runSpacing: 3, children: [
                  for (final e in events.take(8))
                    Container(width: 7, height: 7, decoration: BoxDecoration(color: e.ended || e.cancelled || e.declined ? c.textLight : calEventColor(c, e), shape: BoxShape.circle)),
                ])
              else ...[
                for (final e in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.hair),
                    child: SizedBox(
                      height: 17,
                      child: _draggable(
                        e,
                        const Size(120, 17),
                        GestureDetector(onTap: () => onTapEvent(e), child: CalEventBlock(event: e, compact: true, height: 17)),
                      ),
                    ),
                  ),
                if (more > 0)
                  Text(appDigits('+$more ${t('أخرى', 'more')}'), maxLines: 1, style: appText(10, w: FontWeight.w600, c: appInk(context, c.primary))),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
