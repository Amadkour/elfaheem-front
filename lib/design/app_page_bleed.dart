// lib/design/app_page_bleed.dart — a card page's green head runs edge to edge (D-1900 v8).
//
// On a wide shell a [BasePage] with `useWebCard` centres its page in a card with the canvas on both sides. The card
// keeps every body at its width role, but a full-bleed head ([AppCarvedHead]: every surfaced [AppHero], the org page
// head, …) stopped at the card's edges, with canvas gutters beside it. The page head belongs to the window's green
// field, like the student home's (it meets the sidebar and the window's edge).
//
// [AppPageBleedRoom] (BasePage's card room) paints the field into the two gutters beside every carved head that
// spans the card, at the head's height and with the same carved bottom edge laid over the whole room; the head
// itself clips to its slice of that one edge ([appBleedCarve]). Only paint changes: the head's content, the body
// and every layout stay where they were. Heads that do not span the card, heads off screen (another tab, scrolled
// away) and pages outside the shell's field draw as before.
//
//   AppPageBleedRoom(cardWidth: w, child: Align(…card…))     BasePage, wide card pages only
//   appBleedCarve(context, depth:, join:, rtl:, child:)      AppCarvedHead: null when there is no room to bleed into
//   appBleedGradient(context, gradient:, child:)             AppHeroSurface under a gradient kit (v11): one gradient
//                                                            laid over the whole room, the head and its gutters
//   appBleedBar(context, gradient:, heroHeight:, child:)     a bar pinned over such a hero (AppHeroBarFollow): the
//                                                            hero's gradient carried up behind the bar, gutters too
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'app_fold_head.dart' show AppFieldScope, appCarvePath, appFieldGradient;

/// The card room of a wide card page: the heads in it bleed into its gutters.
class AppPageBleedRoom extends StatefulWidget {
  const AppPageBleedRoom({super.key, required this.cardWidth, required this.child});

  /// The centred card's width inside this room.
  final double cardWidth;
  final Widget child;

  @override
  State<AppPageBleedRoom> createState() => _AppPageBleedRoomState();
}

class _AppPageBleedRoomState extends State<AppPageBleedRoom> {
  final _room = _BleedRoom();

  @override
  Widget build(BuildContext context) => _BleedScope(
        room: _room,
        child: _BleedRoomBox(room: _room, cardWidth: widget.cardWidth, child: widget.child),
      );
}

/// The carved head's clip when it sits in an [AppPageBleedRoom] under the shell's field; null otherwise (the head
/// keeps its own clip).
Widget? appBleedCarve(
  BuildContext context, {
  required double depth,
  required double join,
  required bool rtl,
  required Widget child,
}) {
  final room = context.dependOnInheritedWidgetOfExactType<_BleedScope>()?.room;
  final field = AppFieldScope.keyOf(context);
  if (room == null || field == null) return null;
  final scrolls = <ScrollPosition>[];
  for (var s = Scrollable.maybeOf(context); s != null; s = Scrollable.maybeOf(s.context)) {
    scrolls.add(s.position);
  }
  return _BleedCarve(
    room: room,
    field: field,
    depth: depth,
    join: join,
    rtl: rtl,
    scrolls: scrolls,
    child: child,
  );
}

/// A gradient kit's full-bleed hero (v11): [gradient] is laid over the whole room, so the hero, the gutters beside it and
/// the bar above read as one block. Outside a card room it covers the hero alone.
Widget appBleedGradient(BuildContext context, {required Gradient gradient, required Widget child}) {
  final room = context.dependOnInheritedWidgetOfExactType<_BleedScope>()?.room;
  final painted = CustomPaint(painter: _RoomGradientPainter(gradient, room), child: child);
  if (room == null) return painted;
  final scrolls = <ScrollPosition>[];
  for (var s = Scrollable.maybeOf(context); s != null; s = Scrollable.maybeOf(s.context)) {
    scrolls.add(s.position);
  }
  return _BleedCarve(
    room: room,
    field: null,
    gradient: gradient,
    depth: 0,
    join: 0,
    rtl: Directionality.of(context) == TextDirection.rtl,
    scrolls: scrolls,
    child: painted,
  );
}

/// A bar pinned over a gradient hero inside the card: [gradient] is painted as if the hero began right under the bar at
/// [heroHeight], as wide as the room, and the room paints the same into the gutters beside the bar (over the hero's own,
/// which scrolls under it). Outside a card room it covers the bar alone.
Widget appBleedBar(BuildContext context, {required Gradient gradient, required double heroHeight, required Widget child}) {
  final room = context.dependOnInheritedWidgetOfExactType<_BleedScope>()?.room;
  final painted = CustomPaint(painter: _RoomGradientPainter(gradient, room, barOver: heroHeight), child: child);
  if (room == null) return painted;
  return _BleedCarve(
    room: room,
    field: null,
    gradient: gradient,
    barOver: heroHeight,
    depth: 0,
    join: 0,
    rtl: Directionality.of(context) == TextDirection.rtl,
    scrolls: const [],
    child: painted,
  );
}

/// The box [gradient] is laid over for a head [height] high at [top]: its own, or with [barOver] the hero under it.
Rect _gradientArea(double left, double top, double width, double height, double? barOver) =>
    barOver == null ? Rect.fromLTWH(left, top, width, height) : Rect.fromLTWH(left, top + height, width, math.max(barOver, 1));

class _RoomGradientPainter extends CustomPainter {
  _RoomGradientPainter(this.gradient, this.room, {this.barOver});

  final Gradient gradient;
  final _BleedRoom? room;

  /// A bar over a hero this high ([appBleedBar]); null = the hero itself.
  final double? barOver;

  @override
  void paint(Canvas canvas, Size size) {
    final box = room?.box;
    var area = _gradientArea(0, 0, size.width, size.height, barOver);
    if (box != null && box.hasSize && (box.card.width - size.width).abs() <= 1) {
      area = _gradientArea(-box.card.left, 0, box.size.width, size.height, barOver);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = gradient.createShader(area));
  }

  @override
  bool shouldRepaint(_RoomGradientPainter old) => old.gradient != gradient || old.room != room || old.barOver != barOver;
}

/// The room's registry: its render box and the heads laid out in it.
class _BleedRoom {
  _RenderBleedRoom? box;
  final Set<_RenderBleedCarve> heads = {};
}

class _BleedScope extends InheritedWidget {
  const _BleedScope({required this.room, required super.child});

  final _BleedRoom room;

  @override
  bool updateShouldNotify(_BleedScope old) => old.room != room;
}

class _BleedRoomBox extends SingleChildRenderObjectWidget {
  const _BleedRoomBox({required this.room, required this.cardWidth, super.child});

  final _BleedRoom room;
  final double cardWidth;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBleedRoom(room, cardWidth);

  @override
  void updateRenderObject(BuildContext context, _RenderBleedRoom renderObject) => renderObject.cardWidth = cardWidth;
}

class _RenderBleedRoom extends RenderProxyBox {
  _RenderBleedRoom(this.room, this._cardWidth);

  final _BleedRoom room;

  double _cardWidth;
  set cardWidth(double v) {
    if (v == _cardWidth) return;
    _cardWidth = v;
    markNeedsLayout();
  }

  /// The card, centred at the top (BasePage's Align).
  Rect get card {
    final w = math.min(_cardWidth, size.width);
    return Rect.fromLTWH((size.width - w) / 2, 0, w, size.height);
  }

  Size? _laid;
  double? _laidCard;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    room.box = this;
  }

  @override
  void detach() {
    if (room.box == this) room.box = null;
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    // a head's slice of the room-wide edge moves with the room and the card, even when the head keeps its size
    if (_laid != size || _laidCard != _cardWidth) {
      _laid = size;
      _laidCard = _cardWidth;
      for (final h in room.heads) {
        h.markNeedsPaint();
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // a pinned bar last: its hero scrolls under it
    for (final bars in const [false, true]) {
      for (final h in room.heads) {
        if ((h._barOver != null) == bars) h.paintGutters(context.canvas, offset, this);
      }
    }
    super.paint(context, offset);
  }
}

class _BleedCarve extends SingleChildRenderObjectWidget {
  const _BleedCarve({
    required this.room,
    required this.field,
    required this.depth,
    required this.join,
    required this.rtl,
    required this.scrolls,
    this.gradient,
    this.barOver,
    super.child,
  });

  final _BleedRoom room;

  /// The window's field; null with a [gradient].
  final GlobalKey? field;

  /// The hero's own gradient ([appBleedGradient]): no carved edge, no field.
  final Gradient? gradient;

  /// A bar pinned over a hero this high ([appBleedBar]).
  final double? barOver;
  final double depth, join;
  final bool rtl;
  final List<ScrollPosition> scrolls;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBleedCarve(room, field, context)
    ..gradient = gradient
    ..barOver = barOver
    ..depth = depth
    ..join = join
    ..rtl = rtl
    ..scrolls = scrolls;

  @override
  void updateRenderObject(BuildContext context, _RenderBleedCarve renderObject) => renderObject
    ..room = room
    ..field = field
    ..host = context
    ..gradient = gradient
    ..barOver = barOver
    ..depth = depth
    ..join = join
    ..rtl = rtl
    ..scrolls = scrolls;
}

/// Where a head sits in its room: its rect and the visible band of the room (the scroll views' windows).
typedef _Spot = ({Rect head, double top, double bottom});

class _RenderBleedCarve extends RenderProxyBox {
  _RenderBleedCarve(this._room, this.field, this.host);

  GlobalKey? field;
  BuildContext host;

  Gradient? _gradient;
  set gradient(Gradient? v) => _set(_gradient != v, () => _gradient = v);

  double? _barOver;
  set barOver(double? v) => _set(_barOver != v, () => _barOver = v);

  _BleedRoom _room;
  set room(_BleedRoom v) {
    if (v == _room) return;
    if (attached) _room.heads.remove(this);
    _room = v;
    if (attached) _room.heads.add(this);
    markNeedsPaint();
  }

  double _depth = 0, _join = 0;
  bool _rtl = false;
  set depth(double v) => _set(_depth != v, () => _depth = v);
  set join(double v) => _set(_join != v, () => _join = v);
  set rtl(bool v) => _set(_rtl != v, () => _rtl = v);

  void _set(bool changed, VoidCallback apply) {
    if (!changed) return;
    apply();
    markNeedsPaint();
    _moved();
  }

  // the gutters follow the head when its scroll views move
  List<ScrollPosition> _scrolls = const [];
  set scrolls(List<ScrollPosition> v) {
    if (listEquals(v, _scrolls)) return;
    if (attached) {
      for (final s in _scrolls) {
        s.removeListener(_moved);
      }
    }
    _scrolls = v;
    if (attached) {
      for (final s in _scrolls) {
        s.addListener(_moved);
      }
    }
  }

  void _moved() {
    final box = _room.box;
    if (box != null && box.attached) box.markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _room.heads.add(this);
    for (final s in _scrolls) {
      s.addListener(_moved);
    }
  }

  @override
  void detach() {
    _room.heads.remove(this);
    for (final s in _scrolls) {
      s.removeListener(_moved);
    }
    _moved();
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    _moved();
  }

  /// The head in its room, when it is painted and spans the card; null: no bleed (the head's own edge).
  _Spot? _spot() {
    final box = _room.box;
    if (box == null || !box.attached || !box.hasSize || !hasSize || !attached) return null;
    var top = 0.0, bottom = box.size.height;
    RenderObject child = this;
    var p = parent;
    while (p != null && p != box) {
      if (!p.paintsChild(child)) return null;
      if (p is RenderIndexedStack && !_shownIn(p, child)) return null;
      if (p is RenderViewportBase && p.axis == Axis.vertical && p.hasSize) {
        final r = MatrixUtils.transformRect(p.getTransformTo(box), Offset.zero & p.size);
        top = math.max(top, r.top);
        bottom = math.min(bottom, r.bottom);
      }
      child = p;
      p = p.parent;
    }
    if (p != box) return null;
    final r = MatrixUtils.transformRect(getTransformTo(box), Offset.zero & size);
    final card = box.card;
    if ((r.left - card.left).abs() > 1 || (r.right - card.right).abs() > 1) return null;
    if ((r.height - size.height).abs() > 1) return null; // scaled (a transition): no bleed
    return (head: r, top: top, bottom: bottom);
  }

  static bool _shownIn(RenderIndexedStack stack, RenderObject child) {
    var i = 0;
    for (var c = stack.firstChild; c != null; c = stack.childAfter(c), i++) {
      if (c == child) return i == stack.index;
    }
    return false;
  }

  /// The head's clip: its slice of the room-wide edge while it bleeds, else its own edge.
  Path _clip() {
    final spot = _spot();
    final box = _room.box;
    if (spot == null || box == null) return appCarvePath(size, _depth, rtl: _rtl, join: _join);
    return appCarvePath(Size(box.size.width, size.height), _depth, rtl: _rtl, join: _join)
        .shift(Offset(-spot.head.left, 0));
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_gradient != null) return super.hitTest(result, position: position);
    if (!(Offset.zero & size).contains(position) || !_clip().contains(position)) return false;
    return super.hitTest(result, position: position);
  }

  final _layer = LayerHandle<ClipPathLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || _gradient != null) {
      _layer.layer = null;
      super.paint(context, offset);
      return;
    }
    _layer.layer = context.pushClipPath(needsCompositing, offset, Offset.zero & size, _clip(), super.paint,
        oldLayer: _layer.layer);
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  /// Paints the field into the room's gutters beside this head, under the same edge (called by the room, before
  /// it paints the card).
  void paintGutters(Canvas canvas, Offset offset, _RenderBleedRoom box) {
    final spot = _spot();
    if (spot == null) return;
    final r = spot.head;
    final band = Rect.fromLTRB(0, math.max(r.top, spot.top), box.size.width, math.min(r.bottom, spot.bottom));
    if (band.isEmpty || band.height <= 0) return;
    final g = _gradient;
    if (g != null) {
      final paint = Paint()..shader = g.createShader(_gradientArea(0, r.top, box.size.width, r.height, _barOver).shift(offset));
      canvas.drawRect(Rect.fromLTRB(0, band.top, r.left + 1, band.bottom).shift(offset), paint);
      canvas.drawRect(Rect.fromLTRB(r.right - 1, band.top, box.size.width, band.bottom).shift(offset), paint);
      return;
    }
    // the field's window, in the room (as AppFieldPaint works it out)
    var area = Offset.zero & box.size;
    final origin = field?.currentContext?.findRenderObject();
    if (origin is RenderBox && origin.hasSize) {
      try {
        final at = box.localToGlobal(Offset.zero, ancestor: origin);
        area = Rect.fromLTWH(-at.dx, -at.dy, origin.size.width, origin.size.height);
      } catch (_) {
        // not under the field's box after all: the room's own box
      }
    }
    final dir = Directionality.maybeOf(host) ?? TextDirection.ltr;
    final paint = Paint()..shader = appFieldGradient(host, area.size).createShader(area.shift(offset), textDirection: dir);
    final edge = appCarvePath(Size(box.size.width, r.height), _depth, rtl: _rtl, join: _join).shift(offset + Offset(0, r.top));
    canvas
      ..save()
      ..clipRect(band.shift(offset))
      ..clipPath(edge);
    // a pixel under the head on each side, so no hairline shows at the seam
    canvas.drawRect(Rect.fromLTRB(0, band.top, r.left + 1, band.bottom).shift(offset), paint);
    canvas.drawRect(Rect.fromLTRB(r.right - 1, band.top, box.size.width, band.bottom).shift(offset), paint);
    canvas.restore();
  }
}
