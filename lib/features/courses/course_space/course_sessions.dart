// lib/features/courses/course_space/course_sessions.dart
//
// The session list of the course page, the same for the student and the teacher: ONE timeline, each session its
// own card on the line. Warm Editorial: done is emerald (the walked part of the line too), the one to take next is
// ink on its node and the sky block on its card, live is the danger tint; the opened materials unfold under a row
// with the lesson-card motion (AppExpandCard's 260 / 220 ms on AppEase.out), progress fills once (AppFill).
// Plain values only (no provider), so the layout harness and the visual renders pump it; the role screens
// (SessionMaterialCard, used by student/…/session.dart and teacher/…/sessions_section.dart) draw each row with
// [CourseSessionTile] and add their own actions in its slots.
//
//   ┌───────────────────────────────────────────────┐
//   │  ✓✓  5 completed sessions             Show    │   CourseSessionFoldRow (the leading done sessions, long lists)
//   │  │                                            │
//   │  ⑥  Logistic regression          [Up next]    │   CourseSessionTile: node · title · chip · trailing
//   │  │   ▶ Recorded  ◷ 45 min  ⌀ 4             │                      meta (kind · date · length · files)
//   │  │   ━━━━━━━━━━━──────── 2/5                  │                      progress (student) · below (actions)
//   │  ●  Neural networks              [● Live]     │
//   │  ⑧  Sun 2 Nov · 6:00 PM                       │
//   └───────────────────────────────────────────────┘
//
// Pure helpers (unit-tested in test/ui/course_space_layout_test.dart): courseStudentStates, courseTeacherStates,
// courseSessionGroups (month headers),
// courseSessionRail, courseSessionFoldCount, courseSessionLength.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart' show arabicPluralForm;
import 'package:flutter_education_app/design/app_contrast.dart' show ensureContrast;
import 'package:flutter_education_app/design/app_display.dart' show syncMotionLoop;
import 'package:flutter_education_app/design/motion/motion_budget.dart' show ScreenLoop;
import 'package:flutter_education_app/design/app_kit.dart'
    show AppCard, AppSpace, AppRadius, AppType, AppIconSize, AppBorder, AppShadow, AppTouch, AppMotion, AppBlockColors, AppBlockTone,
        appInk, appInkOn, appInkOnFill, appTintOn;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase, AppPressScale, appMotionOff;
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart' show kCourseGutter;
import 'package:flutter_education_app/features/courses/course_space/course_space_parts.dart' show CourseProgressBar;
import 'package:flutter_education_app/features/sessions/material/video_thumbnail.dart' show VideoThumbImage;

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

// ═════════════════════════════════════════════════════════════════════════════
// Plain values + pure helpers
// ═════════════════════════════════════════════════════════════════════════════

/// Where a session stands for the person looking at it.
enum CourseSessionState {
  /// On air right now.
  live,

  /// The one to take next (student: first open lesson not done · teacher: the soonest scheduled one).
  next,

  /// Completed (student) / delivered (teacher: its time has passed).
  done,

  /// Available, nothing special.
  open,

  /// Student only: not reachable yet (prerequisite, exam or not enrolled).
  locked,

  /// Has a start time in the future.
  scheduled,
}

/// What kind of session it is (the icon and word on the meta line).
enum CourseSessionKind { live, recorded, section }

/// The tone of one half of the timeline line; null = no line.
enum CourseRailTone { plain, done }

typedef CourseSessionRail = ({CourseRailTone? top, CourseRailTone? bottom});

/// One row of the session timeline.
class CourseSessionView {
  const CourseSessionView({
    required this.number,
    required this.title,
    this.subtitle,
    this.kind = CourseSessionKind.recorded,
    this.state = CourseSessionState.open,
    this.when,
    this.durationMinutes = 0,
    this.materials = 0,
    this.materialsDone = 0,
    this.showProgress = false,
    this.hint,
    this.thumbnailUrl,
  });

  final int number;
  final String title;
  final String? subtitle;
  final CourseSessionKind kind;
  final CourseSessionState state;

  /// The scheduled start as a UTC instant (drawn through AppTime); null = none.
  final DateTime? when;
  final int durationMinutes;
  final int materials, materialsDone;

  /// Student: the materials progress bar under the meta line (only while partly done).
  final bool showProgress;

  /// A short warning in place of the files count (teacher: "No materials yet").
  final String? hint;

  /// The session's video image (D-1960): drawn in place of the kind tile on the timeline when the card has room.
  final String? thumbnailUrl;

  /// 0…1 while partly done, else null.
  double? get progress {
    if (!showProgress || materials <= 0 || materialsDone <= 0 || materialsDone >= materials) return null;
    return materialsDone / materials;
  }
}

/// Student: is this session done? (N1: the server's `completeness` is true for a session with nothing in it, so a
/// course of empty future sessions read all done at 0%.)
/// - a future session is never done;
/// - with materials: the server's flag (every material completed AND the session's exam passed, if it has one),
///   checked against the counts;
/// - without materials: done only when it already took place (start + length has passed) and the server agrees —
///   an ended live session with nothing to watch has nothing left to do; one without a date has not happened.
bool courseStudentSessionDone({
  required bool serverDone,
  required int materials,
  required int materialsDone,
  DateTime? when,
  int minutes = 0,
  DateTime? now,
}) {
  final t = (now ?? DateTime.now()).toUtc();
  if (when != null && when.isAfter(t)) return false;
  if (materials > 0) return serverDone && materialsDone >= materials;
  if (when == null) return false;
  return serverDone && !when.add(Duration(minutes: minutes)).isAfter(t);
}

/// Student: one state per session, in list order. The first session that is neither live, locked nor done is "next";
/// a future session is never done.
List<CourseSessionState> courseStudentStates(
  List<({bool live, bool locked, bool done, DateTime? when})> sessions, {
  DateTime? now,
}) {
  final t = (now ?? DateTime.now()).toUtc();
  var nextTaken = false;
  final out = <CourseSessionState>[];
  for (final s in sessions) {
    final future = s.when != null && s.when!.isAfter(t);
    if (s.live) {
      out.add(CourseSessionState.live);
    } else if (s.locked) {
      out.add(CourseSessionState.locked);
    } else if (s.done && !future) {
      out.add(CourseSessionState.done);
    } else if (!nextTaken && !future) {
      nextTaken = true;
      out.add(CourseSessionState.next);
    } else {
      out.add(future ? CourseSessionState.scheduled : CourseSessionState.open);
    }
  }
  return out;
}

/// Teacher: live · done (its start + length has passed) · next (the soonest future start) · scheduled · open.
List<CourseSessionState> courseTeacherStates(
  List<({bool live, DateTime? when, int minutes})> sessions, {
  DateTime? now,
}) {
  final t = (now ?? DateTime.now()).toUtc();
  int? soonest;
  for (var i = 0; i < sessions.length; i++) {
    final w = sessions[i].when;
    if (sessions[i].live || w == null || !w.isAfter(t)) continue;
    if (soonest == null || w.isBefore(sessions[soonest].when!)) soonest = i;
  }
  return [
    for (var i = 0; i < sessions.length; i++)
      if (sessions[i].live)
        CourseSessionState.live
      else if (i == soonest)
        CourseSessionState.next
      else if (sessions[i].when == null)
        CourseSessionState.open
      else if (sessions[i].when!.isAfter(t))
        CourseSessionState.scheduled
      else if (sessions[i].when!.add(Duration(minutes: sessions[i].minutes)).isAfter(t))
        CourseSessionState.open
      else
        CourseSessionState.done,
  ];
}

/// The two halves of the line through row [i]: none above the first row / below the last; a segment is "done"
/// when the row above it is done.
CourseSessionRail courseSessionRail(List<CourseSessionState> states, int i) => (
  top: i <= 0 ? null : (states[i - 1] == CourseSessionState.done ? CourseRailTone.done : CourseRailTone.plain),
  bottom: i >= states.length - 1
      ? null
      : (states[i] == CourseSessionState.done ? CourseRailTone.done : CourseRailTone.plain),
);

/// How many leading done sessions fold behind "n completed" — only in a long list ([minLength]) and only when at
/// least [minFold] of them are done; a list that is all done never folds (there would be nothing left).
int courseSessionFoldCount(List<CourseSessionState> states, {int minLength = 8, int minFold = 3}) {
  if (states.length < minLength) return 0;
  var n = 0;
  while (n < states.length && states[n] == CourseSessionState.done) {
    n++;
  }
  if (n >= states.length || n < minFold) return 0;
  return n;
}

/// The noun under a hero number (drawn apart from it) in its plural form (L2: "4 طالب"): the translation keys
/// `<base>_one` (1), `<base>_few` (Arabic 2–10, English plural) and `<base>` (Arabic 0 / 11+ / a fraction, English
/// plural) — e.g. `courseStatNoun(4, 'course_hero_students')` → "طلاب" / "Students".
String courseStatNoun(num n, String base, {String? lang}) {
  final whole = n == n.roundToDouble() ? n.toInt() : null;
  final ar = (lang ?? AppConfig.lang) == 'ar';
  if (whole == 1) return '${base}_one'.tr;
  if (ar && whole != null && whole != 0 && arabicPluralForm(whole) != 'many') return '${base}_few'.tr;
  return base.tr;
}

/// "45 min" · "1 h 30 min" · "2 h".
String courseSessionLength(int minutes) {
  if (minutes <= 0) return '';
  final h = minutes ~/ 60, m = minutes % 60;
  if (h == 0) return _t('$m د', '$m min');
  if (m == 0) return _t('$h س', '$h h');
  return _t('$h س $m د', '$h h $m min');
}

/// Month headers for a dated timeline: the label of the month a row opens ("November 2026"), else null. Only when
/// the dated sessions span two months or more (one month needs no header); an undated row stays in the group above.
List<String?> courseSessionGroups(List<DateTime?> whens, {String Function(DateTime utc)? label}) {
  String key(DateTime d) {
    final l = AppTime.toZone(d.toUtc());
    return '${l.year}-${l.month}';
  }

  final months = {for (final w in whens) if (w != null) key(w)};
  if (months.length < 2) return List<String?>.filled(whens.length, null);
  final out = <String?>[];
  String? last;
  for (final w in whens) {
    if (w == null || key(w) == last) {
      out.add(null);
      continue;
    }
    last = key(w);
    out.add(label == null ? AppTime.date(w, pattern: 'MMMM y') : label(w));
  }
  return out;
}

// ═════════════════════════════════════════════════════════════════════════════
// Surface · fold
// ═════════════════════════════════════════════════════════════════════════════

/// Where the timeline sits: the page's gutter (each session is its own card on the line, D-111).
class CourseSessionsSurface extends StatelessWidget {
  const CourseSessionsSurface({super.key, required this.child, this.margin});

  final Widget child;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => Padding(
    padding: margin ?? const EdgeInsets.symmetric(horizontal: kCourseGutter - AppSpace.xxs),
    child: child,
  );
}

/// The session rows on their line; the leading [foldCount] (done) rows hide behind one "n completed" row.
/// [itemBuilder] gets the index in the FULL list.
class CourseSessionsTimeline extends StatefulWidget {
  const CourseSessionsTimeline({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.foldCount = 0,
    this.margin,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final int foldCount;
  final EdgeInsetsGeometry? margin;

  @override
  State<CourseSessionsTimeline> createState() => _CourseSessionsTimelineState();
}

class _CourseSessionsTimelineState extends State<CourseSessionsTimeline> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final fold = widget.foldCount.clamp(0, widget.itemCount);
    return CourseSessionsSurface(
      margin: widget.margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (fold > 0) ...[
            CourseSessionFoldRow(count: fold, open: _open, onTap: () => setState(() => _open = !_open)),
            // the completed sessions open under the fold row the way a lesson card opens (AppExpandCard's motion)
            _Unfold(
              open: _open,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (var i = 0; i < fold; i++) widget.itemBuilder(context, i)],
              ),
            ),
          ],
          for (var i = fold; i < widget.itemCount; i++) widget.itemBuilder(context, i),
        ],
      ),
    );
  }
}

/// Opens [child] from its top edge and closes it back (260 ms open / 220 ms close on [AppEase.out], from where it
/// is), fading it in a beat after the height — the motion of [AppExpandCard]. Closed, it is offstage: not painted,
/// not focusable, not read. At once under Reduce motion.
class _Unfold extends StatefulWidget {
  const _Unfold({required this.open, required this.child});

  final bool open;
  final Widget child;

  @override
  State<_Unfold> createState() => _UnfoldState();
}

class _UnfoldState extends State<_Unfold> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
    duration: const Duration(milliseconds: 260),
    reverseDuration: const Duration(milliseconds: 220),
  );

  @override
  void didUpdateWidget(_Unfold old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    if (appMotionOff(context)) {
      _c.value = widget.open ? 1 : 0;
    } else if (widget.open) {
      _c.animateTo(1, curve: AppEase.out);
    } else {
      _c.animateBack(0, curve: AppEase.out);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) {
      final v = _c.value;
      final closed = v == 0 && !widget.open;
      return Offstage(
        offstage: closed,
        child: TickerMode(
          enabled: !closed,
          child: ClipRect(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              heightFactor: v,
              child: Opacity(opacity: ((v - 0.25) / 0.75).clamp(0.0, 1.0), child: child),
            ),
          ),
        ),
      );
    },
  );
}

/// Keeps the last [child] it was given while it closes, so a panel the caller removes still folds away.
class _PanelReveal extends StatefulWidget {
  const _PanelReveal({required this.child});

  final Widget? child;

  @override
  State<_PanelReveal> createState() => _PanelRevealState();
}

class _PanelRevealState extends State<_PanelReveal> {
  Widget? _last;

  @override
  Widget build(BuildContext context) {
    if (widget.child != null) _last = widget.child;
    final last = _last;
    if (last == null) return const SizedBox.shrink();
    return _Unfold(open: widget.child != null, child: last);
  }
}

/// "✓✓ 5 completed sessions · Show" — the first row of a long list once the student is under way.
class CourseSessionFoldRow extends StatelessWidget {
  const CourseSessionFoldRow({super.key, required this.count, required this.open, required this.onTap});

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final well = appTintOn(context, c.success, surface: c.background);
    final action = appInk(context, c.primary);
    return Semantics(
      button: true,
      expanded: open,
      child: _Rail(
        rail: (top: null, bottom: CourseRailTone.done),
        nodeTop: AppSpace.sm - 2,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: Row(
            children: [
              SizedBox(
                width: _railW,
                child: Center(
                  child: Container(
                    width: _nodeSize,
                    height: _nodeSize,
                    decoration: BoxDecoration(color: well, shape: BoxShape.circle),
                    child: Icon(Icons.done_all_rounded, size: AppIconSize.sm, color: appInkOn(context, c.success, well)),
                  ),
                ),
              ),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: AppTouch.min),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xs, AppSpace.xs),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _t('$count جلسات مكتملة', '$count completed sessions'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppType.label(context),
                              ),
                            ),
                            const SizedBox(width: AppSpace.xs),
                            Text(
                              open ? _t('إخفاء', 'Hide') : _t('عرض', 'Show'),
                              style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: action),
                            ),
                            AnimatedRotation(
                              turns: open ? 0.5 : 0,
                              duration: AppMotion.of(context).base,
                              curve: AppEase.out,
                              child: Icon(Icons.keyboard_arrow_down_rounded, size: AppIconSize.md, color: action),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Row
// ═════════════════════════════════════════════════════════════════════════════

/// Geometry: the line runs down the middle of a [_railW] column at the row's start; the node sits [_nodeTop] below
/// the row's top, level with the middle of the card's kind tile.
const double _railW = 36, _nodeSize = 28, _rowGap = 5, _cardPad = AppSpace.sm, _tileSize = 44;
const double _nodeTop = _rowGap + _cardPad + _tileSize / 2 - _nodeSize / 2;
const double _railX = _railW / 2;

/// Draws the timeline line behind [child]: above the node and below it. The walked part is emerald.
class _Rail extends StatelessWidget {
  const _Rail({required this.rail, required this.child, this.nodeTop = _nodeTop});

  final CourseSessionRail rail;
  final Widget child;
  final double nodeTop;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Color tone(CourseRailTone t) => t == CourseRailTone.done ? c.success.withValues(alpha: 0.6) : c.divider;
    const w = AppBorder.focus;
    return Stack(
      children: [
        if (rail.top != null)
          PositionedDirectional(
            start: _railX - w / 2,
            top: 0,
            height: nodeTop - 3,
            width: w,
            child: DecoratedBox(
              decoration: BoxDecoration(color: tone(rail.top!), borderRadius: BorderRadius.circular(1)),
            ),
          ),
        if (rail.bottom != null)
          PositionedDirectional(
            start: _railX - w / 2,
            top: nodeTop + _nodeSize + 3,
            bottom: 0,
            width: w,
            child: DecoratedBox(
              decoration: BoxDecoration(color: tone(rail.bottom!), borderRadius: BorderRadius.circular(1)),
            ),
          ),
        child,
      ],
    );
  }
}

/// The round node on the line: its number (with a ring of the student's progress through it), or a check / lock /
/// live mark (the live one breathes, unless Reduce motion is on). Done is emerald, the one to take next is ink,
/// live is the danger red; the rest are paper.
class CourseSessionNode extends StatelessWidget {
  const CourseSessionNode({super.key, required this.number, required this.state, this.progress});

  final int number;
  final CourseSessionState state;

  /// 0…1: a ring around the node (how much of the session the student has done); null = none.
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final doneWell = appTintOn(context, c.success, surface: c.background);
    final (Color bg, Color? border, Widget mark) = switch (state) {
      CourseSessionState.done => (
        doneWell,
        null,
        Icon(Icons.check_rounded, size: AppIconSize.sm, color: appInkOn(context, c.success, doneWell)),
      ),
      CourseSessionState.live => (
        c.danger,
        null,
        Icon(Icons.sensors_rounded, size: AppIconSize.sm, color: appInkOnFill(context, c.danger)),
      ),
      CourseSessionState.locked => (
        c.inputBg,
        null,
        Icon(Icons.lock_rounded, size: AppIconSize.xs, color: c.textLight),
      ),
      CourseSessionState.next => (c.textDark, null, _num(context, number, c.background)),
      _ => (c.cardBg, c.divider, _num(context, number, c.textMedium)),
    };
    final ring = progress != null && state != CourseSessionState.done && state != CourseSessionState.locked
        ? progress!.clamp(0.0, 1.0)
        : null;
    Widget node = Container(
      width: _nodeSize,
      height: _nodeSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: border == null ? null : Border.all(color: border, width: AppBorder.strong),
      ),
      child: mark,
    );
    if (ring != null) {
      final next = state == CourseSessionState.next;
      node = SizedBox(
        width: _nodeSize,
        height: _nodeSize,
        child: CustomPaint(
          foregroundPainter: _RingPainter(
            value: ring,
            color: next ? c.background : appInk(context, c.primary),
            track: next ? c.background.withValues(alpha: 0.3) : c.primary.withValues(alpha: 0.14),
          ),
          child: node,
        ),
      );
    }
    if (state == CourseSessionState.live) node = _Halo(color: c.live, child: node);
    return SizedBox(width: _nodeSize, height: _nodeSize, child: node);
  }

  static Widget _num(BuildContext context, int n, Color color) => Padding(
    padding: const EdgeInsets.all(AppSpace.xxs),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '$n',
        maxLines: 1,
        style: AppType.meta(context).copyWith(
          fontWeight: FontWeight.w600,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );
}

/// The arc of the student's progress, inside the node's edge.
class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color, required this.track});

  final double value;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.2;
    final r = Rect.fromLTWH(stroke / 2 + 1, stroke / 2 + 1, size.width - stroke - 2, size.height - stroke - 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, 6.2832, false, p..color = track);
    if (value > 0) canvas.drawArc(r, -1.5708, 6.2832 * value, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color || old.track != track;
}

/// A soft ring that breathes out of the live node (parked by Reduce motion).
class _Halo extends StatefulWidget {
  const _Halo({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  State<_Halo> createState() => _HaloState();
}

class _HaloState extends State<_Halo> with SingleTickerProviderStateMixin, ScreenLoop {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotionLoop(context, _a, granted: loopGranted);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: AnimatedBuilder(
    animation: _a,
    builder: (_, child) {
      final t = Curves.easeOut.transform(_a.value);
      return DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(color: widget.color.withValues(alpha: 0.35 * (1 - t)), spreadRadius: 7 * t, blurRadius: 2),
          ],
        ),
        child: child,
      );
    },
    child: widget.child,
  ));
}

/// The kind of a session as a soft tile at the card's start: live · recorded · section.
class CourseSessionKindTile extends StatelessWidget {
  const CourseSessionKindTile(
      {super.key, required this.kind, this.state = CourseSessionState.open, this.size = _tileSize, this.on, this.imageUrl});

  final CourseSessionKind kind;
  final CourseSessionState state;
  final double size;

  /// The video image (D-1960): a 16:9 tile [size] high, the kind's icon on a small disc over it.
  final String? imageUrl;

  /// The surface the tile sits on (its tint is laid over it); null = the card.
  final Color? on;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (IconData icon, Color base, String label) = switch (kind) {
      CourseSessionKind.live => (Icons.sensors_rounded, c.live, _t('مباشر', 'Live')),
      CourseSessionKind.section => (Icons.science_rounded, c.purple, _t('سكشن', 'Section')),
      CourseSessionKind.recorded => (Icons.play_arrow_rounded, c.primary, _t('فيديو', 'Video')),
    };
    final quiet = state == CourseSessionState.done || state == CourseSessionState.locked;
    final live = state == CourseSessionState.live;
    final fill = live ? c.liveBase : (quiet ? c.inputBg : appTintOn(context, base, surface: on));
    final ink = live ? appInkOnFill(context, c.liveBase) : (quiet ? c.textLight : appInkOn(context, base, fill));
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      return Semantics(
        label: label,
        child: ExcludeSemantics(
          child: SizedBox(
            width: size * 16 / 9,
            height: size,
            child: VideoThumbImage(
              url: imageUrl,
              fallback: fill,
              scrim: quiet ? c.background.withValues(alpha: 0.35) : null,
              child: Center(
                child: Container(
                  width: size * 0.56,
                  height: size * 0.56,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: c.kit.deep.withValues(alpha: 0.6)),
                  child: Icon(icon, size: size * 0.36, color: c.onHero),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.control), color: fill),
          child: Icon(icon, size: size * 0.48, color: ink),
        ),
      ),
    );
  }
}

/// A month header on the line ("November 2026").
class CourseSessionGroupHeader extends StatelessWidget {
  const CourseSessionGroupHeader({super.key, required this.label, this.top});

  final String label;

  /// The line above (null on the first row).
  final CourseRailTone? top;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return _Rail(
      rail: (top: top, bottom: CourseRailTone.plain),
      nodeTop: 14,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpace.sm - 2, bottom: AppSpace.xs - 2),
        child: Row(
          children: [
            SizedBox(
              width: _railW,
              child: Center(
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: c.background,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.textLight, width: AppBorder.focus),
                  ),
                ),
              ),
            ),
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One session of the timeline: the node on the line, then the session's card — kind tile · (state chip) · title ·
/// date chip · length · files · (progress) · [below] — and [trailing] at its end (the teacher's ⋮, the student's
/// chevron). "Up next" is the sky block (the next thing on the schedule) and "Live now" the danger tint; a done or
/// locked one steps back onto the canvas. The opened materials ([panel]) unfold under the row.
class CourseSessionTile extends StatelessWidget {
  const CourseSessionTile({
    super.key,
    required this.data,
    this.rail = (top: null, bottom: null),
    this.onTap,
    this.onLongPress,
    this.trailing,
    this.below,
    this.panel,
    this.wide = false,
    this.group,
    this.numbered = false,
  });

  /// The teacher's card list (Tea1Course, T1): no timeline rail, a number badge leads the card and the kind / state
  /// chips sit under the meta line. The student's timeline keeps its rail.
  final bool numbered;

  final CourseSessionView data;
  final CourseSessionRail rail;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? trailing;
  final Widget? below;

  /// Under the row inside the card (the opened materials).
  final Widget? panel;

  /// Room for the description line (desktop).
  final bool wide;

  /// A month header drawn above the row, on the line ([courseSessionGroups]).
  final String? group;

  /// Kind and state words of the numbered card ("Live" · "Done").
  Widget _numberedChips(BuildContext context, Color surface) {
    final c = context.colors;
    final kind = switch (data.kind) {
      CourseSessionKind.live => _Chip(label: _t('مباشر', 'Live'), tone: c.live, on: surface),
      CourseSessionKind.section => _Chip(label: _t('سكشن', 'Section'), tone: c.purple, on: surface),
      CourseSessionKind.recorded => _Chip(label: _t('مسجّل', 'Recorded'), tone: c.primary, on: surface),
    };
    final state = switch (data.state) {
      CourseSessionState.live => _Chip(label: _t('مباشر الآن', 'Live now'), tone: c.live, on: surface, live: true),
      CourseSessionState.next => _Chip(label: _t('التالية', 'Up next'), tone: c.primary, on: surface),
      CourseSessionState.done => _Chip(label: _t('انتهت', 'Done'), tone: c.success, on: surface),
      _ => null,
    };
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [?state, kind]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = data.state;
    final locked = s == CourseSessionState.locked;
    final done = s == CourseSessionState.done;
    final live = s == CourseSessionState.live;
    final next = s == CourseSessionState.next;
    final sky = AppBlockColors.of(context, AppBlockTone.sky);
    final Color surface = live
        ? appTintOn(context, c.danger)
        : next
        ? sky.surface
        : (done || locked ? c.background : c.cardBg);
    final Color? tone = live ? c.live : (next ? c.primary : null);
    final titleColor = locked ? c.textLight : (done ? c.textMedium : c.textDark);
    final metaColor = locked ? c.textLight : ensureContrast(c.textMedium, [surface]);

    final chip = switch (s) {
      CourseSessionState.live => _Chip(label: _t('مباشر الآن', 'Live now'), tone: c.live, on: surface, live: true),
      CourseSessionState.next => _Chip(label: _t('التالي', 'Up next'), on: surface),
      _ => null,
    };

    final title = Directionality(
      textDirection: Helpers.textDirOf(data.title),
      child: Text(
        data.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: (tone != null ? AppType.section(context) : AppType.row(context).copyWith(height: 1.35))
            .copyWith(color: titleColor),
      ),
    );

    final progress = data.progress;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (chip != null && !numbered) ...[chip, const SizedBox(height: AppSpace.xs - 2)],
        title,
        const SizedBox(height: AppSpace.xs - 2),
        _Meta(data: data, color: metaColor, tone: tone, on: surface),
        if (numbered) ...[const SizedBox(height: AppSpace.xs), _numberedChips(context, surface)],
        if (wide && data.subtitle != null && data.subtitle!.trim().isNotEmpty && !done) ...[
          const SizedBox(height: AppSpace.xs - 2),
          Text(
            data.subtitle!.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.meta(context).copyWith(color: metaColor, height: 1.4),
          ),
        ],
        if (progress != null) ...[
          const SizedBox(height: AppSpace.sm - 2),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Row(
              children: [
                Expanded(
                  child: CourseProgressBar(
                    value: progress,
                    height: AppSpace.xxs + 1,
                    color: c.primary,
                    track: c.textDark.withValues(alpha: 0.08),
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                Text(
                  '${data.materialsDone}/${data.materials}',
                  style: AppType.meta(context).copyWith(
                    fontWeight: FontWeight.w600,
                    color: metaColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (below != null) ...[const SizedBox(height: AppSpace.sm), below!],
      ],
    );

    final row = LayoutBuilder(
      builder: (context, box) {
        // a narrow card keeps its title room: a smaller tile
        final tile = box.maxWidth < 300 ? 36.0 : _tileSize;
        return Padding(
          padding: EdgeInsetsDirectional.fromSTEB(_cardPad, _cardPad, trailing == null ? _cardPad : 2, _cardPad),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: (_tileSize - tile) / 2),
                child: numbered
                    ? _NumberBadge(number: data.number, state: s, size: tile)
                    : CourseSessionKindTile(
                        kind: data.kind,
                        state: s,
                        size: tile,
                        on: surface,
                        // the picture needs width: a narrow card keeps the square tile and its title room
                        imageUrl: box.maxWidth >= 340 ? data.thumbnailUrl : null,
                      ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: body),
              ?trailing,
            ],
          ),
        );
      },
    );

    final radius = BorderRadius.circular(AppRadius.card);
    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        color: surface,
        border: Border.all(
          color: live
              ? c.danger.withValues(alpha: c.isDark ? 0.5 : 0.32)
              : next
              ? (sky.border ?? Color.lerp(sky.surface, c.textDark, 0.12)!)
              : (surface == c.cardBg ? c.cardEdge : c.divider),
          width: AppBorder.hairline,
        ),
        // a plain session is the white card on the tinted page and lifts like one (D-632); done / locked recede
        boxShadow: surface == c.cardBg ? AppShadow.card(context) : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap, onLongPress: onLongPress, child: row),
            ),
            _PanelReveal(
              child: panel == null
                  ? null
                  : Padding(padding: const EdgeInsetsDirectional.fromSTEB(_cardPad, 0, _cardPad, AppSpace.xxs), child: panel),
            ),
          ],
        ),
      ),
    );

    final line = numbered ? Padding(padding: const EdgeInsets.symmetric(vertical: _rowGap), child: card) : _Rail(
      rail: group != null ? (top: CourseRailTone.plain, bottom: rail.bottom) : rail,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _rowGap),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: _railW,
              child: Padding(
                padding: const EdgeInsets.only(top: _nodeTop - _rowGap),
                child: Center(
                  child: CourseSessionNode(
                    number: data.number,
                    state: s,
                    progress: data.showProgress && data.materials > 0 && data.materialsDone > 0
                        ? data.materialsDone / data.materials
                        : null,
                  ),
                ),
              ),
            ),
            Expanded(child: card),
          ],
        ),
      ),
    );

    return Semantics(
      container: true,
      child: group == null || numbered
          ? line
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CourseSessionGroupHeader(label: group!, top: rail.top),
                line,
              ],
            ),
    );
  }
}

/// The number of a session on the teacher's card: green when it is done, the primary tint when it is next, the danger
/// tint while it is live, neutral otherwise.
class _NumberBadge extends StatelessWidget {
  const _NumberBadge({required this.number, required this.state, required this.size});

  final int number;
  final CourseSessionState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = switch (state) {
      CourseSessionState.done => c.success,
      CourseSessionState.live => c.live,
      CourseSessionState.next => c.primary,
      _ => null,
    };
    final fill = base == null ? c.inputBg : appTintOn(context, base, surface: c.cardBg);
    final ink = base == null ? c.textMedium : appInkOn(context, base, fill);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.control), color: fill),
      child: Text(
        '$number',
        style: AppType.section(context).copyWith(color: ink, fontWeight: FontWeight.w700, height: 1),
      ),
    );
  }
}

/// date chip · length · files — one quiet line (the kind is the tile).
class _Meta extends StatelessWidget {
  const _Meta({required this.data, required this.color, this.tone, required this.on});

  final CourseSessionView data;
  final Color color;

  /// The card's accent (next / live): the date chip takes it.
  final Color? tone;

  /// The card's surface.
  final Color on;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final when = data.when;
    final length = courseSessionLength(data.durationMinutes);
    final hint = data.hint != null && data.hint!.isNotEmpty;
    final style = AppType.meta(context).copyWith(height: 1.45);
    // Each fact is one unbreakable item (icon + words); the items wrap as wholes, never mid-fact.
    Widget item(IconData icon, String text, {Color? ink}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppIconSize.xs, color: ink ?? color),
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style.copyWith(color: ink ?? color)),
        ),
      ],
    );
    // the date chip: paper on a tinted card, the input well on paper
    final chipFill = tone == null ? c.inputBg : c.cardBg;
    final dateInk = tone == null ? ensureContrast(c.textMedium, [chipFill]) : appInkOn(context, tone!, chipFill);
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.xs - 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (when != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs - 1),
            decoration: BoxDecoration(color: chipFill, borderRadius: BorderRadius.circular(AppRadius.chip - 2)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.event_rounded, size: AppIconSize.xs - 1, color: dateInk),
                const SizedBox(width: AppSpace.xxs + 1),
                Flexible(
                  child: Text(
                    '${AppTime.date(when, pattern: 'EEE d MMM')} · ${AppTime.time(when)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(fontWeight: FontWeight.w500, color: dateInk, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        if (length.isNotEmpty) item(Icons.schedule_rounded, length),
        if (hint)
          item(Icons.info_outline_rounded, data.hint!, ink: appInkOn(context, c.warning, on))
        else if (data.materials > 0)
          item(Icons.attach_file_rounded, data.materials == 1 ? _t('ملف واحد', '1 file') : _t('${data.materials} ملفات', '${data.materials} files')),
      ],
    );
  }
}

/// The state word above a highlighted row: paper with ink on the sky card ("Up next"), the danger tint with its
/// ink and a beating dot on the live one.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.tone, required this.on, this.live = false});

  final String label;
  final Color? tone;
  final Color on;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = tone == null ? c.cardBg : appTintOn(context, tone!, surface: on);
    final ink = tone == null ? c.textDark : appInkOn(context, tone!, fill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs / 2),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (live) ...[_Pulse(color: ink), const SizedBox(width: AppSpace.xxs + 1)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: ink, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.color});

  final Color color;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin, ScreenLoop {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotionLoop(context, _a, reverse: true, granted: loopGranted);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: FadeTransition(
    opacity: Tween(begin: 0.35, end: 1.0).animate(_a),
    child: Container(width: 6, height: 6, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
  ));
}

// ═════════════════════════════════════════════════════════════════════════════
// Row actions
// ═════════════════════════════════════════════════════════════════════════════

/// A small action under a row's meta line (Join · End · Start exam …): tinted, or [filled] for the one that matters.
/// A 40 px control (radius control) in a 48 px target; it presses in a little (AppPressScale).
class CourseSessionAction extends StatelessWidget {
  const CourseSessionAction({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.tone,
    this.filled = false,
    this.loading = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? tone;
  final bool filled;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = tone ?? c.primary;
    final fill = filled ? t : appTintOn(context, t);
    final fg = filled ? appInkOnFill(context, t) : appInkOn(context, t, fill);
    final disabled = onTap == null && !loading;
    final radius = BorderRadius.circular(AppRadius.control);
    return Opacity(
      opacity: disabled ? 0.45 : 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Center(
          widthFactor: 1,
          child: AppPressScale(
            scale: 0.97,
            enabled: !disabled && !loading,
            child: Material(
              color: fill,
              borderRadius: radius,
              child: InkWell(
                onTap: loading ? null : onTap,
                borderRadius: radius,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs - 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (loading)
                          SizedBox(
                            width: AppIconSize.xs,
                            height: AppIconSize.xs,
                            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                          )
                        else if (icon != null)
                          Icon(icon, size: AppIconSize.sm, color: fg),
                        if (loading || icon != null) const SizedBox(width: AppSpace.xs - 2),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: fg),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The teacher's online meetings above the timeline (D-1725, was the lone "Repeating meeting" link of D-1575): a
/// titled block with the two ways to meet the course's students — **Meet now** (a live meeting that starts at once,
/// the students invited) and **Repeating meeting** (the meeting form with the course preset, online, a weekly repeat
/// on). A null callback hides its button (its kill switch: `live.quick_meeting` / `calendar.recurring`); both null
/// draw nothing. The host shows it to the course's teacher only.
class CourseMeetingActions extends StatelessWidget {
  const CourseMeetingActions({super.key, required this.onMeetNow, required this.onRepeating, this.starting = false});

  final VoidCallback? onMeetNow;
  final VoidCallback? onRepeating;

  /// "Meet now" is creating its meeting.
  final bool starting;

  @override
  Widget build(BuildContext context) {
    if (onMeetNow == null && onRepeating == null) return const SizedBox.shrink();
    final c = context.colors;
    return AppCard(
      key: const ValueKey('course_sessions.meetings'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.video_call_rounded, size: AppIconSize.lg, color: c.primary),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('course_meet_title'.tr, style: AppType.row(context).copyWith(color: c.textDark)),
              const SizedBox(height: AppSpace.xxs),
              Text('course_meet_hint'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          if (onMeetNow != null)
            CourseSessionAction(
              key: const ValueKey('course_sessions.meet_now'),
              label: 'course_meet_now'.tr,
              icon: Icons.videocam_rounded,
              filled: true,
              loading: starting,
              onTap: onMeetNow,
            ),
          if (onRepeating != null)
            CourseSessionAction(
              key: const ValueKey('course_sessions.repeating_meeting'),
              label: 'course_meet_repeating'.tr,
              icon: Icons.event_repeat_rounded,
              onTap: onRepeating,
            ),
        ]),
      ]),
    );
  }
}

/// The expand chevron at a row's end (student) — turns while the materials are open.
class CourseSessionChevron extends StatelessWidget {
  const CourseSessionChevron({super.key, required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 40,
    height: AppTouch.min,
    child: AnimatedRotation(
      turns: open ? 0.5 : 0,
      duration: const Duration(milliseconds: 260),
      curve: AppEase.out,
      child: Icon(Icons.expand_more_rounded, size: AppIconSize.lg, color: context.colors.textMedium),
    ),
  );
}

/// The "materials" panel a row opens (header + the role's grid), aligned with the row's text.
class CourseSessionPanel extends StatelessWidget {
  const CourseSessionPanel({super.key, required this.child, this.title, this.action, this.footer});

  final Widget child;
  final String? title;

  /// At the header's end (the teacher's "Add material").
  final Widget? action;

  /// Under the grid (the session rating).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xxs / 2, bottom: AppSpace.xxs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  title ?? _t('المواد', 'Materials'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: AppSpace.sm - 2),
          child,
          if (footer != null) ...[const SizedBox(height: AppSpace.sm - 2), footer!],
        ],
      ),
    );
  }
}
