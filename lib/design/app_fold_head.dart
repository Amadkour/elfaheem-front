// lib/design/app_fold_head.dart — the folding head and the shell's green field (D-1900).
//
// The shell's chrome (the sidebar on a wide window, the phone bar) and the page's head share ONE green field: one
// gradient laid over the whole window ([AppFieldScope]) that every green part paints its own piece of
// ([AppFieldPaint]), so the sidebar, the head and the bar read as one frame around the page's light canvas. The
// canvas meets the frame with rounded inner corners ([AppFieldEars] above the phone bar, the head's join beside the
// sidebar).
//
// The page's top bar and its hero are one carved piece of that field: a long, smooth S edge (low under the reading
// start, rising to the end) instead of a straight line. Scrolling lifts the canvas: the head shrinks into a bar of
// the usual toolbar height that keeps a smaller carve, while the first cards ride over the edge. A gold line and a
// small light travel along the edge, and the edge breathes slowly (a decorative loop, parked under Reduce motion).
//
//   AppFieldScope(child: …)                                  the window the field is laid over (the shells)
//   AppFieldPaint(child: …)                                  paints its piece of the field under its child
//   AppFieldEars(radius: …)                                  the canvas's rounded bottom corners above the phone bar
//   AppFoldHead(toolbar: (context, fold) => …, hero: AppHero(surface: false, …), body: …, joinStart: …)
//   AppFoldTitle(open: 'Home', folded: 'Good evening, Faisal', fold: fold)
library;

import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../config/theme/theme_config_provider.dart';
import 'app_area.dart';
import 'app_hero.dart';
import 'app_refresh.dart';
import 'app_tokens.dart';
import 'chrome_button.dart' show ChromeBar;
import 'motion/motion_drift.dart' show AppDriftShapes;

// ─────────────────────────────────────────────────────────────────────────────
// THE FIELD
// ─────────────────────────────────────────────────────────────────────────────

/// The field's gradient over a window of [size]: the brand light at the reading start, top, spreading as a wide
/// ellipse into the ink and the deep green (the sidebar's own fill, laid over the whole window).
Gradient appFieldGradient(BuildContext context, Size size) {
  final k = context.colors.kit;
  final center = AlignmentDirectional.topStart.resolve(Directionality.of(context));
  return RadialGradient(
    center: center,
    radius: 1,
    colors: k.field,
    stops: const [0, .45, 1],
    transform: AppEllipseTransform(center, 1.1, 0.95),
  );
}

/// Stretches a radial gradient's circle (radius 1 = the box's shortest side) into an ellipse [fx] times the box's
/// width across and [fy] times its height down, about [center]: CSS `radial-gradient(fx*100% fy*100% at …)`.
class AppEllipseTransform extends GradientTransform {
  const AppEllipseTransform(this.center, this.fx, this.fy);

  final Alignment center;
  final double fx, fy;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final s = bounds.shortestSide;
    if (s <= 0) return null;
    final c = center.withinRect(bounds);
    final sx = fx * bounds.width / s, sy = fy * bounds.height / s;
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

/// The window the field is laid over: every [AppFieldPaint] under it paints its piece of the same gradient.
class AppFieldScope extends StatefulWidget {
  const AppFieldScope({super.key, required this.child});

  final Widget child;

  static GlobalKey? keyOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_FieldScopeData>()?.box;

  @override
  State<AppFieldScope> createState() => _AppFieldScopeState();
}

class _AppFieldScopeState extends State<AppFieldScope> {
  final _box = GlobalKey();

  @override
  Widget build(BuildContext context) => _FieldScopeData(box: _box, child: KeyedSubtree(key: _box, child: widget.child));
}

class _FieldScopeData extends InheritedWidget {
  const _FieldScopeData({required this.box, required super.child});

  final GlobalKey box;

  @override
  bool updateShouldNotify(_FieldScopeData oldWidget) => oldWidget.box != box;
}

/// Paints its piece of the field (the whole field is the [AppFieldScope]'s window; without a scope, its own box) under
/// [child]. Place it where it does not scroll: the piece is worked out from where the box sits in the window.
class AppFieldPaint extends SingleChildRenderObjectWidget {
  const AppFieldPaint({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFieldPaint(AppFieldScope.keyOf(context), context, Scrollable.maybeOf(context)?.position);

  @override
  void updateRenderObject(BuildContext context, _RenderFieldPaint renderObject) => renderObject
    ..scope = AppFieldScope.keyOf(context)
    ..host = context
    ..scroll = Scrollable.maybeOf(context)?.position;
}

class _RenderFieldPaint extends RenderProxyBox {
  _RenderFieldPaint(this.scope, this.host, this._scroll);

  GlobalKey? scope;
  BuildContext host;

  // inside a scroll view the piece moves under the content: repaint on every scroll (the field stays put)
  ScrollPosition? _scroll;
  set scroll(ScrollPosition? v) {
    if (v == _scroll) return;
    if (attached) _scroll?.removeListener(markNeedsPaint);
    _scroll = v;
    if (attached) _scroll?.addListener(markNeedsPaint);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scroll?.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _scroll?.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final origin = scope?.currentContext?.findRenderObject();
    var field = offset & size;
    if (origin is RenderBox && origin.hasSize && origin != this) {
      try {
        final at = localToGlobal(Offset.zero, ancestor: origin);
        field = Rect.fromLTWH(offset.dx - at.dx, offset.dy - at.dy, origin.size.width, origin.size.height);
      } catch (_) {
        // not under the scope's box after all: its own box
      }
    }
    final dir = Directionality.maybeOf(host) ?? TextDirection.ltr;
    context.canvas.drawRect(
      offset & size,
      Paint()..shader = appFieldGradient(host, field.size).createShader(field, textDirection: dir),
    );
    super.paint(context, offset);
  }
}

/// The canvas's two rounded bottom corners where it meets a green bar under it (the phone bar): a strip [radius]
/// high whose two corners are the field.
class AppFieldEars extends StatelessWidget {
  const AppFieldEars({super.key, this.radius = AppHeroMetrics.carveJoinNav});

  final double radius;

  @override
  Widget build(BuildContext context) => context.colors.kit.gradient
      // v11: a gradient kit has no field around the canvas, so no corners to round into it
      ? const SizedBox.shrink()
      : IgnorePointer(
        child: SizedBox(
          height: radius,
          child: ClipPath(clipper: _EarsClipper(radius), child: const AppFieldPaint(child: SizedBox.expand())),
        ),
      );
}

class _EarsClipper extends CustomClipper<Path> {
  const _EarsClipper(this.r);

  final double r;

  @override
  Path getClip(Size size) {
    final w = size.width;
    return Path()
      ..moveTo(0, 0)
      ..arcToPoint(Offset(r, r), radius: Radius.circular(r), clockwise: false)
      ..lineTo(0, r)
      ..close()
      ..moveTo(w, 0)
      ..arcToPoint(Offset(w - r, r), radius: Radius.circular(r))
      ..lineTo(w, r)
      ..close();
  }

  @override
  bool shouldReclip(_EarsClipper old) => old.r != r;
}

/// The phone bar's wave (D-1900): a strip [height] high over the bar whose lower part is the field under one long S
/// (low at the reading start, high at the reading end — the head's S turned around), with the head's gold line on it.
class AppFieldWave extends StatelessWidget {
  const AppFieldWave({super.key, this.height});

  /// Default: [AppHeroMetrics.sweepNav] with a sweep, else [AppHeroMetrics.carveNav].
  final double? height;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final ink = context.colors.kit.warmOnDark;
    return IgnorePointer(
      child: SizedBox(
        height: height ?? (appEdgeSweep ? AppHeroMetrics.sweepNav : AppHeroMetrics.carveNav),
        child: CustomPaint(
          foregroundPainter: appEdgeSweep ? null : _WaveLine(rtl: rtl, ink: ink),
          child: ClipPath(clipper: _WaveClipper(rtl), child: const AppFieldPaint(child: SizedBox.expand())),
        ),
      ),
    );
  }
}

/// The phone bar's top edge: the top bar's waves turned upside down (the green reaches highest where the top's
/// reaches lowest).
Path _waveEdge(Size size, bool rtl) {
  final w = size.width, h = size.height;
  double x(double f) => rtl ? w * (1 - f) : w * f;
  final n = appWaveCount(w);
  final count = math.max(2, (w / _waveStep).ceil());
  final p = Path()..moveTo(x(0), 0);
  for (var i = 1; i <= count; i++) {
    final f = i / count;
    // A3's dip with flat ends on the phone bar (the bar's corners stay square, no spikes)
    final a = appEdgeStyle == AppEdgeStyle.swell ? 0.5 - 0.5 * math.cos(2 * math.pi * f) : appEdgeAt(f, n);
    p.lineTo(x(f), h * a);
  }
  return p;
}

/// The sidebar's wavy edge over the page's start side (D-1900 v3): a strip [AppHeroMetrics.waveSide] wide whose
/// start part is the field, its inner edge waving down from the top bar's corner (0 there, so the two edges are one
/// line) to the bottom.
class AppSideWave extends StatelessWidget {
  const AppSideWave({super.key, this.barDepth = 0});

  /// With a sweep: where the bar's edge meets the side (the strip then starts at the page's top and rounds into it).
  final double barDepth;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ClipPath(
          clipper: _SideWaveClipper(Directionality.of(context) == TextDirection.rtl, barDepth),
          child: const AppFieldPaint(child: SizedBox.expand()),
        ),
      );
}

class _SideWaveClipper extends CustomClipper<Path> {
  const _SideWaveClipper(this.rtl, this.barDepth);

  final bool rtl;
  final double barDepth;

  @override
  Path getClip(Size size) {
    final a = size.width, h = size.height;
    double x(double d) => rtl ? a - d : d;
    if (appEdgeSweep) {
      // the side's edge from the bar's edge down, a fillet of the bar's corner radius joining the two
      const r = AppHeroMetrics.carveJoinBar;
      final top = barDepth, span = math.max(1.0, h - top);
      final p = Path()
        ..moveTo(x(0), 0)
        ..lineTo(x(a), 0)
        ..lineTo(x(a), top);
      for (var y = top; y <= h; y += _waveStep) {
        final d = y - top;
        final fillet = d < r ? r - math.sqrt(r * r - (r - d) * (r - d)) : 0.0;
        final reach = math.min(a, a * _sideSweepAt(d / span) + fillet);
        p.lineTo(x(reach), y);
      }
      return p
        ..lineTo(x(0), h)
        ..close();
    }
    final m = appWaveCount(h);
    final count = math.max(2, (h / _waveStep).ceil());
    final p = Path()..moveTo(x(0), 0);
    for (var i = 1; i <= count; i++) {
      final t = i / count;
      p.lineTo(x(a * appWaveAt(t, m)), h * t);
    }
    return p
      ..lineTo(x(0), h)
      ..close();
  }

  @override
  bool shouldReclip(_SideWaveClipper old) => old.rtl != rtl || old.barDepth != barDepth;
}

class _WaveClipper extends CustomClipper<Path> {
  const _WaveClipper(this.rtl);

  final bool rtl;

  @override
  Path getClip(Size size) {
    final x1 = rtl ? 0.0 : size.width, x0 = size.width - x1;
    return _waveEdge(size, rtl)
      ..lineTo(x1, size.height)
      ..lineTo(x0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_WaveClipper old) => old.rtl != rtl;
}

class _WaveLine extends CustomPainter {
  _WaveLine({required this.rtl, required this.ink});

  final bool rtl;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final m = _waveEdge(size, rtl).computeMetrics().firstOrNull;
    if (m == null || m.length <= 0) return;
    final from = m.length * 0.2, to = m.length * 0.9;
    final a = m.getTangentForOffset(from)!.position, z = m.getTangentForOffset(to)!.position;
    canvas.drawPath(
      m.extractPath(from, to),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = AppBorder.strong
        ..shader = LinearGradient(colors: [
          ink.withValues(alpha: 0),
          ink.withValues(alpha: 0.85),
          ink.withValues(alpha: 0.85),
          ink.withValues(alpha: 0),
        ], stops: const [0, .3, .7, 1]).createShader(Rect.fromPoints(a, z)),
    );
  }

  @override
  bool shouldRepaint(_WaveLine old) => old.rtl != rtl || old.ink != ink;
}

// ─────────────────────────────────────────────────────────────────────────────
// THE CARVE
// ─────────────────────────────────────────────────────────────────────────────

/// The frame edge's shape (D-1900 v4, the owner's trial of A1 / A3): [waves] the repeated waves, [cornerSweep]
/// (A1) deepest at the corner by the sidebar and thinning towards the far edge, [swell] (A3) thick at both ends and
/// thin in the middle, so the page under it looks gently swollen.
enum AppEdgeStyle { waves, cornerSweep, swell }

/// The edge shape every carve, bar and sidebar edge draws.
AppEdgeStyle appEdgeStyle = AppEdgeStyle.swell;

/// True for the one-sweep shapes (no repeat, no corner arc: the sidebar's edge meets the bar's on a fillet).
bool get appEdgeSweep => appEdgeStyle != AppEdgeStyle.waves;

/// The bar's edge depth where it sits.
double appBarDepth({required bool wide}) => appEdgeSweep
    ? (wide ? AppHeroMetrics.sweepBarWide : AppHeroMetrics.sweepBarPhone)
    : (wide ? AppHeroMetrics.carveBarWide : AppHeroMetrics.carveBarPhone);

/// The corner arc between the bar's edge and the sidebar (none with a sweep: the side edge's fillet makes it).
double get appBarJoin => AppHeroMetrics.carveJoinBar;

/// The edge's height at [f] along a top edge (0 at the reading start, where the green reaches lowest; 1 = as high as
/// [depth] allows).
double appEdgeAt(double f, double n, [double phase = 0]) => switch (appEdgeStyle) {
      AppEdgeStyle.waves => appWaveAt(f, n, phase),
      AppEdgeStyle.cornerSweep => 1 - (1 - f) * (1 - f),
      AppEdgeStyle.swell => math.sin(math.pi * (f + 0.04 * phase * math.sin(math.pi * f))),
    };

/// The sidebar edge's reach at [t] (0 at the top, 1 at the bottom) as a share of its widest, for the sweeps.
double _sideSweepAt(double t) => switch (appEdgeStyle) {
      AppEdgeStyle.swell => 0.25 + 0.75 * (1 - math.sin(math.pi * t)),
      _ => 0.18 + 0.82 * (1 - t) * (1 - t),
    };

/// How many waves an edge [length] px long carries (D-1900 v3): one every [AppHeroMetrics.wavePeriod] px, in halves,
/// at least one.
double appWaveCount(double length) => math.max(1, (length / AppHeroMetrics.wavePeriod * 2).round() / 2);

/// The wave's height at [f] (0 … 1 along an edge carrying [n] waves): 0 at the edge's start, 1 on a crest. [phase]
/// (−1 … 1) slides the crests a little while both ends stay put (the breath).
double appWaveAt(double f, double n, [double phase = 0]) {
  final g = f + 0.06 * phase * math.sin(math.pi * f);
  return 0.5 - 0.5 * math.cos(2 * math.pi * n * g);
}

/// The gradient kit's phone bar blurs what scrolls under it (StuHome .k-mtop, backdrop-filter: blur(12px)).
const double _barBlur = 12;

/// One point every few px along a wave.
const double _waveStep = 4;

/// The carve's open bottom edge on a box of [size] (D-1900 v3, the owner's sketch): gentle waves, one every
/// [AppHeroMetrics.wavePeriod] px, from the reading end to the reading start, between `size.height - join` (the
/// lowest, where the edge meets the start side) and [depth] above it. [join] > 0 leaves room for the rounded corner
/// at the start ([appCarvePath] draws it); [phase] (−1 … 1) slides the crests a little (the breath).
Path appCarveEdge(Size size, double depth, {required bool rtl, double join = 0, double phase = 0}) {
  final w = size.width, low = size.height - join;
  final span = math.max(0.0, w - join);
  // d: the distance from the reading start
  double x(double d) => rtl ? w - d : d;
  final n = appWaveCount(span);
  final count = math.max(2, (span / _waveStep).ceil());
  final p = Path();
  for (var i = count; i >= 0; i--) {
    final f = i / count;
    final px = x(join + span * f), py = low - depth * appEdgeAt(f, n, phase);
    if (i == count) {
      p.moveTo(px, py);
    } else {
      p.lineTo(px, py);
    }
  }
  return p;
}

/// The whole carved piece: the top edge straight, the bottom [appCarveEdge], and with [join] > 0 a rounded corner
/// at the reading start that turns the edge down into the start side (where the sidebar meets the canvas).
Path appCarvePath(Size size, double depth, {required bool rtl, double join = 0, double phase = 0}) {
  final w = size.width, h = size.height, low = h - join;
  double x(double f) => rtl ? w * (1 - f) : w * f;
  final p = Path()
    ..moveTo(x(0), 0)
    ..lineTo(x(1), 0)
    ..lineTo(x(1), low - depth * appEdgeAt(1, appWaveCount(math.max(0.0, w - join)), phase))
    ..extendWithPath(appCarveEdge(size, depth, rtl: rtl, join: join, phase: phase), Offset.zero);
  if (join > 0) p.arcToPoint(Offset(x(0), h), radius: Radius.circular(join), clockwise: rtl);
  return p
    ..lineTo(x(0), 0)
    ..close();
}

/// Clips to [appCarvePath].
class AppCarveClipper extends CustomClipper<Path> {
  const AppCarveClipper({required this.depth, required this.rtl, this.join = 0, this.phase = 0});

  final double depth, join, phase;
  final bool rtl;

  @override
  Path getClip(Size size) => appCarvePath(size, depth, rtl: rtl, join: join, phase: phase);

  @override
  bool shouldReclip(AppCarveClipper old) =>
      old.depth != depth || old.rtl != rtl || old.join != join || old.phase != phase;
}

/// The gold line along the middle of the S, the small light that travels on it, and (folded) the bar's shadow.
class AppCarveAccent extends CustomPainter {
  AppCarveAccent({
    required this.depth,
    required this.join,
    required this.rtl,
    required this.phase,
    required this.ink,
    required this.opacity,
    required this.travel,
    this.shadow,
    this.shadowElevation = 0,
  });

  final double depth, join, phase, opacity, travel, shadowElevation;
  final bool rtl;
  final Color ink;
  final Color? shadow;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadow != null && shadowElevation > 0) {
      // a soft shade under the edge only (a path shadow would also fall along the sides, onto the sidebar)
      canvas.drawPath(
        appCarveEdge(size, depth, rtl: rtl, join: join, phase: phase).shift(Offset(0, shadowElevation / 2)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = shadowElevation
          ..color = shadow!.withValues(alpha: 0.18)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowElevation),
      );
    }
    if (opacity <= 0 || appEdgeSweep) return;
    final m = appCarveEdge(size, depth, rtl: rtl, join: join, phase: phase).computeMetrics().firstOrNull;
    if (m == null || m.length <= 0) return;
    final from = m.length * 0.08, to = m.length * 0.78;
    final a = m.getTangentForOffset(from)!.position, z = m.getTangentForOffset(to)!.position;
    canvas.drawPath(
      m.extractPath(from, to),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = AppBorder.strong
        ..shader = LinearGradient(colors: [
          ink.withValues(alpha: 0),
          ink.withValues(alpha: 0.85 * opacity),
          ink.withValues(alpha: 0.85 * opacity),
          ink.withValues(alpha: 0),
        ], stops: const [0, .3, .7, 1]).createShader(Rect.fromPoints(a, z)),
    );
    final at = m.getTangentForOffset(from + (to - from) * (0.15 + 0.7 * travel))!.position;
    final glow = math.max(AppSpace.sm, depth * 0.3);
    canvas.drawCircle(
        at,
        glow,
        Paint()
          ..color = ink.withValues(alpha: 0.3 * opacity)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, glow * 0.7));
    canvas.drawCircle(at, AppBorder.line - AppBorder.hairline, Paint()..color = ink.withValues(alpha: opacity));
  }

  @override
  bool shouldRepaint(AppCarveAccent old) =>
      old.depth != depth ||
      old.join != join ||
      old.rtl != rtl ||
      old.phase != phase ||
      old.ink != ink ||
      old.opacity != opacity ||
      old.travel != travel ||
      old.shadow != shadow ||
      old.shadowElevation != shadowElevation;
}

// ─────────────────────────────────────────────────────────────────────────────
// THE FOLDING HEAD
// ─────────────────────────────────────────────────────────────────────────────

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
    this.joinStart = false,
    this.hideOnScroll = false,
  });

  /// The folded bar slides away while the page is scrolled down and comes back on the first scroll up (home v2): the
  /// page keeps the whole screen while reading. It never hides before the head has folded.
  final bool hideOnScroll;

  /// The bar's row (title + actions, in the on-hero inks; chrome buttons draw as glass). [fold] goes 0 (open) → 1
  /// (folded into the bar).
  final Widget Function(BuildContext context, double fold) toolbar;

  /// The hero's content ([AppHero] with `surface: false`): the head paints the field under it.
  final Widget hero;
  final Widget body;
  final Future<void> Function()? onRefresh;

  /// The content's width cap (the head itself always spans the page).
  final double maxWidth;
  final KitSet? set;
  final double bottomGap;

  /// A sidebar stands at the reading start: the edge turns down into it with a rounded corner.
  final bool joinStart;

  /// True from 700 px (the hero's own wide step).
  static bool wideOf(BuildContext context) => MediaQuery.sizeOf(context).width >= 700;

  @override
  State<AppFoldHead> createState() => _AppFoldHeadState();
}

class _AppFoldHeadState extends State<AppFoldHead> with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  late final AnimationController _breath = AnimationController(vsync: this, duration: AppHeroMetrics.carveBreath);
  double _headH = 0;

  // hideOnScroll: the bar is away; the travel since the last turn, and where the scroll was
  final _hidden = ValueNotifier<bool>(false);
  double _run = 0, _last = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_track);
  }

  void _track() {
    if (!widget.hideOnScroll) return;
    final off = _off, d = off - _last;
    _last = off;
    if (off <= _headH) {
      _run = 0;
      _hidden.value = false; // the head is still on the page: the bar belongs to it
      return;
    }
    // a turn starts a new run; a small one is a finger settling, not a decision
    _run = (d > 0) == (_run > 0) ? _run + d : d;
    if (_run > AppSpace.xl) _hidden.value = true;
    if (_run < -AppSpace.sm) _hidden.value = false;
  }

  /// [child] (a piece of the bar) slides up out of the page while the bar is hidden.
  Widget _hides(Widget child) => !widget.hideOnScroll
      ? child
      : ValueListenableBuilder<bool>(
          valueListenable: _hidden,
          child: child,
          builder: (context, hidden, child) => IgnorePointer(
            ignoring: hidden,
            child: AnimatedSlide(
              offset: Offset(0, hidden ? -1.2 : 0),
              duration: AppMotion.of(context).fast,
              curve: Curves.easeOutCubic,
              child: child,
            ),
          ),
        );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // D-1931: the edge no longer breathes. The loop rebuilt and re-clipped the whole head (hero, bar, field) on every
    // frame, which kept a phone's main thread busy on an idle home and made taps wait; the edge rests where the
    // loop's middle was.
    _breath.value = 0.5;
  }

  @override
  void dispose() {
    _breath.dispose();
    _scroll.dispose();
    _hidden.dispose();
    super.dispose();
  }

  void _measured(double h) {
    if (mounted && h != _headH) setState(() => _headH = h);
  }

  double get _off => _scroll.hasClients ? math.max(0.0, _scroll.offset) : 0.0;

  /// v11, a gradient kit: no field and no carve. The bar continues the hero's gradient and shapes, pinned
  /// over the page; the hero under it paints its own gradient with a straight bottom edge, and the body rides up over
  /// it. [fold] still runs 0 → 1 as the first card reaches the bar.
  Widget _gradientHead(BuildContext context, KitSet s) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;
    final barH = top + (AppFoldHead.wideOf(context) ? AppDashSize.topBarWide : AppDashSize.topBarPhone);
    final overlap = AppHeroOverlap.defaultOverlap(context);
    Widget capped(Widget child) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: widget.maxWidth), child: child),
        );
    final reach = math.max(1.0, _headH - overlap - barH);

    final hero = Padding(
      padding: EdgeInsets.only(top: barH),
      child: _SizeReport(onHeight: (h) => _measured(h + barH), child: AppHeroSurface(set: s, child: capped(widget.hero))),
    );
    Widget scroll = CustomScrollView(
      controller: _scroll,
      physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: AppHeroOverlap(overlap: overlap, hero: hero, body: capped(widget.body))),
        // + the bottom padding: the phone shell's floating bar overlays the page, so the last card scrolls clear of it
        SliverToBoxAdapter(child: SizedBox(height: widget.bottomGap + MediaQuery.paddingOf(context).bottom)),
      ],
    );
    if (widget.onRefresh != null) scroll = AppRefresh(onRefresh: widget.onRefresh!, edgeOffset: barH, child: scroll);

    final bar = ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: _barBlur, sigmaY: _barBlur),
        // one block with the hero under it (v11 P5)
        child: AppHeroBarFill(
          hero: AppHeroBarInfo(set: s, height: math.max(1.0, _headH - barH), width: MediaQuery.sizeOf(context).width),
          child: Padding(
            padding: EdgeInsets.only(top: top),
            child: SizedBox(
              height: barH - top,
              child: ChromeBar(
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: c.onHero),
                  child: IconTheme.merge(
                    data: IconThemeData(color: c.onHero),
                    child: AnimatedBuilder(
                      animation: _scroll,
                      builder: (context, _) => widget.toolbar(
                        context,
                        _headH == 0 ? 0.0 : Curves.easeInOut.transform((_off / reach).clamp(0.0, 1.0)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return Stack(children: [
      Positioned.fill(child: scroll),
      Positioned(top: 0, left: 0, right: 0, child: _hides(bar)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = widget.set ?? AppAreaScope.of(context);
    if (c.kit.gradient) return _gradientHead(context, s);
    final wide = AppFoldHead.wideOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final top = MediaQuery.paddingOf(context).top;
    final barH = top + (wide ? AppDashSize.topBarWide : AppDashSize.topBarPhone);
    final barDepth = appBarDepth(wide: wide);
    final barJoin = widget.joinStart ? appBarJoin : 0.0;
    // D-1900 v6 (the owner): with a sweep the open head keeps the bar's own edge, full width with only its soft
    // inward curve at the bottom (no deep arch, no wide corner that read as margins at both sides)
    final depth = appEdgeSweep ? barDepth : (wide ? AppHeroMetrics.carveWide : AppHeroMetrics.carvePhone);
    final join = appEdgeSweep ? barJoin : (widget.joinStart ? AppHeroMetrics.carveJoin : 0.0);
    final overlap = appEdgeSweep
        ? barDepth
        : (wide ? AppHeroMetrics.carveOverlapWide : AppHeroMetrics.carveOverlapPhone);
    final ink = c.kit.warmOnDark;
    // the folded bar's box: the toolbar row, then its carve and its corner under it
    final barBox = barH + barDepth + barJoin;

    Widget capped(Widget child) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: widget.maxWidth), child: child),
        );
    double phase() => _breath.value * 2 - 1;

    // the head's height now, and how far its carve has turned into the bar's (0 open … 1 bar)
    // the scroll where the first card reaches the folded bar; the head shrinks a little faster than the page so the
    // cards slide off its carve exactly then (and from there on pass under the bar)
    final ride = overlap + join;
    final reach = math.max(1.0, _headH - ride - barBox);
    ({double h, double depth, double join, double k}) geometry() {
      final full = _headH == 0 ? barBox + depth + join : _headH;
      final rate = _headH == 0 ? 1.0 : (_headH - barBox) / reach;
      final h = math.max(barBox, full - _off * rate);
      final k = ((h - barBox) / math.max(1.0, depth * 2)).clamp(0.0, 1.0);
      return (h: h, depth: lerpDouble(barDepth, depth, k)!, join: lerpDouble(barJoin, join, k)!, k: k);
    }

    // 1. the field piece behind everything: it does not scroll, it shrinks (the canvas rises over it)
    final backdrop = AnimatedBuilder(
      animation: Listenable.merge([_scroll, _breath]),
      builder: (context, _) {
        final g = geometry();
        return SizedBox(
          height: g.h,
          child: CustomPaint(
            foregroundPainter: AppCarveAccent(
              depth: g.depth,
              join: g.join,
              rtl: rtl,
              phase: phase(),
              ink: ink,
              opacity: 1,
              travel: _breath.value,
            ),
            child: ClipPath(
              clipper: AppCarveClipper(depth: g.depth, join: g.join, rtl: rtl, phase: phase()),
              child: AppFieldPaint(
                child: Opacity(
                  opacity: g.k,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: math.max(_headH, g.h),
                    maxHeight: math.max(_headH, g.h),
                    child: AppDriftShapes(set: s, compact: !wide),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    // 2. the page: the hero's content over the field (it drifts up slower and fades before it meets the bar), then
    // the body riding over the carve
    // (clipped to the head's shape as it is now: nothing of it ever shows on the canvas)
    final hero = _SizeReport(
      onHeight: _measured,
      child: AnimatedBuilder(
        animation: Listenable.merge([_scroll, _breath]),
        builder: (context, child) {
          final off = _off;
          final g = geometry();
          final fade = (1 - off / math.max(1.0, (barH - top) * 1.5)).clamp(0.0, 1.0);
          return ClipPath(
            clipper: _ScrolledCarve(depth: g.depth, join: g.join, rtl: rtl, phase: phase(), height: g.h, scrolled: off),
            child: Opacity(opacity: fade, child: Transform.translate(offset: Offset(0, off * 0.35), child: child)),
          );
        },
        child: Padding(padding: EdgeInsets.only(top: barH, bottom: AppSpace.md), child: capped(widget.hero)),
      ),
    );
    Widget scroll = CustomScrollView(
      controller: _scroll,
      physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: AppHeroOverlap(overlap: ride, hero: hero, body: capped(widget.body))),
        // + the bottom padding: the phone shell's floating bar overlays the page, so the last card scrolls clear of it
        SliverToBoxAdapter(child: SizedBox(height: widget.bottomGap + MediaQuery.paddingOf(context).bottom)),
      ],
    );
    if (widget.onRefresh != null) scroll = AppRefresh(onRefresh: widget.onRefresh!, edgeOffset: barH, child: scroll);

    // 3. the bar over the page: once the cards reach it, its own piece of the field covers them; the toolbar row
    final bar = AnimatedBuilder(
      animation: Listenable.merge([_scroll, _breath]),
      builder: (context, _) {
        final off = _off;
        final fold = _headH == 0 ? 0.0 : Curves.easeInOut.transform((off / reach).clamp(0.0, 1.0));
        // the bar's own piece covers the cards once they pass under it (the head is the bar's shape by then)
        final u = _headH > 0 && off >= reach ? 1.0 : 0.0;
        return SizedBox(
          height: barBox,
          child: Stack(clipBehavior: Clip.none, children: [
            if (u > 0)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: AppCarveAccent(
                      depth: barDepth,
                      join: barJoin,
                      rtl: rtl,
                      phase: phase(),
                      ink: ink,
                      opacity: 0,
                      travel: 0,
                      shadow: c.shadowTone,
                      shadowElevation: AppSpace.sm,
                    ),
                    foregroundPainter: AppCarveAccent(
                      depth: barDepth,
                      join: barJoin,
                      rtl: rtl,
                      phase: phase(),
                      ink: ink,
                      opacity: u,
                      travel: _breath.value,
                    ),
                    child: Opacity(
                      opacity: u,
                      child: ClipPath(
                        clipper: AppCarveClipper(depth: barDepth, join: barJoin, rtl: rtl, phase: phase()),
                        child: const AppFieldPaint(child: SizedBox.expand()),
                      ),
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
                  child: IconTheme.merge(data: IconThemeData(color: c.onHero), child: widget.toolbar(context, fold)),
                ),
              ),
            ),
          ]),
        );
      },
    );

    return Stack(children: [
      Positioned(top: 0, left: 0, right: 0, child: IgnorePointer(child: _hides(backdrop))),
      Positioned.fill(child: scroll),
      Positioned(top: 0, left: 0, right: 0, child: _hides(bar)),
    ]);
  }
}

/// [appCarvePath] of a head [height] high, in the coordinates of a box scrolled up by [scrolled].
class _ScrolledCarve extends CustomClipper<Path> {
  const _ScrolledCarve({
    required this.depth,
    required this.join,
    required this.rtl,
    required this.phase,
    required this.height,
    required this.scrolled,
  });

  final double depth, join, phase, height, scrolled;
  final bool rtl;

  @override
  Path getClip(Size size) =>
      appCarvePath(Size(size.width, height), depth, rtl: rtl, join: join, phase: phase).shift(Offset(0, scrolled));

  @override
  bool shouldReclip(_ScrolledCarve old) =>
      old.depth != depth ||
      old.join != join ||
      old.rtl != rtl ||
      old.phase != phase ||
      old.height != height ||
      old.scrolled != scrolled;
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
    const lift = AppSpace.md;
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
