// lib/features/home/student/home_roadmap.dart — "Roadmap" on the student home (home v2).
//
// The journey of /me/home (the same block HomeJourneyCard read; no request of its own) as a winding road: one round
// station per course, joined by thick segments, and on each segment the name of the course it leads to, written
// ALONG the segment (straight, slanted or curved) by paintPathText: the name is shaped once, so Arabic letters stay
// joined, and sized between 5 and 14 px to the segment's length. A done station is filled with a check, the one the
// student is at wears the accent, the ones ahead are paper. Under the road: "You are at station 2 of 4: <name>".
// The card opens the whole path (JourneyPage); "Continue" opens the next course.
//
//   homeRoadWindow(count, at, max)   which stations are drawn when the path is longer than the road (pure)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_path_text.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/courses/roadmap/journey_page.dart' show journeyActionLabel, journeyStepState;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart';

/// The first station drawn when [count] stations do not fit a road of [max]: the student's station ([at]) stays
/// second, so one done station is seen before it; the end of the path is never left half empty. Pure.
int homeRoadWindow(int count, int at, int max) {
  if (count <= max) return 0;
  return (at - 1).clamp(0, count - max);
}

/// The station the student is at: the one the server marks current, else the first not completed, else the last.
int homeRoadAt(List<RmCourse> steps) {
  final cur = steps.indexWhere((s) => s.current);
  if (cur >= 0) return cur;
  final open = steps.indexWhere((s) => s.state != RmState.completed);
  return open >= 0 ? open : steps.length - 1;
}

/// The road of a student who has no journey yet (home v2: the roadmap is always drawn): the courses they study,
/// one station each in the order given (the first unfinished one is where they are); with no course at all,
/// three starting stations (pick your interests · start a first course · keep going), station ids below zero; one
/// real stations only (no made-up ones: [homeRoadFor] decides whether one or two courses make a road).
/// [courses] is (id, Arabic name, English name, percent). Pure.
Journey homeStarterJourney(List<(int, String, String, double)> courses, {int max = 6}) {
  if (courses.isEmpty) {
    final steps = [
      for (final (i, k) in const ['hv2_road_s1', 'hv2_road_s2', 'hv2_road_s3'].indexed)
        RmCourse(id: -(i + 1), nameAr: k.tr, nameEn: k.tr, state: RmState.notStarted, current: i == 0, kind: 'start'),
    ];
    return Journey(source: 'starter', next: steps.first, total: steps.length, steps: steps);
  }
  final shown = courses.take(max).toList();
  var at = shown.indexWhere((x) => x.$4 < 100);
  // every course finished: the student stands at the last one
  if (at < 0) at = shown.length - 1;
  final steps = [
    for (final (i, x) in shown.indexed)
      RmCourse(
        id: x.$1,
        nameAr: x.$2,
        nameEn: x.$3,
        progress: x.$4,
        state: x.$4 >= 100 ? RmState.completed : (x.$4 > 0 ? RmState.inProgress : RmState.notStarted),
        current: i == at,
        kind: 'continue',
      ),
  ];
  return Journey(source: 'starter', next: steps[at], done: steps.where((x) => x.done).length, total: steps.length, steps: steps);
}

/// What the home road draws: the stations and the ids that wear the "next lesson" tag.
class HomeRoad {
  const HomeRoad({required this.journey, this.badgeIds = const {}, this.lesson});

  final Journey journey;

  /// Stations that carry the "Next lesson" tag (the current course of a longer road).
  final Set<int> badgeIds;

  /// The next lesson of the student's one course (the road is then course -> lesson -> suggested course).
  final MeNextLecture? lesson;
}

/// The road of the student home (S3), a pure function of the payload: real stations = the server journey's steps,
/// else the enrolled courses. Two or more: that road, the current course tagged with its next lesson. ONE: a road only
/// when that course has a next lesson, then course (here) > next lesson > a wider gap > the suggested course (when the
/// server sent `road_suggest`). One course and no next lesson, or none: null (no card, never an empty road).
HomeRoad? homeRoadFor(MeHome home, Journey? journey, {int max = 6}) {
  final progress = {for (final x in home.coursesProgress) x.courseId: x};
  final real = journey != null && journey.steps.isNotEmpty
      ? journey
      : (home.coursesProgress.isEmpty
          ? null
          : homeStarterJourney([for (final x in home.coursesProgress) (x.courseId, x.nameAr, x.nameEn, x.progress.toDouble())], max: max));
  if (real == null) return null;
  final steps = real.steps.isEmpty ? [real.next] : real.steps;
  if (steps.first.id < 0) return null; // the zero-course starter has no stations of its own to show here
  if (steps.length >= 2) {
    final at = homeRoadAt(steps);
    final lesson = progress[steps[at].id]?.nextLecture;
    return HomeRoad(journey: real, badgeIds: lesson == null ? const {} : {steps[at].id});
  }
  final one = steps.first;
  final lesson = progress[one.id]?.nextLecture;
  if (lesson == null) return null;
  final raw = home.roadSuggest;
  final sug = raw == null ? null : RmCourse.fromJson(raw);
  final list = [
    RmCourse(id: one.id, nameAr: one.nameAr, nameEn: one.nameEn, progress: one.progress, state: one.state, current: true, kind: 'continue'),
    RmCourse(id: -(1000 + lesson.id), nameAr: lesson.name, nameEn: lesson.name, state: RmState.notStarted, kind: 'lesson'),
    if (sug != null && sug.id > 0 && sug.id != one.id)
      RmCourse(id: sug.id, nameAr: sug.nameAr, nameEn: sug.nameEn, state: RmState.notStarted, kind: 'suggest'),
  ];
  return HomeRoad(journey: Journey(source: 'road', next: list.first, done: 0, total: list.length, steps: list), lesson: lesson);
}

class HomeRoadmapCard extends StatelessWidget {
  const HomeRoadmapCard({super.key, required this.journey, this.onTap, this.onContinue, this.badgeIds = const {}, this.lesson});

  final Journey journey;

  /// Stations that wear the "Next lesson" tag.
  final Set<int> badgeIds;

  /// The next lesson of a one-course road: the line under the road names it with its day and time.
  final MeNextLecture? lesson;

  /// The whole path.
  final VoidCallback? onTap;

  /// The next course itself.
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final steps = journey.steps.isEmpty ? [journey.next] : journey.steps;
    final at = homeRoadAt(steps);
    final ar = AppConfig.lang == 'ar';
    final lessonAt = lesson?.scheduledAt;
    final here = lesson != null ? (lessonAt == null ? lesson!.name : '${lesson!.name} · ${AppTime.dateTime(lessonAt)}') : steps[at].name;
    final line = lesson != null
        ? 'sr_road_next_lesson'.tr
        : (ar ? 'أنت في المحطة ${appDigits('${at + 1}')} من ${appDigits('${steps.length}')}' : 'You are at station ${at + 1} of ${steps.length}');
    return AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('hv2_road_title'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.cardTitle(context).copyWith(color: c.textDark)),
            ),
          ),
          if (onTap != null)
            TextButton(
              key: const ValueKey('home.road.all'),
              onPressed: onTap,
              style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), padding: EdgeInsets.zero, alignment: AlignmentDirectional.centerEnd),
              child: Text('hv2_road_all'.tr, maxLines: 1, style: StuHomeType.link(context).copyWith(color: AppAreaScope.of(context).ink)),
            ),
        ]),
        Semantics(
          label: [for (final (i, s) in steps.indexed) '${appDigits('${i + 1}')}. ${s.name}, ${journeyStepState(s)}'].join('. '),
          child: ExcludeSemantics(
            child: LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 560;
              final max = wide ? 6 : 4;
              final from = homeRoadWindow(steps.length, at, max);
              final shown = steps.skip(from).take(max).toList();
              final ink = AppAreaScope.of(context).tone.color;
              return SizedBox(
                height: wide ? StuHome.roadHWide : StuHome.roadHPhone,
                child: CustomPaint(
                  painter: _RoadPainter(
                    steps: shown,
                    first: from,
                    at: at - from,
                    rtl: Directionality.of(context) == TextDirection.rtl,
                    stroke: wide ? StuHome.roadStrokeWide : StuHome.roadStrokePhone,
                    done: ink,
                    doneInk: appInkOnFill(context, ink),
                    here: Color.alphaBlend(ink.withValues(alpha: .38), c.cardBg),
                    ahead: c.divider,
                    text: c.textDark,
                    paper: c.cardBg,
                    hot: c.kit.hot,
                    hotInk: c.kit.hotFg,
                    edge: c.controlEdge,
                    label: StuHomeType.tag(context),
                    number: StuHomeType.tag(context),
                    badge: StuHomeType.slotLabel(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    badgeIds: badgeIds,
                    badgeText: 'sr_road_next_lesson'.tr,
                    suggestText: 'sr_road_suggested_short'.tr,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(text: '$line: ', children: [TextSpan(text: here, style: TextStyle(color: c.textDark, fontWeight: FontWeight.w700))]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: StuHomeType.meta(context).copyWith(color: c.textMedium),
            ),
          ),
          if (onContinue != null) ...[
            const SizedBox(width: AppSpace.xs),
            AppButton.tonal(
              key: const ValueKey('home_journey.continue'),
              label: journeyActionLabel(journey),
              trailingIcon: Icons.arrow_forward_rounded,
              size: AppButtonSize.sm,
              onPressed: onContinue,
            ),
          ],
        ]),
      ]),
    );
  }
}

/// The road's shape: where station [i] of [n] stands in [size] (the first station at the reading start), and the
/// segment from station [i] to the next: an arch, a dip, then a straight slant, in turn.
/// [gaps] (one per segment, default 1 each) widens a segment: the suggested course sits further along.
Offset homeRoadStation(int i, int n, Size size, {required bool rtl, required double inset, List<double>? gaps}) {
  const ys = [.74, .60, .22, .66, .30, .70];
  double w(int k) => gaps != null && k < gaps.length ? gaps[k] : 1.0;
  var total = 0.0, upTo = 0.0;
  for (var k = 0; k < n - 1; k++) {
    total += w(k);
    if (k < i) upTo += w(k);
  }
  final x = n <= 1 || total <= 0 ? size.width / 2 : inset + (size.width - 2 * inset) * upTo / total;
  return Offset(rtl ? size.width - x : x, size.height * ys[i % ys.length]);
}

Path homeRoadSegment(int i, Offset a, Offset b, double height) {
  final p = Path()..moveTo(a.dx, a.dy);
  final dx = (b.dx - a.dx) / 3;
  switch (i % 3) {
    case 0: // an arch over the line between the two
      final lift = height * .42;
      p.cubicTo(a.dx + dx, a.dy - lift, b.dx - dx, b.dy - lift, b.dx, b.dy);
    case 1: // a dip under it
      final drop = height * .38;
      p.cubicTo(a.dx + dx, a.dy + drop, b.dx - dx, b.dy + drop, b.dx, b.dy);
    default:
      p.lineTo(b.dx, b.dy);
  }
  return p;
}

class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.steps,
    required this.first,
    required this.at,
    required this.rtl,
    required this.stroke,
    required this.done,
    required this.doneInk,
    required this.here,
    required this.ahead,
    required this.text,
    required this.paper,
    required this.hot,
    required this.hotInk,
    required this.edge,
    required this.label,
    required this.number,
    required this.badge,
    this.textScaler = TextScaler.noScaling,
    this.badgeIds = const {},
    this.badgeText = '',
    this.suggestText = '',
  });

  final Set<int> badgeIds;
  final String badgeText, suggestText;

  final List<RmCourse> steps;
  final int first, at;
  final bool rtl;
  final double stroke;
  final Color done, doneInk, here, ahead, text, paper, hot, hotInk, edge;
  final TextStyle label, number;

  /// The small tag under a station (next lesson / suggested) and the person's text scale for it.
  final TextStyle badge;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final n = steps.length;
    final r = stroke * .95;
    final gaps = [for (var i = 1; i < n; i++) steps[i].kind == 'suggest' ? 1.7 : 1.0];
    final pts = [for (var i = 0; i < n; i++) homeRoadStation(i, n, size, rtl: rtl, inset: r + 4, gaps: gaps)];
    final dir = rtl ? TextDirection.rtl : TextDirection.ltr;
    // the segments first (the stations sit on their ends), the far ones under the near ones
    for (var i = n - 2; i >= 0; i--) {
      final path = homeRoadSegment(i + first, pts[i], pts[i + 1], size.height);
      // the segment INTO the student's station and every one before it is walked
      final walked = i < at;
      final next = i == at;
      final fill = walked ? done : (next ? here : ahead);
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round
            ..color = fill);
      paintPathText(
        canvas,
        text: steps[i + 1].name,
        style: label.copyWith(color: walked ? doneInk : text, fontWeight: FontWeight.w700),
        path: path,
        max: (stroke * .64).clamp(pathTextMin, pathTextMax),
        padding: r + 2,
        direction: dir,
      );
    }
    for (var i = 0; i < n; i++) {
      final s = steps[i];
      final isDone = s.state == RmState.completed, isHere = i == at && !isDone;
      final rad = isHere ? r * 1.12 : r;
      canvas.drawCircle(pts[i], rad, Paint()..color = isDone ? done : (isHere ? hot : paper));
      if (!isDone && !isHere) {
        canvas.drawCircle(
            pts[i],
            rad - 1.5,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = edge);
      }
      if (isDone) {
        final k = rad * .42;
        canvas.drawPath(
            Path()
              ..moveTo(pts[i].dx - k, pts[i].dy)
              ..lineTo(pts[i].dx - k * .25, pts[i].dy + k * .7)
              ..lineTo(pts[i].dx + k, pts[i].dy - k * .65),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.4
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..color = doneInk);
      } else {
        final tp = TextPainter(
          text: TextSpan(text: appDigits('${first + i + 1}'), style: number.copyWith(color: isHere ? hotInk : text, fontWeight: FontWeight.w700)),
          textDirection: dir,
        )..layout();
        tp.paint(canvas, pts[i] - Offset(tp.width / 2, tp.height / 2));
        tp.dispose();
      }
      final tag = (s.kind == 'lesson' || badgeIds.contains(s.id)) ? badgeText : (s.kind == 'suggest' ? suggestText : '');
      if (tag.isNotEmpty) {
        final tp = TextPainter(
          text: TextSpan(text: tag, style: badge.copyWith(color: text)),
          textDirection: dir,
          textScaler: textScaler,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: size.width / (n + .5));
        final dx = (pts[i].dx - tp.width / 2).clamp(0.0, size.width - tp.width);
        tp.paint(canvas, Offset(dx, (pts[i].dy + rad + 2).clamp(0.0, size.height - tp.height)));
        tp.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.steps != steps || old.badgeIds != badgeIds || old.at != at || old.first != first || old.rtl != rtl || old.textScaler != textScaler || old.stroke != stroke || old.done != done || old.paper != paper || old.hot != hot;
}
