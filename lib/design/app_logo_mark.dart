// lib/design/app_logo_mark.dart
//
// The app's mark as vector strokes: ONE place holds the shape ([AppLogoShape.brand]), and everything that draws
// the mark from code (the logo loader, the boot splash) paints it through [AppLogoPainter]. To give another product
// its own logo, replace [_brandShape] below: nothing else knows the geometry.
//
// The shape is a "pen route": the strokes in list order are one continuous line of the pen (the petrol n, then the
// orange b it runs into), and a branch stroke (the b's stem) grows out of the route where the pen passes its foot.
// The painter draws the part of the route between [AppLogoPainter.tail] and [AppLogoPainter.head] (0 → 1), which
// is all a loader needs to write the mark and wipe it again.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Which of the two brand colours a stroke takes (the painter is handed the colours, so the shape never names one).
enum AppLogoInk { primary, accent }

/// One stroke of the mark, in the shape's own units.
class AppLogoStroke {
  AppLogoStroke({
    required this.path,
    required this.ink,
    this.roundStart = true,
    this.roundEnd = true,
    this.branch = false,
    this.onTop = false,
    this.cut,
  });

  /// One open contour, in the direction the pen travels.
  final Path path;
  final AppLogoInk ink;

  /// The caps of the finished stroke (an end that is still moving is always round).
  final bool roundStart, roundEnd;

  /// A branch is not part of the route: it grows from the point where the route passes its start.
  final bool branch;

  /// Painted after the others (the stroke that crosses over).
  final bool onTop;

  /// An area this stroke is never painted in (the clear gap where another stroke crosses over it).
  final Path? cut;
}

/// The mark: its strokes, their width and the box of its ink.
class AppLogoShape {
  AppLogoShape({required this.bounds, required this.strokeWidth, required this.strokes}) {
    var at = 0.0;
    final metrics = <ui.PathMetric>[];
    for (final s in strokes) {
      metrics.add(s.path.computeMetrics().first);
    }
    final starts = List<double>.filled(strokes.length, 0);
    for (var i = 0; i < strokes.length; i++) {
      if (strokes[i].branch) continue;
      starts[i] = at;
      at += metrics[i].length;
    }
    var span = at;
    for (var i = 0; i < strokes.length; i++) {
      if (!strokes[i].branch) continue;
      starts[i] = _nearestOnRoute(metrics, metrics[i].getTangentForOffset(0)!.position);
      span = math.max(span, starts[i] + metrics[i].length);
    }
    _metrics = metrics;
    _starts = starts;
    _span = span;
  }

  /// The box of the ink (caps included): what gets fitted and centred, so the mark sits optically centred.
  final Rect bounds;
  final double strokeWidth;
  final List<AppLogoStroke> strokes;

  late final List<ui.PathMetric> _metrics;
  late final List<double> _starts;
  late final double _span;

  /// How far along the route (in units) the pen is nearest to [p].
  double _nearestOnRoute(List<ui.PathMetric> metrics, Offset p) {
    var best = 0.0, bestD = double.infinity, at = 0.0;
    for (var i = 0; i < strokes.length; i++) {
      if (strokes[i].branch) continue;
      final m = metrics[i];
      for (var d = 0.0; d <= m.length; d += 0.5) {
        final q = m.getTangentForOffset(d)!.position;
        final dist = (q - p).distanceSquared;
        if (dist < bestD) {
          bestD = dist;
          best = at + d;
        }
      }
      at += m.length;
    }
    return best;
  }

  /// THE app's mark. Built once.
  static final AppLogoShape brand = _brandShape();
}

/// NextBrain 1y-a "Hidden y" (assets/images/logo.svg, viewBox 24 0 194 166, stroke 18): the petrol n runs from its
/// dot over the left loop and down the diagonal, where the orange b takes over: round the right loop, back across
/// the diagonal (cut where the petrol crosses over it) and down into the curl. The b's stem rises from the loop.
AppLogoShape _brandShape() {
  const loopRadius = 34.0; // the two loops of the mark, in its own units (geometry, not a UI radius)
  const loop = Radius.circular(loopRadius);
  final n = Path()
    ..moveTo(40, 132)
    ..lineTo(40, 86)
    ..arcToPoint(const Offset(99.13, 63.08), radius: loop)
    ..lineTo(140.87, 108.92);
  final b = Path()
    ..moveTo(140.87, 108.92)
    ..arcToPoint(const Offset(140.87, 63.08), radius: loop, largeArc: true, clockwise: false)
    ..lineTo(85.7, 123.7)
    ..cubicTo(73.6, 137, 66, 154, 53, 154);
  final stem = Path()
    ..moveTo(148, 54)
    ..lineTo(148, 12);
  // the svg's mask: a butt line of width 30 from (110.6, 75.7) to (129.4, 96.3)
  final gap = Path()
    ..moveTo(121.68, 65.59)
    ..lineTo(140.48, 86.19)
    ..lineTo(118.32, 106.41)
    ..lineTo(99.52, 85.81)
    ..close();
  return AppLogoShape(
    bounds: const Rect.fromLTRB(31, 3, 209, 163),
    strokeWidth: 18,
    strokes: [
      AppLogoStroke(path: n, ink: AppLogoInk.primary, roundEnd: false, onTop: true),
      AppLogoStroke(path: b, ink: AppLogoInk.accent, cut: gap),
      AppLogoStroke(path: stem, ink: AppLogoInk.accent, branch: true),
    ],
  );
}

/// Paints the mark, or the part of it the pen has written: from [tail] to [head] along the route (0 → 1).
/// [ghost] is the opacity of the whole mark drawn faintly underneath (the loader's track; 0 = none).
class AppLogoPainter extends CustomPainter {
  AppLogoPainter({
    required this.primary,
    required this.accent,
    this.head = 1,
    this.tail = 0,
    this.ghost = 0,
    AppLogoShape? shape,
    super.repaint,
  }) : shape = shape ?? AppLogoShape.brand;

  final Color primary, accent;
  final double head, tail, ghost;
  final AppLogoShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final b = shape.bounds;
    final k = math.min(size.width / b.width, size.height / b.height);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    canvas.translate(-b.center.dx, -b.center.dy);
    if (ghost > 0 && (tail > 0 || head < 1)) {
      // one layer, so the overlaps (caps, the crossing) do not show through the faint ink
      canvas.saveLayer(b.inflate(1), Paint()..color = Color.fromRGBO(0, 0, 0, ghost.clamp(0.0, 1.0)));
      _strokes(canvas, 0, 1);
      canvas.restore();
    }
    if (head > tail) _strokes(canvas, tail.clamp(0.0, 1.0), head.clamp(0.0, 1.0));
    canvas.restore();
  }

  void _strokes(Canvas canvas, double from, double to) {
    final a = from * shape._span, z = to * shape._span;
    for (final top in const [false, true]) {
      for (var i = 0; i < shape.strokes.length; i++) {
        final s = shape.strokes[i];
        if (s.onTop != top) continue;
        final m = shape._metrics[i];
        final lo = (a - shape._starts[i]).clamp(0.0, m.length), hi = (z - shape._starts[i]).clamp(0.0, m.length);
        if (hi <= lo) continue;
        final paint = Paint()
          ..isAntiAlias = true
          ..color = s.ink == AppLogoInk.primary ? primary : accent;
        final line = Paint()
          ..isAntiAlias = true
          ..color = paint.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = shape.strokeWidth
          ..strokeJoin = StrokeJoin.round;
        final cut = s.cut;
        if (cut != null) {
          canvas.save();
          canvas.clipPath(Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(shape.bounds.inflate(shape.strokeWidth))
            ..addPath(cut, Offset.zero));
        }
        canvas.drawPath(lo == 0 && hi == m.length ? s.path : m.extractPath(lo, hi), line);
        final r = shape.strokeWidth / 2;
        if (lo > 0 || s.roundStart) canvas.drawCircle(m.getTangentForOffset(lo)!.position, r, paint);
        if (hi < m.length || s.roundEnd) canvas.drawCircle(m.getTangentForOffset(hi)!.position, r, paint);
        if (cut != null) canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(AppLogoPainter old) =>
      old.primary != primary ||
      old.accent != accent ||
      old.head != head ||
      old.tail != tail ||
      old.ghost != ghost ||
      old.shape != shape;
}
