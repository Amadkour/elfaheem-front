// lib/design/app_fold_head.dart — the folding head (D-1900).
//
// The page's top bar and its hero are ONE container in the hero colours, with a carved bottom edge (a scoop under
// the reading start, a crest, a long tail rising to the end) instead of a straight line. Scrolling folds the
// container into a bar of the usual toolbar height that keeps a smaller carve, and the body's first cards ride up
// over the carve. A gold line and a small light travel along the edge and the carve breathes slowly (a decorative
// loop, parked under Reduce motion).
//
//   AppFoldHead(toolbar: (context, fold) => …, hero: AppHero(surface: false, …), body: …, onRefresh: …)
//   AppFoldTitle(open: 'Home', folded: 'Good evening, Faisal', fold: fold)   the bar's title, cross-folding
//   AppCarveClipper / appCarveEdge                                          the carved edge (mirrors in RTL)
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../config/theme/theme_config_provider.dart';
import 'app_area.dart';
import 'app_display.dart' show syncMotionLoop;
import 'app_hero.dart';
import 'app_refresh.dart';
import 'app_tokens.dart';
import 'chrome_button.dart' show ChromeBar;

/// The open bottom edge of a box of [size] whose straight bottom would sit at `size.height - depth`: from the
/// reading end to the reading start. [phase] (−1 … 1) slides the scoop a little (the breath).
Path appCarveEdge(Size size, double depth, {required bool rtl, double phase = 0}) {
  final w = size.width, d = depth, b = size.height - depth;
  final sh = 0.035 * phase;
  // f: 0 at the reading start, 1 at the reading end
  double x(double f) => rtl ? w * (1 - f) : w * f;
  final p = Path()..moveTo(x(1), b - d * 0.25);
  p.cubicTo(x(0.80 + sh), b - d * 0.45, x(0.66 + sh), b + d * 0.10, x(0.50 + sh), b + d * 0.55);
  p.cubicTo(x(0.36 + sh), b + d * 0.95, x(0.16 + sh), b + d, x(0.06), b + d * 0.55);
  p.quadraticBezierTo(x(0.02), b + d * 0.35, x(0), b + d * 0.10);
  return p;
}

/// The whole carved box (the top edge straight, the bottom [appCarveEdge]).
Path appCarvePath(Size size, double depth, {required bool rtl, double phase = 0}) {
  final edge = appCarveEdge(size, depth, rtl: rtl, phase: phase);
  final w = size.width, b = size.height - depth;
  final endX = rtl ? 0.0 : w, startX = rtl ? w : 0.0;
  return Path()
    ..moveTo(startX, 0)
    ..lineTo(endX, 0)
    ..lineTo(endX, b - depth * 0.25)
    ..extendWithPath(edge, Offset.zero)
    ..lineTo(startX, 0)
    ..close();
}

/// Clips to [appCarvePath].
class AppCarveClipper extends CustomClipper<Path> {
  const AppCarveClipper({required this.depth, required this.rtl, this.phase = 0});

  final double depth;
  final bool rtl;
  final double phase;

  @override
  Path getClip(Size size) => appCarvePath(size, depth, rtl: rtl, phase: phase);

  @override
  bool shouldReclip(AppCarveClipper old) => old.depth != depth || old.rtl != rtl || old.phase != phase;
}

/// The gold line along the carve's tail and crest, and the small light that travels on it.
class _CarveAccent extends CustomPainter {
  _CarveAccent({
    required this.depth,
    required this.rtl,
    required this.phase,
    required this.ink,
    required this.opacity,
    required this.travel,
    this.shadow,
    this.shadowElevation = 0,
  });

  final double depth;
  final bool rtl;
  final double phase;
  final Color ink;
  final double opacity;

  /// 0 … 1: where the light is along the line.
  final double travel;

  /// The folded bar's drop shadow (null = none).
  final Color? shadow;
  final double shadowElevation;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadow != null && shadowElevation > 0) {
      canvas.drawShadow(appCarvePath(size, depth, rtl: rtl, phase: phase), shadow!, shadowElevation, false);
    }
    if (opacity <= 0) return;
    final edge = appCarveEdge(size, depth, rtl: rtl, phase: phase);
    final m = edge.computeMetrics().firstOrNull;
    if (m == null) return;
    // the line: the tail and the crest (the first 55 % from the reading end), fading at both ends
    final from = m.length * 0.04, to = m.length * 0.58;
    final line = m.extractPath(from, to);
    final a = m.getTangentForOffset(from)!.position, z = m.getTangentForOffset(to)!.position;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = AppBorder.line - AppBorder.hairline / 2
      ..shader = LinearGradient(colors: [
        ink.withValues(alpha: 0),
        ink.withValues(alpha: 0.9 * opacity),
        ink.withValues(alpha: 0.9 * opacity),
        ink.withValues(alpha: 0),
      ], stops: const [0, .25, .7, 1]).createShader(Rect.fromPoints(a, z));
    canvas.drawPath(line, stroke);
    // the travelling light
    final at = m.getTangentForOffset(from + (to - from) * (0.1 + 0.8 * travel))!.position;
    canvas.drawCircle(at, depth * 0.32, Paint()
      ..color = ink.withValues(alpha: 0.35 * opacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, depth * 0.22));
    canvas.drawCircle(at, AppBorder.line, Paint()..color = ink.withValues(alpha: opacity));
  }

  @override
  bool shouldRepaint(_CarveAccent old) =>
      old.depth != depth ||
      old.rtl != rtl ||
      old.phase != phase ||
      old.ink != ink ||
      old.opacity != opacity ||
      old.travel != travel ||
      old.shadow != shadow ||
      old.shadowElevation != shadowElevation;
}

/// The folding head (see the file header).
class AppFoldHead extends StatefulWidget {
  const AppFoldHead({
    super.key,
    required this.toolbar,
    required this.hero,
    required this.body,
    this.onRefresh,
    this.maxWidth = double.infinity,
    this.set,
    this.bottomGap = AppSpace.xl,
  });

  /// The bar's row (title + actions, in the on-hero inks; chrome buttons draw as glass). [fold] goes 0 (open) → 1
  /// (folded into the bar).
  final Widget Function(BuildContext context, double fold) toolbar;

  /// The hero's content on the container ([AppHero] with `surface: false`).
  final Widget hero;
  final Widget body;
  final Future<void> Function()? onRefresh;

  /// The content's width cap (the container itself always spans the page).
  final double maxWidth;
  final KitSet? set;
  final double bottomGap;

  /// True from 700 px (the hero's own wide step).
  static bool wideOf(BuildContext context) => MediaQuery.sizeOf(context).width >= 700;

  @override
  State<AppFoldHead> createState() => _AppFoldHeadState();
}

class _AppFoldHeadState extends State<AppFoldHead> with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  late final AnimationController _breath = AnimationController(vsync: this, duration: AppHeroMetrics.carveBreath);
  double _headH = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotionLoop(context, _breath, reverse: true, rest: 0.5);
  }

  @override
  void dispose() {
    _breath.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _measured(double h) {
    if (mounted && h != _headH) setState(() => _headH = h);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = widget.set ?? AppAreaScope.of(context);
    final wide = AppFoldHead.wideOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final top = MediaQuery.paddingOf(context).top;
    final barH = top + (wide ? AppDashSize.topBarWide : AppDashSize.topBarPhone);
    final depth = wide ? AppHeroMetrics.carveWide : AppHeroMetrics.carvePhone;
    final barDepth = wide ? AppHeroMetrics.carveBarWide : AppHeroMetrics.carveBarPhone;
    final overlap = wide ? AppHeroMetrics.carveOverlapWide : AppHeroMetrics.carveOverlapPhone;
    final ink = c.kit.warmOnDark;

    Widget capped(Widget child) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: widget.maxWidth), child: child),
        );
    double phase() => _breath.value * 2 - 1;

    // the open container: the bar's room, the hero, the carve — one surface
    final container = _SizeReport(
      onHeight: _measured,
      child: AnimatedBuilder(
        animation: _breath,
        builder: (context, child) => CustomPaint(
          foregroundPainter: _CarveAccent(
            depth: depth,
            rtl: rtl,
            phase: phase(),
            ink: ink,
            opacity: 1,
            travel: _breath.value,
          ),
          child: ClipPath(clipper: AppCarveClipper(depth: depth, rtl: rtl, phase: phase()), child: child),
        ),
        child: AppHeroSurface(
          set: s,
          child: Padding(
            padding: EdgeInsets.only(top: barH, bottom: depth * 0.8),
            // the hero's content drifts up a little slower than the page and fades before it slides under the bar
            child: AnimatedBuilder(
              animation: _scroll,
              builder: (context, child) {
                final off = _scroll.hasClients ? math.max(0.0, _scroll.offset) : 0.0;
                // gone before its first line reaches the bar's title
                final fade = (1 - off / math.max(1.0, (barH - top) * 2.2)).clamp(0.0, 1.0);
                return Opacity(
                  opacity: fade,
                  child: Transform.translate(offset: Offset(0, off * 0.35), child: child),
                );
              },
              child: capped(widget.hero),
            ),
          ),
        ),
      ),
    );

    Widget scroll = CustomScrollView(
      controller: _scroll,
      physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: AppHeroOverlap(overlap: overlap, hero: container, body: capped(widget.body))),
        SliverToBoxAdapter(child: SizedBox(height: widget.bottomGap)),
      ],
    );
    if (widget.onRefresh != null) scroll = AppRefresh(onRefresh: widget.onRefresh!, edgeOffset: barH, child: scroll);

    final bar = AnimatedBuilder(
      animation: Listenable.merge([_scroll, _breath]),
      builder: (context, _) {
        final off = _scroll.hasClients ? math.max(0.0, _scroll.offset) : 0.0;
        // folded once the first cards reach the bar
        final span = math.max(1.0, _headH - barH - overlap - depth * 0.4);
        final t = _headH == 0 ? 0.0 : Curves.easeInOut.transform((off / span).clamp(0.0, 1.0));
        // the bar's own surface, line and shadow come in over the second half (the container still shows before)
        final u = ((t - 0.4) / 0.6).clamp(0.0, 1.0);
        return SizedBox(
          height: barH + barDepth,
          child: Stack(clipBehavior: Clip.none, children: [
            if (u > 0 && _headH > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    // the shadow under the folded bar, then the container's own paint at the same place
                    painter: _CarveAccent(
                      depth: barDepth,
                      rtl: rtl,
                      phase: phase(),
                      ink: ink,
                      opacity: 0,
                      travel: 0,
                      shadow: c.shadowTone,
                      shadowElevation: AppSpace.xs * u,
                    ),
                    child: ClipPath(
                      clipper: AppCarveClipper(depth: barDepth, rtl: rtl, phase: phase()),
                      child: Opacity(
                        opacity: u,
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minHeight: _headH,
                          maxHeight: _headH,
                          child: Transform.translate(
                            // the slice of the container under the bar; past its end, its last slice
                            offset: Offset(0, -math.min(off, math.max(0.0, _headH - barH - barDepth - depth))),
                            child: AppHeroSurface(set: s, shapes: false, child: const SizedBox.expand()),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (u > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _CarveAccent(
                      depth: barDepth,
                      rtl: rtl,
                      phase: phase(),
                      ink: ink,
                      opacity: u,
                      travel: _breath.value,
                    ),
                  ),
                ),
              ),
            Positioned(
              top: top,
              left: 0,
              right: 0,
              height: barH - top,
              child: ChromeBar(
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: c.onHero),
                  child: IconTheme.merge(data: IconThemeData(color: c.onHero), child: widget.toolbar(context, t)),
                ),
              ),
            ),
          ]),
        );
      },
    );

    return Stack(children: [
      Positioned.fill(child: scroll),
      Positioned(top: 0, left: 0, right: 0, child: bar),
    ]);
  }
}

/// The bar's title: [open] while the head is open; as it folds, [open] lifts away and [folded] rises in its place.
class AppFoldTitle extends StatelessWidget {
  const AppFoldTitle({super.key, required this.open, this.folded, required this.fold, this.crumb});

  final String open;
  final String? folded;
  final double fold;

  /// A small line above [open] (the breadcrumb's parent); null = none.
  final String? crumb;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = AppType.section(context).copyWith(color: c.onHero, height: 1.25);
    final f = folded;
    final swap = f == null ? 0.0 : Curves.easeInOut.transform(((fold - 0.45) / 0.45).clamp(0.0, 1.0));
    final lift = AppSpace.md;
    Widget line(String text, double opacity, double dy) => Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
          ),
        );
    final openPart = crumb == null
        ? line(open, 1 - swap, -lift * swap)
        : Opacity(
            opacity: 1 - swap,
            child: Transform.translate(
              offset: Offset(0, -lift * swap),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(crumb!,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                Text(open, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
              ]),
            ),
          );
    return Semantics(
      header: true,
      label: swap > 0.5 && f != null ? f : open,
      excludeSemantics: true,
      child: ClipRect(
        child: Stack(alignment: AlignmentDirectional.centerStart, children: [
          openPart,
          if (f != null && swap > 0) line(f, swap, lift * (1 - swap)),
        ]),
      ),
    );
  }
}

/// Reports its child's height after each layout that changes it (on the next frame).
class _SizeReport extends SingleChildRenderObjectWidget {
  const _SizeReport({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSizeReport(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderSizeReport renderObject) => renderObject.onHeight = onHeight;
}

class _RenderSizeReport extends RenderProxyBox {
  _RenderSizeReport(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (h != _last) {
      _last = h;
      WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(h));
    }
  }
}
