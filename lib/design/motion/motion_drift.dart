// lib/design/motion/motion_drift.dart
//
// M16 AppDriftShapes (KIT_SPEC §4.2, §4.5; v11: StuHome's places, sizes and inks): three soft shapes behind a hero, a
// circle in the kit's light accent, a squircle outline in its squiggle accent and an on-hero plus. ONE repeating controller of 4620 s (the common
// period, so nothing jumps at the wrap). A LOOP: parked at the home positions under Reduce motion, outside a
// student area, or past the screen's loop budget. With [scroll], the shapes also shift for a parallax.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show KitSet;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';

import '../app_area.dart';
import '../stu_home_tokens.dart' show StuHome;
import 'motion_gate.dart' show kDeg;
import 'motion_spec.dart';

class AppDriftShapes extends StatefulWidget {
  const AppDriftShapes({super.key, required this.set, this.scroll, this.compact = false, this.clip = Clip.hardEdge});

  final KitSet set;
  final ScrollController? scroll;
  final bool compact;

  /// [Clip.none]: the parts outside the box show too (the bar above a hero draws the tops of the hero's shapes).
  final Clip clip;

  @override
  State<AppDriftShapes> createState() => AppDriftShapesState();
}

class AppDriftShapesState extends State<AppDriftShapes> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync: this, duration: AppMotionSpec.driftPeriod);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // D-1936: it no longer loops, so it leaves the screen's one loop to a live dot. D-1931: the shapes rest at their home positions. Drifting repainted the head's field on every frame, which
    // kept a phone's main thread busy on an idle page and made taps wait.
    controller.stop();
    controller.value = 0;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scroll = widget.scroll;
    final listen = scroll == null ? controller : Listenable.merge([controller, scroll]);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth.isFinite ? box.maxWidth : 0.0;
            return AnimatedBuilder(
              animation: listen,
              builder: (context, _) {
                final moving = controller.isAnimating;
                final t = controller.value;
                final pa = moving ? (1 - math.cos(2 * math.pi * 420 * t)) / 2 : _restA;
                final pb = moving ? (1 - math.cos(2 * math.pi * 308 * t)) / 2 : _restB;
                final pc = moving ? 2 * math.pi * 165 * t : _restC;
                final so = moving && scroll != null && scroll.hasClients ? scroll.offset : 0.0;
                final compact = widget.compact;
                // StuHome .k-hero-shapes (kit.css): the circle and the plus measured from the physical left, the
                // square from the right; in RTL the left is the reading end, mirrored in LTR
                // the area's second accent (kit.css --k-acc2); the brand's home hero takes the kit's light accent
                final circle = widget.set.heroA == c.kit.field.first ? c.kit.decoA : widget.set.b;
                final s1 = compact ? StuHome.heroCirclePhone : StuHome.heroCircleWide;
                final s2 = compact ? StuHome.heroSquarePhone : StuHome.heroSquareWide;
                final s3 = compact ? StuHome.heroPlusPhone : StuHome.heroPlusWide;
                return Stack(clipBehavior: widget.clip, children: [
                  PositionedDirectional(
                    top: (compact ? _circleTopPhone : _circleTopWide) + so * .10,
                    end: compact ? _circleEndPhone : w * _circleEndWide,
                    width: s1,
                    height: s1,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..translateByDouble(22 * pa, -18 * pa, 0, 1)
                        ..rotateZ(8 * pa * kDeg),
                      child: DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, color: circle.withValues(alpha: .20)),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: _squareTop + so * .18,
                    start: w * _squareStart,
                    width: s2,
                    height: s2,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..translateByDouble(22 * pb, -18 * pb, 0, 1)
                        ..rotateZ(-8 * pb * kDeg),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.circular(
                              compact ? StuHome.heroSquareRadiusPhone : StuHome.heroSquareRadiusWide)),
                          border: Border.all(color: c.kit.decoB.withValues(alpha: .40), width: StuHome.heroSquareBorder),
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: (compact ? _plusTopPhone : _plusTopWide) + so * .26,
                    end: w * (compact ? _plusEndPhone : _plusEndWide),
                    width: s3,
                    height: s3,
                    child: Transform.rotate(
                      angle: pc,
                      child: CustomPaint(
                        painter: _PlusPainter(
                            c.onHero.withValues(alpha: .14), compact ? StuHome.heroPlusBarPhone : StuHome.heroPlusBarWide),
                      ),
                    ),
                  ),
                ]);
              },
            );
          }),
        ),
      ),
    );
  }
}

// where the shapes rest in time: the design's PNG is the frame at about 3.5 s of the three loops (circle, square, plus)
const double _restA = .72, _restB = .46, _restC = math.pi / 4;

// where the shapes rest (kit.css .k-hero-shapes, wide / phone): offsets in px, shares of the hero's width
const double _circleTopWide = -110, _circleTopPhone = -70, _circleEndWide = .06, _circleEndPhone = -20;
const double _squareTop = -54, _squareStart = .44;
const double _plusTopWide = 22, _plusTopPhone = 14, _plusEndWide = .52, _plusEndPhone = .44;

class _PlusPainter extends CustomPainter {
  _PlusPainter(this.color, this.bar);

  final Color color;
  final double bar;

  @override
  void paint(Canvas canvas, Size size) {
    const r = Radius.circular(StuHome.heroPlusRadius);
    final o = size.center(Offset.zero);
    final plus = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: bar, height: size.height), r)),
      Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: size.width, height: bar), r)),
    );
    canvas.drawPath(plus, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PlusPainter old) => old.color != color || old.bar != bar;
}
