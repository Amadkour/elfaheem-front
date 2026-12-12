// A label that follows a line: flat on a horizontal line, tilted on a slanted one, bent along a curve.
//
// Arabic must stay joined, so the text is NEVER drawn letter by letter and never letter-spaced. The whole string
// is shaped once, as one paragraph (TextPainter), and only then placed:
//   a straight path   the canvas is rotated to the line's angle and the paragraph is painted whole;
//   a curved path     the SHAPED paragraph is painted in thin vertical slices (pathTextSlice wide, overlapping
//                     a little), each slice set on the path's tangent at its own distance. The joins between
//                     letters were made before the bend, so they stay joined.
//
// The size fits the line: planPathText() takes the largest font between [min] and [max] at which the text is no
// longer than the path minus its end padding (fitFontSize, a binary search). A path that would turn the text
// upside down (it runs right to left on screen) is read from its other end.
//
//   planPathText(...)   pure: the size, the direction and the text width. Tests check its bounds.
//   paintPathText(...)  paints on a canvas (a CustomPainter that already draws the line calls this).
//   AppPathText         a widget: the path comes from the box it is given.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'app_fit_text.dart';

/// The smallest and the largest label a line may carry (logical px).
const double pathTextMin = 5, pathTextMax = 14;

/// The width of one slice of a bent label, and how far a slice reaches into its neighbours.
const double pathTextSlice = 1.5, pathTextOverlap = .35;

/// What planPathText decided for one label on one path.
class PathTextPlan {
  const PathTextPlan({
    required this.fontSize,
    required this.textWidth,
    required this.pathLength,
    required this.reversed,
    required this.straight,
    required this.fits,
  });

  /// The font size, between min and max.
  final double fontSize;

  /// The label's width at [fontSize], and the path's length.
  final double textWidth, pathLength;

  /// The path is read from its end (it runs right to left on screen).
  final bool reversed;

  /// One angle all along: the paragraph is painted whole.
  final bool straight;

  /// The whole label is on the path (false only when even min is too long for the line).
  final bool fits;
}

ui.PathMetric? _metricOf(Path path) {
  ui.PathMetric? longest;
  for (final m in path.computeMetrics()) {
    if (longest == null || m.length > longest.length) longest = m;
  }
  return longest;
}

/// The size and direction of [text] on [path].
PathTextPlan planPathText({
  required String text,
  required TextStyle style,
  required Path path,
  double min = pathTextMin,
  double max = pathTextMax,
  double padding = 4,
  TextDirection direction = TextDirection.rtl,
}) {
  final m = _metricOf(path);
  final length = m?.length ?? 0;
  if (m == null || length <= 0 || text.isEmpty) {
    return PathTextPlan(fontSize: min, textWidth: 0, pathLength: length, reversed: false, straight: true, fits: text.isEmpty);
  }
  final room = math.max(0.0, length - padding * 2);
  final size = fitFontSize(text: text, style: style, maxWidth: room, min: min, max: max, direction: direction);
  final tp = TextPainter(text: TextSpan(text: text, style: style.copyWith(fontSize: size)), textDirection: direction, maxLines: 1)
    ..layout();
  final width = tp.width;
  tp.dispose();
  // the middle of the path decides which way is up
  final mid = m.getTangentForOffset(length / 2)!;
  final reversed = mid.vector.dx < -1e-6;
  var straight = true;
  final a0 = m.getTangentForOffset(0)!.vector.direction;
  for (var i = 1; i <= 6; i++) {
    final a = m.getTangentForOffset(length * i / 6)!.vector.direction;
    var d = (a - a0).abs();
    if (d > math.pi) d = 2 * math.pi - d;
    if (d > .012) {
      straight = false;
      break;
    }
  }
  return PathTextPlan(fontSize: size, textWidth: width, pathLength: length, reversed: reversed, straight: straight, fits: width <= room + .01);
}

/// Paints [text] along [path]. [lift] moves the label across the line (negative = above it, 0 = centred on it).
PathTextPlan paintPathText(
  Canvas canvas, {
  required String text,
  required TextStyle style,
  required Path path,
  double min = pathTextMin,
  double max = pathTextMax,
  double padding = 4,
  double lift = 0,
  TextDirection direction = TextDirection.rtl,
}) {
  final plan = planPathText(text: text, style: style, path: path, min: min, max: max, padding: padding, direction: direction);
  final m = _metricOf(path);
  if (m == null || text.isEmpty || plan.pathLength <= 0) return plan;
  final tp = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(fontSize: plan.fontSize)),
    textDirection: direction,
    maxLines: 1,
  )..layout();
  final w = tp.width, h = tp.height, len = plan.pathLength;
  final start = math.max(0.0, (len - w) / 2);

  // the point and the angle at distance s from the READING start of the path
  (Offset, double) at(double s) {
    final d = (plan.reversed ? len - s : s).clamp(0.0, len);
    final t = m.getTangentForOffset(d)!;
    final angle = plan.reversed ? t.vector.direction + math.pi : t.vector.direction;
    return (t.position, angle);
  }

  if (plan.straight) {
    final (p, a) = at(start);
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.rotate(a);
    tp.paint(canvas, Offset(0, lift - h / 2));
    canvas.restore();
  } else {
    final bleed = h; // a slice's clip, generous above and below so marks and tails are kept
    for (var x = 0.0; x < w; x += pathTextSlice) {
      final cx = x + pathTextSlice / 2;
      final (p, a) = at(start + cx);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a);
      canvas.translate(-cx, lift - h / 2);
      canvas.clipRect(Rect.fromLTRB(x - pathTextOverlap, -bleed, x + pathTextSlice + pathTextOverlap, h + bleed));
      tp.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }
  tp.dispose();
  return plan;
}

/// [text] along the path [pathOf] builds for this widget's box. Read once by a screen reader, as the plain text.
class AppPathText extends StatelessWidget {
  const AppPathText(
    this.text, {
    super.key,
    required this.pathOf,
    required this.style,
    this.min = pathTextMin,
    this.max = pathTextMax,
    this.padding = 4,
    this.lift = 0,
  });

  final String text;
  final Path Function(Size size) pathOf;
  final TextStyle style;
  final double min, max, padding, lift;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: CustomPaint(
          painter: _PathTextPainter(text, pathOf, base, min, max, padding, lift, Directionality.of(context)),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _PathTextPainter extends CustomPainter {
  _PathTextPainter(this.text, this.pathOf, this.style, this.min, this.max, this.padding, this.lift, this.direction);
  final String text;
  final Path Function(Size size) pathOf;
  final TextStyle style;
  final double min, max, padding, lift;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) => paintPathText(
        canvas,
        text: text,
        style: style,
        path: pathOf(size),
        min: min,
        max: max,
        padding: padding,
        lift: lift,
        direction: direction,
      );

  @override
  bool shouldRepaint(_PathTextPainter old) =>
      old.text != text || old.style != style || old.min != min || old.max != max || old.padding != padding || old.lift != lift || old.direction != direction || old.pathOf != pathOf;
}
