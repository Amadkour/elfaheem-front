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
/// or two courses are followed by "Add your next course" · "Keep going".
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
  // every course finished: the student stands at the first station after them, when there is one
  if (at < 0) at = shown.length < 3 ? shown.length : shown.length - 1;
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
    // one or two courses are not a road yet: what comes after them closes it (stations below zero, never opened)
    if (shown.length < 3)
      for (final (i, k) in const ['hv2_road_more', 'hv2_road_s3'].take(4 - shown.length).indexed)
        RmCourse(id: -(i + 1), nameAr: k.tr, nameEn: k.tr, state: RmState.notStarted, current: shown.length + i == at, kind: 'start'),
  ];
  return Journey(source: 'starter', next: steps[at], done: steps.where((x) => x.done).length, total: steps.length, steps: steps);
}

class HomeRoadmapCard extends StatelessWidget {
  const HomeRoadmapCard({super.key, required this.journey, this.onTap, this.onContinue});

  final Journey journey;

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
    final here = steps[at].name;
    final line = ar
        ? 'أنت في المحطة ${appDigits('${at + 1}')} من ${appDigits('${steps.length}')}'
        : 'You are at station ${at + 1} of ${steps.length}';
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
Offset homeRoadStation(int i, int n, Size size, {required bool rtl, required double inset}) {
  const ys = [.74, .60, .22, .66, .30, .70];
  final step = n <= 1 ? 0.0 : (size.width - 2 * inset) / (n - 1);
  final x = n <= 1 ? size.width / 2 : inset + i * step;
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
  });

  final List<RmCourse> steps;
  final int first, at;
  final bool rtl;
  final double stroke;
  final Color done, doneInk, here, ahead, text, paper, hot, hotInk, edge;
  final TextStyle label, number;

  @override
  void paint(Canvas canvas, Size size) {
    final n = steps.length;
    final r = stroke * .95;
    final pts = [for (var i = 0; i < n; i++) homeRoadStation(i, n, size, rtl: rtl, inset: r + 4)];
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
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.steps != steps || old.at != at || old.first != first || old.rtl != rtl || old.stroke != stroke || old.done != done || old.paper != paper || old.hot != hot;
}
