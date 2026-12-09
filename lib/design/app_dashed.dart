// lib/design/app_dashed.dart — a dashed outline around any shape.
//
//   AppDashedPainter  paints a soft fill and a dashed line along a shape: a rounded rectangle ([radius], directional
//                     corners resolved by the text direction), a circle ([circle]) or any path ([shape]).
//   AppDashedBox      the painter behind a child, the usual way in.
//   appDashPath       a path cut into dashes (pure).
//
// The "More" item at the end of a row of cards is a ghost of its siblings drawn with it (the student home's rows):
// same size and shape, a dashed line instead of a solid one, a soft tint, the way forward where the picture is.
// Colours come from the caller (`context.colors`); the line's width and rhythm are AppBorder tokens.
library;

import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

import 'app_tokens.dart';

/// [source] cut into dashes [dash] long with [gap] between them, along every contour. Pure.
Path appDashPath(Path source, {double dash = AppBorder.dash, double gap = AppBorder.dashGap}) {
  final out = Path();
  if (dash <= 0) return out;
  for (final PathMetric m in source.computeMetrics()) {
    // the rhythm is stretched a little so a closed contour ends on a whole dash and gap
    final step = dash + gap;
    final n = (m.length / step).round();
    final k = n > 0 && m.isClosed ? m.length / (n * step) : 1.0;
    for (var d = 0.0; d < m.length; d += step * k) {
      out.addPath(m.extractPath(d, d + dash * k), Offset.zero);
    }
  }
  return out;
}

class AppDashedPainter extends CustomPainter {
  const AppDashedPainter({
    required this.color,
    this.fill,
    this.radius = BorderRadius.zero,
    this.circle = false,
    this.shape,
    this.textDirection = TextDirection.ltr,
    this.width = AppBorder.strong,
    this.dash = AppBorder.dash,
    this.gap = AppBorder.dashGap,
  });

  final Color color;
  final Color? fill;
  final BorderRadiusGeometry radius;
  final bool circle;

  /// Any outline in the painted box (wins over [radius] and [circle]).
  final Path Function(Size size)? shape;
  final TextDirection textDirection;
  final double width, dash, gap;

  Path _outline(Size size) {
    if (shape != null) return shape!(size);
    // the line sits inside the box: half its width in from every edge
    final box = (Offset.zero & size).deflate(width / 2);
    if (circle) return Path()..addOval(Rect.fromCircle(center: box.center, radius: box.shortestSide / 2));
    return Path()..addRRect(radius.resolve(textDirection).toRRect(box));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = _outline(size);
    if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
    canvas.drawPath(
        appDashPath(path, dash: dash, gap: gap),
        Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..color = color);
  }

  @override
  bool shouldRepaint(AppDashedPainter old) =>
      old.color != color ||
      old.fill != fill ||
      old.radius != radius ||
      old.circle != circle ||
      old.shape != shape ||
      old.textDirection != textDirection ||
      old.width != width ||
      old.dash != dash ||
      old.gap != gap;
}

/// [child] over a dashed outline: a rounded rectangle of [radius], or a circle when [circle].
class AppDashedBox extends StatelessWidget {
  const AppDashedBox({
    super.key,
    required this.color,
    this.fill,
    this.radius = BorderRadius.zero,
    this.circle = false,
    this.shape,
    this.width = AppBorder.strong,
    this.child,
  });

  final Color color;
  final Color? fill;
  final BorderRadiusGeometry radius;
  final bool circle;
  final Path Function(Size size)? shape;
  final double width;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: AppDashedPainter(
          color: color,
          fill: fill,
          radius: radius,
          circle: circle,
          shape: shape,
          width: width,
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        ),
        child: child,
      );
}
