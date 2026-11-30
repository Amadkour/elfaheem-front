// lib/design/book/book_flip_view.dart — a book that opens and turns like paper (D-1926), plain values only.
//
//   BookFlipView(pageCount:, pageBuilder:, pageAspect:, rtl:)
//
// The closed hard cover (page 0 when [coverIsFirstPage]) opens on a 3D hinge; then each page turns with a curl that
// follows the finger or the mouse from the corner it was taken by (book_curl.dart): its back shows on the flap,
// the page beneath gets the flap's shadow along the fold, the fold carries a crease and a highlight. A wide window
// shows a spread (two pages around the gutter), a narrow one a single page. Drag, tap or click the outer part of a
// page, or use the arrow / Page keys; a right-to-left book turns the other way. A double tap opens that page to
// zoom (pinch / wheel, double tap or Esc to close).
//
// Reduce motion (AppMotion.of(context).off): no hinge and no curl — a drag slides the pages, a tap or key turns
// at once.
//
// Pages are whatever [pageBuilder] draws (the store reader gives pdfrx images, the tests coloured boxes), so this
// widget never touches a file. A visual review renders it through [BookFlipController.debugPose].
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/config/theme/app_theme.dart' show AppTheme;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_buttons.dart' show AppIconButton, AppIconButtonVariant;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/book/book_curl.dart';

typedef BookPageBuilder = Widget Function(BuildContext context, int page);

/// The book's materials, from the theme: the paper of the pages, the ink its shadows are made of, the boards of the
/// hard cover and its endpapers, and the reading surface around the book.
@immutable
class BookStyle {
  const BookStyle({
    required this.paper,
    required this.ink,
    required this.shine,
    required this.board,
    required this.endpaper,
    required this.backdrop,
  });

  factory BookStyle.of(BuildContext context) {
    final c = context.colors;
    // paper is paper in both modes (a PDF page is printed on white), warmed a little by the brand's warm hue
    final paper = Color.lerp(AppTheme.cardBg, c.kit.warm, 0.05)!;
    return BookStyle(
      paper: paper,
      ink: c.kit.ink,
      shine: AppTheme.cardBg,
      board: c.kit.deep,
      endpaper: Color.lerp(paper, c.kit.primary, 0.16)!,
      backdrop: Color.lerp(c.kit.deep, c.kit.ink, 0.82)!,
    );
  }

  final Color paper, ink, shine, board, endpaper, backdrop;

  /// The side of the paper block (a shade under the paper).
  Color get edge => Color.lerp(paper, ink, 0.10)!;
}

/// Drives a [BookFlipView] from outside (the reader's bar, a test).
class BookFlipController {
  _BookFlipViewState? _s;

  /// The page the reader is on, 0-based (the right-hand one of a spread in reading order).
  int get page => _s?._reportedPage ?? 0;

  bool get isOpen => (_s?._cover.value ?? 0) >= 1;

  void next() => _s?._turnBy(1);
  void previous() => _s?._turnBy(-1);

  /// Freezes the book in one pose for a visual review: the cover [cover] open (0 closed … 1 open), and when
  /// [turn] is given a page that far through its turn (0 … 1), taken by its lower corner.
  @visibleForTesting
  void debugPose({double cover = 1, double? turn, bool forward = true}) => _s?._debugPose(cover, turn, forward);
}

class BookFlipView extends StatefulWidget {
  const BookFlipView({
    super.key,
    required this.pageCount,
    required this.pageBuilder,
    this.pageAspect = 0.707,
    this.rtl,
    this.coverIsFirstPage = true,
    this.initialPage = 0,
    this.startOpen = false,
    this.controller,
    this.onPageChanged,
    this.zoomBuilder,
    this.style,
  });

  final int pageCount;
  final BookPageBuilder pageBuilder;

  /// A page's width / height.
  final double pageAspect;

  /// Right-to-left (Arabic) turns from left to right; null = the app's language.
  final bool? rtl;

  /// Page 0 is the hard cover; the pages inside start at 1.
  final bool coverIsFirstPage;

  /// Opens at this page (0-based); a page inside the book starts with the cover open.
  final int initialPage;
  final bool startOpen;
  final BookFlipController? controller;

  /// The page the reader is on (0-based), after each turn.
  final ValueChanged<int>? onPageChanged;

  /// The page at zoom (a sharper render); null = [pageBuilder].
  final BookPageBuilder? zoomBuilder;
  final BookStyle? style;

  @override
  State<BookFlipView> createState() => _BookFlipViewState();
}

enum _Grab { none, page, cover }

class _BookFlipViewState extends State<BookFlipView> with TickerProviderStateMixin {
  late final AnimationController _cover = AnimationController(vsync: this, duration: AppBookMetrics.cover);
  late final AnimationController _turn = AnimationController(vsync: this, duration: AppBookMetrics.turn);
  final FocusNode _focus = FocusNode(debugLabel: 'book');

  /// The face in front (single page) or the right-hand face of the spread. Faces: 0 = the inside of the cover,
  /// 1 … [_faces] = the pages inside the book, more = blank paper.
  late int _face;

  // the leaf being turned: its index (single: its face; spread: the spread it leaves), where its corner is
  int? _leaf;
  double _cornerY = 1; // 1 = lower corner, 0 = upper, as a share of the page height
  Offset? _hold; // the corner while a finger holds it (page coordinates)
  Offset _from = Offset.zero; // where a released corner starts its way
  double _t0 = 0, _tTo = 1;
  double _slide = 0; // Reduce motion: how far the pages slid (book coordinates)
  bool _frozen = false;

  // the gesture
  _Grab _grab = _Grab.none;
  Offset _grabStart = Offset.zero;
  bool _grabBackward = false;
  double _coverAtGrab = 0;
  Offset? _doubleTapAt;

  // zoom
  int? _zoomPage;
  Offset _zoomFocal = Offset.zero;
  final TransformationController _zoomCtl = TransformationController();

  // the last layout
  bool _spread = false;
  Size _page = Size.zero;
  Rect _block = Rect.zero;

  int get _start => widget.coverIsFirstPage ? 1 : 0;
  int get _faces => math.max(0, widget.pageCount - _start);
  bool get _hasCover => widget.coverIsFirstPage && widget.pageCount > 0;
  bool get _rtl => widget.rtl ?? AppConfig.lang == 'ar';
  bool get _reduced => AppMotion.of(context).off;
  int get _spreadAt => _face ~/ 2;
  int get _lastSpread => _faces ~/ 2;

  int get _reportedPage {
    if (_cover.value < 1 && _hasCover) return 0;
    final f = math.min(_faces, _spread ? math.max(1, _spreadAt * 2 + 1) : _face);
    return f - 1 + _start;
  }

  @override
  void initState() {
    super.initState();
    widget.controller?._s = this;
    final p = math.min(math.max(0, widget.initialPage), math.max(0, widget.pageCount - 1));
    _face = math.max(1, p - _start + 1);
    _cover.value = !_hasCover || widget.startOpen || p >= _start && p > 0 ? 1 : 0;
    _turn.addListener(() => setState(() {}));
    _turn.addStatusListener(_turnStatus);
    _cover.addListener(() => setState(() {}));
    _cover.addStatusListener((s) {
      if (s == AnimationStatus.completed || s == AnimationStatus.dismissed) _report();
    });
  }

  @override
  void didUpdateWidget(BookFlipView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._s = null;
      widget.controller?._s = this;
    }
    if (_face > math.max(1, _faces)) _face = math.max(1, _faces);
  }

  @override
  void dispose() {
    widget.controller?._s = null;
    _cover.dispose();
    _turn.dispose();
    _focus.dispose();
    _zoomCtl.dispose();
    super.dispose();
  }

  void _report() => widget.onPageChanged?.call(_reportedPage);

  // ---------------------------------------------------------------------------------------------------------- turns

  /// The leaf a turn of [dir] (+1 forward, −1 back) takes, or null at that end of the book.
  int? _leafFor(int dir) {
    if (_spread) {
      final s = _spreadAt;
      if (dir > 0) return s < _lastSpread ? s : null;
      return s > 0 ? s - 1 : null;
    }
    if (dir > 0) return _face < _faces ? _face : null;
    return _face > 1 ? _face - 1 : null;
  }

  void _turnBy(int dir) {
    if (_zoomPage != null || _turn.isAnimating || _leaf != null && _hold != null) return;
    if (_hasCover && _cover.value < 1) {
      if (dir > 0) _openCover(true);
      return;
    }
    final leaf = _leafFor(dir);
    if (leaf == null) {
      if (dir < 0 && _hasCover) _openCover(false);
      return;
    }
    if (_reduced) {
      _land(leaf, dir > 0);
      return;
    }
    _frozen = false;
    _leaf = leaf;
    _cornerY = 1;
    _hold = null;
    _t0 = dir > 0 ? 0 : 1;
    _tTo = dir > 0 ? 1 : 0;
    _from = BookCurl.pathAt(_page, _page.height, _t0, lift: AppBookMetrics.lift);
    _turn.duration = AppBookMetrics.turn;
    _turn.forward(from: 0);
  }

  void _openCover(bool open) {
    if (_reduced) {
      _cover.value = open ? 1 : 0;
      _report();
      return;
    }
    final left = (open ? 1 - _cover.value : _cover.value).clamp(0.15, 1.0);
    _cover.animateTo(open ? 1 : 0, duration: AppBookMetrics.cover * left, curve: AppMotion.emphasized);
  }

  void _turnStatus(AnimationStatus s) {
    if (s != AnimationStatus.completed || _frozen) return;
    final leaf = _leaf;
    if (leaf == null) return;
    _land(leaf, _tTo >= 1);
  }

  /// The turn of [leaf] ends: past it ([after]) or back where it was.
  void _land(int leaf, bool after) {
    setState(() {
      if (_spread) {
        _face = after ? math.min(math.max(1, _faces), 2 * (leaf + 1)) : math.max(1, 2 * leaf);
      } else {
        _face = after ? leaf + 1 : leaf;
      }
      _leaf = null;
      _hold = null;
      _slide = 0;
    });
    _turn.value = 0;
    _report();
  }

  /// The corner's place right now (page coordinates, the left-to-right frame).
  Offset get _corner {
    final h = _hold;
    if (h != null) return h;
    final e = AppMotion.emphasized.transform(_turn.value);
    final t = _t0 + (_tTo - _t0) * e;
    final onPath = BookCurl.pathAt(_page, _cornerY * _page.height, t, lift: AppBookMetrics.lift);
    final start = BookCurl.pathAt(_page, _cornerY * _page.height, _t0, lift: AppBookMetrics.lift);
    // a released corner carries on from where the finger left it, easing onto the path
    return BookCurl.clampTouch(_page, _cornerY * _page.height, onPath + (_from - start) * (1 - e));
  }

  void _debugPose(double cover, double? turn, bool forward) {
    _turn.stop();
    _cover.stop();
    setState(() {
      _cover.value = cover;
      _frozen = true;
      if (turn == null) {
        _leaf = null;
        return;
      }
      _leaf = _leafFor(forward ? 1 : -1);
      _cornerY = 1;
      _hold = BookCurl.pathAt(_page, _page.height, forward ? turn : 1 - turn, lift: AppBookMetrics.lift);
    });
  }

  // ------------------------------------------------------------------------------------------------------- gestures

  /// A point on the screen in the book's left-to-right frame (the block's own coordinates, mirrored for RTL).
  Offset _toBook(Offset local) {
    final x = local.dx - _block.left;
    return Offset(_rtl ? _block.width - x : x, local.dy - _block.top);
  }

  double get _pageLeft => _spread ? _page.width : 0;

  Offset _toPage(Offset local) => _toBook(local) - Offset(_pageLeft, 0);

  void _onPanStart(DragStartDetails d) {
    if (_zoomPage != null || _turn.isAnimating || _cover.isAnimating) return;
    _grabStart = d.localPosition;
    if (_hasCover && (_cover.value < 1 || _spread && _spreadAt == 0 && _toBook(d.localPosition).dx < _page.width)) {
      _grab = _Grab.cover;
      _coverAtGrab = _cover.value;
      return;
    }
    final p = _toPage(d.localPosition);
    final backward = _spread ? p.dx < 0 : p.dx < _page.width / 2;
    final leaf = _leafFor(backward ? -1 : 1);
    if (leaf == null) {
      if (backward && _hasCover && !_spread) {
        _grab = _Grab.cover;
        _coverAtGrab = _cover.value;
      }
      return;
    }
    _grab = _Grab.page;
    _grabBackward = backward;
    _frozen = false;
    setState(() {
      _leaf = leaf;
      _cornerY = p.dy > _page.height / 2 ? 1 : 0;
      _hold = _reduced ? null : _holdAt(Offset.zero);
      _slide = 0;
    });
  }

  Offset _holdAt(Offset delta) {
    final w = _page.width, cy = _cornerY * _page.height;
    final logical = Offset(_rtl ? -delta.dx : delta.dx, delta.dy);
    if (!_grabBackward) return BookCurl.clampTouch(_page, cy, Offset(w, cy) + logical);
    if (_spread) return BookCurl.clampTouch(_page, cy, Offset(-w, cy) + logical);
    // one page: the previous page comes back over it, as far as the finger went
    final t = (1 - logical.dx / w).clamp(0.0, 1.0);
    return BookCurl.pathAt(_page, cy, t, lift: AppBookMetrics.lift);
  }

  void _onPanUpdate(DragUpdateDetails d) {
    final delta = d.localPosition - _grabStart;
    switch (_grab) {
      case _Grab.cover:
        final logical = _rtl ? delta.dx : -delta.dx;
        final v = (_coverAtGrab + logical / (_page.width * (_spread ? 1.5 : 1))).clamp(0.0, 1.0);
        if (_reduced) return;
        _cover.value = v;
      case _Grab.page:
        if (_reduced) {
          setState(() => _slide = _rtl ? -delta.dx : delta.dx);
        } else {
          setState(() => _hold = _holdAt(delta));
        }
      case _Grab.none:
        break;
    }
  }

  void _onPanEnd(DragEndDetails d) {
    final grab = _grab;
    _grab = _Grab.none;
    final vx = (_rtl ? -1 : 1) * d.velocity.pixelsPerSecond.dx;
    switch (grab) {
      case _Grab.cover:
        if (_reduced) {
          final logical = (_rtl ? -1 : 1) * (_grabStart.dx - _lastPan.dx);
          _cover.value = logical > 0 ? 1 : (logical < 0 ? 0 : _cover.value);
          _report();
          return;
        }
        final open = vx < -300 ? true : (vx > 300 ? false : _cover.value > 0.4);
        _openCover(open);
      case _Grab.page:
        final leaf = _leaf;
        if (leaf == null) return;
        if (_reduced) {
          final go = _grabBackward ? _slide > _page.width * 0.2 || vx > 300 : _slide < -_page.width * 0.2 || vx < -300;
          if (go) {
            _land(leaf, !_grabBackward);
          } else {
            setState(() {
              _leaf = null;
              _slide = 0;
            });
          }
          return;
        }
        final held = _hold ?? _corner;
        final t = BookCurl(_page, Offset(_page.width, _cornerY * _page.height), held).progress;
        _tTo = vx < -400 ? 1 : (vx > 400 ? 0 : (t > 0.5 ? 1 : 0));
        _t0 = t;
        _from = held;
        _hold = null;
        final left = (_tTo - t).abs().clamp(0.2, 1.0);
        _turn.duration = AppBookMetrics.turn * left;
        _turn.forward(from: 0);
      case _Grab.none:
        break;
    }
  }

  Offset _lastPan = Offset.zero;

  void _onTapUp(TapUpDetails d) {
    _focus.requestFocus();
    if (_zoomPage != null) return;
    if (_hasCover && _cover.value < 1) return _openCover(true);
    final b = _toBook(d.localPosition);
    final w = _block.width;
    if (b.dx > w * 0.62) {
      _turnBy(1);
    } else if (b.dx < w * 0.38) {
      _turnBy(-1);
    }
  }

  void _onDoubleTap() {
    final at = _doubleTapAt;
    if (at == null || _leaf != null || _hasCover && _cover.value < 1) return;
    final b = _toBook(at);
    int face;
    if (_spread) {
      face = b.dx < _page.width ? _spreadAt * 2 : _spreadAt * 2 + 1;
    } else {
      face = _face;
    }
    final page = _pageOf(face);
    if (page == null) return;
    setState(() {
      _zoomPage = page;
      _zoomFocal = at;
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape && _zoomPage != null) {
      setState(() => _zoomPage = null);
      return KeyEventResult.handled;
    }
    if (_zoomPage != null) return KeyEventResult.ignored;
    int? dir;
    if (k == LogicalKeyboardKey.arrowRight) dir = _rtl ? -1 : 1;
    if (k == LogicalKeyboardKey.arrowLeft) dir = _rtl ? 1 : -1;
    if (k == LogicalKeyboardKey.pageDown || k == LogicalKeyboardKey.space) dir = 1;
    if (k == LogicalKeyboardKey.pageUp) dir = -1;
    if (dir == null) return KeyEventResult.ignored;
    _turnBy(dir);
    return KeyEventResult.handled;
  }

  // ---------------------------------------------------------------------------------------------------------- build

  int? _pageOf(int face) {
    if (face < 1 || face > _faces) return null;
    return _start + face - 1;
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? BookStyle.of(context);
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: ColoredBox(
        color: style.backdrop,
        child: LayoutBuilder(builder: (context, box) {
          _layout(box.biggest);
          return Stack(clipBehavior: Clip.hardEdge, children: [
            Positioned.fill(
              child: Semantics(
                label: 'book_reader'.tr,
                value: '${_reportedPage + 1} / ${widget.pageCount}',
                increasedValue: '${math.min(widget.pageCount, _reportedPage + 2)} / ${widget.pageCount}',
                decreasedValue: '${math.max(1, _reportedPage)} / ${widget.pageCount}',
                onIncrease: () => _turnBy(1),
                onDecrease: () => _turnBy(-1),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onTapUp: _onTapUp,
                  onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
                  onDoubleTap: _onDoubleTap,
                  onPanStart: _onPanStart,
                  onPanUpdate: (d) {
                    _lastPan = d.localPosition;
                    _onPanUpdate(d);
                  },
                  onPanEnd: _onPanEnd,
                  child: ClipRect(child: _bookLayer(context, style)),
                ),
              ),
            ),
            if (_zoomPage != null) Positioned.fill(child: _zoomLayer(context, style)),
          ]);
        }),
      ),
    );
  }

  void _layout(Size area) {
    final pad = area.shortestSide < 480 ? AppSpace.sm : AppSpace.xl;
    final availW = math.max(1.0, area.width - 2 * pad), availH = math.max(1.0, area.height - 2 * pad);
    final a = widget.pageAspect <= 0 ? 0.707 : widget.pageAspect;
    final wasSpread = _spread;
    _spread = availW >= availH * a * AppBookMetrics.spreadAspect && _faces > 1;
    final margin = 1 + 2 * (AppBookMetrics.edge + AppBookMetrics.overhang);
    final across = _spread ? 2 * margin : margin;
    final w = math.min(availW / across, availH / (1 + 2 * AppBookMetrics.overhang) * a);
    _page = Size(w, w / a);
    final bw = _spread ? 2 * w : w;
    _block = Rect.fromLTWH((area.width - bw) / 2, (area.height - _page.height) / 2, bw, _page.height);
    if (wasSpread != _spread && _leaf != null) {
      _leaf = null;
      _hold = null;
    }
  }

  /// A rect of the left-to-right frame, placed in the block (mirrored for RTL).
  Rect _place(Rect r) => _rtl ? Rect.fromLTWH(_block.width - r.right, r.top, r.width, r.height) : r;

  Matrix4 _mirrorBlock() => Matrix4.identity()
    ..translateByDouble(_block.width, 0, 0, 1)
    ..scaleByDouble(-1, 1, 1, 1);

  List<Offset> _mirrorPage(List<Offset> poly) =>
      _rtl ? [for (final p in poly) Offset(_page.width - p.dx, p.dy)] : poly;

  Widget _bookLayer(BuildContext context, BookStyle style) {
    final w = _page.width, h = _page.height;
    assert(w >= 0 && h >= 0);
    final v = _hasCover ? _cover.value : 1.0;
    final left = Rect.fromLTWH(0, 0, w, h), right = Rect.fromLTWH(_pageLeft, 0, w, h);
    final open = v >= 1;

    // the book block slides from "cover in the middle" to "spread in the middle" while the cover opens
    final shift = _spread ? (1 - v) * -w / 2 * (_rtl ? -1 : 1) : 0.0;

    final children = <Widget>[];
    // boards and the paper block's sides, under everything
    final leftShare = _spread && open ? (_spreadAt * 2) / math.max(1, _faces) : 0.0;
    final rightShare = (_faces - (_spread ? _spreadAt * 2 + 1 : _face)).clamp(0, _faces) / math.max(1, _faces);
    children.add(Positioned.fill(
      child: CustomPaint(
        painter: _BlockPainter(
          style: style,
          page: _page,
          spread: _spread,
          leftOpen: _spread && v > 0.5,
          leftShare: leftShare,
          rightShare: rightShare,
          board: _hasCover,
          rtl: _rtl,
        ),
      ),
    ));

    final leaf = _leaf;
    if (_reduced || leaf == null || !open) {
      children.addAll(_staticPages(left, right, open || !_hasCover, _slide));
    } else {
      children.addAll(_turningPages(leaf, left, right, style));
    }

    if (_hasCover && !open) children.add(_coverLayer(v, right, style));

    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fromRect(
        rect: _block.shift(Offset(shift, 0)),
        child: Stack(clipBehavior: Clip.none, children: children),
      ),
    ]);
  }

  Widget _faceView(int face, {required bool logicalLeft, BookStyle? style}) {
    final s = style ?? widget.style ?? BookStyle.of(context);
    // the spine is on a left page's right edge (a right page's left edge); a right-to-left book mirrors that
    final spineLeft = logicalLeft == _rtl;
    final page = _pageOf(face);
    final Widget content = face == 0
        ? ColoredBox(color: s.endpaper)
        : page == null
            ? const SizedBox.expand()
            : widget.pageBuilder(context, page);
    return _Paper(style: s, spineLeft: spineLeft, single: !_spread, child: content);
  }

  List<Widget> _staticPages(Rect left, Rect right, bool open, double slide) {
    final out = <Widget>[];
    Widget at(Rect r, Widget child) => Positioned.fromRect(rect: _place(r), child: child);
    final dx = _rtl ? -slide : slide;
    if (_spread) {
      final s = _spreadAt;
      Widget view(int sp) => Stack(clipBehavior: Clip.none, children: [
            if (open) at(left, _faceView(sp * 2, logicalLeft: true)),
            at(right, _faceView(sp * 2 + 1, logicalLeft: false)),
          ]);
      out.add(Positioned.fill(child: Transform.translate(offset: Offset(dx, 0), child: view(s))));
      if (slide != 0) {
        final other = slide < 0 ? s + 1 : s - 1;
        if (other >= 0 && other <= _lastSpread) {
          final off = dx + (slide < 0 ? 1 : -1) * (_rtl ? -1 : 1) * _block.width;
          out.add(Positioned.fill(child: Transform.translate(offset: Offset(off, 0), child: view(other))));
        }
      }
    } else {
      out.add(Positioned.fill(
          child: Transform.translate(
              offset: Offset(dx, 0),
              child: Stack(clipBehavior: Clip.none, children: [at(right, _faceView(_face, logicalLeft: false))]))));
      if (slide != 0) {
        final other = slide < 0 ? _face + 1 : _face - 1;
        if (other >= 1 && other <= _faces) {
          final off = dx + (slide < 0 ? 1 : -1) * (_rtl ? -1 : 1) * (_page.width + AppSpace.md);
          out.add(Positioned.fill(
              child: Transform.translate(
                  offset: Offset(off, 0),
                  child: Stack(clipBehavior: Clip.none, children: [at(right, _faceView(other, logicalLeft: false))]))));
        }
      }
    }
    return out;
  }

  List<Widget> _turningPages(int leaf, Rect left, Rect right, BookStyle style) {
    final w = _page.width, h = _page.height;
    final curl = BookCurl(_page, Offset(w, _cornerY * h), _corner);
    final front = _spread ? leaf * 2 + 1 : leaf;
    final back = _spread ? leaf * 2 + 2 : leaf;
    final under = _spread ? leaf * 2 + 3 : leaf + 1;
    final out = <Widget>[];
    Widget at(Rect r, Widget child) => Positioned.fromRect(rect: _place(r), child: child);

    if (_spread) out.add(at(left, _faceView(leaf * 2, logicalLeft: true)));
    out.add(at(right, _faceView(under, logicalLeft: false)));
    out.add(at(
      right,
      ClipPath(clipper: _PolyClipper(_mirrorPage(curl.kept)), child: _faceView(front, logicalLeft: false)),
    ));
    // shadows: the flap's on the page beneath (along the fold) and on what it lies over
    out.add(Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _CurlShadowPainter(curl: curl, pageLeft: _pageLeft, style: style, mirror: _rtl ? _mirrorBlock() : null),
        ),
      ),
    ));
    // the flap: the back of the leaf, laid across the fold
    final m = Matrix4.translationValues(_pageLeft, 0, 0)..multiply(curl.backMatrix);
    final x = _rtl ? (_mirrorBlock()..multiply(m)..multiply(_mirrorPageMatrix())) : m;
    final backFace = _spread
        ? _faceView(back, logicalLeft: true)
        : _Ghost(style: style, child: _faceView(front, logicalLeft: false));
    out.add(Positioned(
      left: 0,
      top: 0,
      width: w,
      height: h,
      child: IgnorePointer(
        child: Transform(
          transform: x,
          child: ClipPath(
            clipper: _PolyClipper(_mirrorPage(curl.backClip)),
            child: Stack(fit: StackFit.expand, children: [
              backFace,
              CustomPaint(painter: _FlapShadePainter(curl: curl, style: style, mirrored: _rtl)),
            ]),
          ),
        ),
      ),
    ));
    return out;
  }

  Matrix4 _mirrorPageMatrix() => Matrix4.identity()
    ..translateByDouble(_page.width, 0, 0, 1)
    ..scaleByDouble(-1, 1, 1, 1);

  /// The hard cover on its hinge: the front until it stands up, then its inside (the endpaper) as it lies down.
  Widget _coverLayer(double v, Rect right, BookStyle style) {
    final w = _page.width;
    final o = w * AppBookMetrics.overhang;
    final r = _place(Rect.fromLTRB(right.left, right.top - o, right.right + o + w * AppBookMetrics.edge, right.bottom + o));
    final angle = v * math.pi;
    final m = Matrix4.identity()
      ..setEntry(3, 2, AppBookMetrics.perspective * 300 / math.max(1.0, w))
      ..rotateY(_rtl ? -angle : angle);
    final front = v < 0.5;
    final darken = math.sin(angle) * 0.45;
    final hingeLeft = !_rtl;
    final Widget face = front
        ? _CoverFront(style: style, hingeLeft: hingeLeft, child: widget.pageBuilder(context, 0))
        : Transform.flip(flipX: true, child: _CoverInside(style: style, hingeLeft: !hingeLeft, overhang: o));
    return Positioned.fromRect(
      rect: r,
      child: IgnorePointer(
        child: Transform(
          alignment: hingeLeft ? Alignment.centerLeft : Alignment.centerRight,
          transform: m,
          child: Stack(fit: StackFit.expand, children: [
            face,
            if (darken > 0.01) ColoredBox(color: style.ink.withValues(alpha: darken * (front ? 0.6 : 1))),
          ]),
        ),
      ),
    );
  }

  Widget _zoomLayer(BuildContext context, BookStyle style) {
    final page = _zoomPage!;
    final builder = widget.zoomBuilder ?? widget.pageBuilder;
    final size = MediaQuery.sizeOf(context);
    if (_zoomCtl.value.isIdentity()) {
      const s = 2.5;
      _zoomCtl.value = Matrix4.identity()
        ..translateByDouble(-_zoomFocal.dx * (s - 1), -_zoomFocal.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
    return ColoredBox(
      color: style.backdrop,
      child: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            onDoubleTap: () => setState(() {
              _zoomPage = null;
              _zoomCtl.value = Matrix4.identity();
            }),
            child: InteractiveViewer(
              transformationController: _zoomCtl,
              minScale: 1,
              maxScale: 6,
              child: Center(
                child: AspectRatio(
                  aspectRatio: widget.pageAspect,
                  child: SizedBox(
                    width: size.width,
                    child: ColoredBox(color: style.paper, child: builder(context, page)),
                  ),
                ),
              ),
            ),
          ),
        ),
        PositionedDirectional(
          top: AppSpace.sm,
          end: AppSpace.sm,
          child: AppIconButton(
            icon: Icons.close_rounded,
            tooltip: 'book_zoom_close'.tr,
            variant: AppIconButtonVariant.tonal,
            onHero: true,
            onPressed: () => setState(() {
              _zoomPage = null;
              _zoomCtl.value = Matrix4.identity();
            }),
          ),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------------------------------------------------------------ parts

/// One sheet of paper: the page on paper, the gutter's shadow at the spine and a faint curve at the outer edge.
class _Paper extends StatelessWidget {
  const _Paper({required this.style, required this.spineLeft, required this.single, required this.child});

  final BookStyle style;
  final bool spineLeft, single;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: style.paper,
      child: Stack(fit: StackFit.expand, children: [
        child,
        IgnorePointer(child: CustomPaint(painter: _GutterPainter(style: style, spineLeft: spineLeft, soft: single))),
      ]),
    );
  }
}

/// The back of a page in a one-page book: the same sheet seen from behind (its print showing through, mirrored).
class _Ghost extends StatelessWidget {
  const _Ghost({required this.style, required this.child});

  final BookStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Transform.flip(flipX: true, child: child),
        ColoredBox(color: style.paper.withValues(alpha: 0.86)),
      ]);
}

class _CoverFront extends StatelessWidget {
  const _CoverFront({required this.style, required this.hingeLeft, required this.child});

  final BookStyle style;
  final bool hingeLeft;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = Radius.circular(AppRadius.chip);
    final radius = hingeLeft
        ? BorderRadius.only(topRight: r, bottomRight: r)
        : BorderRadius.only(topLeft: r, bottomLeft: r);
    return ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: style.board,
        child: Stack(fit: StackFit.expand, children: [
          child,
          CustomPaint(painter: _HingePainter(style: style, hingeLeft: hingeLeft)),
        ]),
      ),
    );
  }
}

class _CoverInside extends StatelessWidget {
  const _CoverInside({required this.style, required this.hingeLeft, required this.overhang});

  final BookStyle style;
  final bool hingeLeft;
  final double overhang;

  @override
  Widget build(BuildContext context) {
    final r = Radius.circular(AppRadius.chip);
    final radius = hingeLeft
        ? BorderRadius.only(topRight: r, bottomRight: r)
        : BorderRadius.only(topLeft: r, bottomLeft: r);
    return ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: style.board,
        child: Padding(
          padding: EdgeInsets.fromLTRB(hingeLeft ? 0 : overhang, overhang, hingeLeft ? overhang : 0, overhang),
          child: _Paper(style: style, spineLeft: hingeLeft, single: false, child: ColoredBox(color: style.endpaper)),
        ),
      ),
    );
  }
}

class _PolyClipper extends CustomClipper<Path> {
  _PolyClipper(this.poly);

  final List<Offset> poly;

  @override
  Path getClip(Size size) => poly.length < 3 ? Path() : (Path()..addPolygon(poly, true));

  @override
  bool shouldReclip(_PolyClipper old) => !_samePoly(old.poly, poly);
}

bool _samePoly(List<Offset> a, List<Offset> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The spine's shadow on a page (deep in the fold, gone a seventh of the way in) and the paper's faint curve at the
/// outer edge. A one-page view keeps only a breath of it.
class _GutterPainter extends CustomPainter {
  _GutterPainter({required this.style, required this.spineLeft, required this.soft});

  final BookStyle style;
  final bool spineLeft, soft;

  @override
  void paint(Canvas canvas, Size size) {
    final g = size.width * AppBookMetrics.gutter * (soft ? 0.45 : 1);
    final ink = style.ink;
    final k = soft ? 0.5 : 1.0;
    final spine = spineLeft ? 0.0 : size.width;
    final into = spineLeft ? 1.0 : -1.0;
    final rect = Rect.fromLTRB(math.min(spine, spine + into * g), 0, math.max(spine, spine + into * g), size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: spineLeft ? Alignment.centerLeft : Alignment.centerRight,
          end: spineLeft ? Alignment.centerRight : Alignment.centerLeft,
          colors: [
            ink.withValues(alpha: 0.30 * k),
            ink.withValues(alpha: 0.12 * k),
            style.shine.withValues(alpha: 0.10 * k),
            ink.withValues(alpha: 0.0),
          ],
          stops: const [0, 0.22, 0.55, 1],
        ).createShader(rect),
    );
    // the outer edge rounds away from the light
    final e = size.width * 0.035;
    final outer = spineLeft ? size.width : 0.0;
    final orect = Rect.fromLTRB(math.min(outer, outer - into * e), 0, math.max(outer, outer - into * e), size.height);
    canvas.drawRect(
      orect,
      Paint()
        ..shader = LinearGradient(
          begin: spineLeft ? Alignment.centerRight : Alignment.centerLeft,
          end: spineLeft ? Alignment.centerLeft : Alignment.centerRight,
          colors: [ink.withValues(alpha: 0.08), ink.withValues(alpha: 0)],
        ).createShader(orect),
    );
  }

  @override
  bool shouldRepaint(_GutterPainter old) => old.style != style || old.spineLeft != spineLeft || old.soft != soft;
}

/// The cloth hinge of the hard cover: a groove a little in from the spine.
class _HingePainter extends CustomPainter {
  _HingePainter({required this.style, required this.hingeLeft});

  final BookStyle style;
  final bool hingeLeft;

  @override
  void paint(Canvas canvas, Size size) {
    // the board catches the light from above, away from the spine
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: hingeLeft ? Alignment.topRight : Alignment.topLeft,
          end: hingeLeft ? Alignment.bottomLeft : Alignment.bottomRight,
          colors: [
            style.shine.withValues(alpha: 0.14),
            style.shine.withValues(alpha: 0.0),
            style.ink.withValues(alpha: 0.0),
            style.ink.withValues(alpha: 0.18),
          ],
          stops: const [0, 0.35, 0.6, 1],
        ).createShader(all),
    );
    final w = size.width * 0.07;
    final rect = hingeLeft ? Rect.fromLTWH(0, 0, w, size.height) : Rect.fromLTWH(size.width - w, 0, w, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: hingeLeft ? Alignment.centerLeft : Alignment.centerRight,
          end: hingeLeft ? Alignment.centerRight : Alignment.centerLeft,
          colors: [
            style.ink.withValues(alpha: 0.45),
            style.shine.withValues(alpha: 0.18),
            style.ink.withValues(alpha: 0.30),
            style.shine.withValues(alpha: 0.10),
            style.ink.withValues(alpha: 0.0),
          ],
          stops: const [0, 0.35, 0.55, 0.7, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_HingePainter old) => old.style != style || old.hingeLeft != hingeLeft;
}

/// Under the pages: the book's shadow on the table, the hard cover's boards and the paper block's sides (as thick
/// as the pages left on each side).
class _BlockPainter extends CustomPainter {
  _BlockPainter({
    required this.style,
    required this.page,
    required this.spread,
    required this.leftOpen,
    required this.leftShare,
    required this.rightShare,
    required this.board,
    required this.rtl,
  });

  final BookStyle style;
  final Size page;
  final bool spread, leftOpen, board, rtl;
  final double leftShare, rightShare;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final w = page.width, h = page.height;
    final o = board ? w * AppBookMetrics.overhang : 0.0;
    final edgeMax = w * AppBookMetrics.edge;
    final rightX = spread ? w : 0.0;
    // what lies on the table: the right half always, the left half once the cover lies open
    final leftX = spread && leftOpen ? -o - edgeMax : rightX;
    final body = Rect.fromLTRB(leftX, -o, rightX + w + edgeMax + o, h + o);
    final rr = RRect.fromRectAndRadius(body, const Radius.circular(AppRadius.chip));
    canvas.drawShadow(Path()..addRRect(rr), style.ink, w * 0.035, false);
    if (board) canvas.drawRRect(rr, Paint()..color = style.board);

    void sheets(double share, bool rightSide) {
      if (share <= 0) return;
      final t = math.max(edgeMax * 0.25, edgeMax * share);
      final step = math.max(1.0, w * 0.0035);
      final n = (t / step).ceil();
      for (var i = n; i >= 1; i--) {
        final x0 = rightSide ? rightX + w : (spread ? 0.0 : rightX);
        final dx = i * step;
        final inset = i * step * 0.35;
        final r = rightSide
            ? Rect.fromLTRB(x0, inset, x0 + dx, h - inset)
            : Rect.fromLTRB(x0 - dx, inset, x0, h - inset);
        canvas.drawRect(r, Paint()..color = i.isEven ? style.edge : style.paper);
      }
      final line = Paint()
        ..color = style.ink.withValues(alpha: 0.18)
        ..strokeWidth = math.max(0.5, step * 0.25);
      final x = rightSide ? rightX + w + n * step : (spread ? 0.0 : rightX) - n * step;
      canvas.drawLine(Offset(x, n * step * 0.35), Offset(x, h - n * step * 0.35), line);
    }

    sheets(rightShare, true);
    if (spread && leftOpen) sheets(leftShare, false);
  }

  @override
  bool shouldRepaint(_BlockPainter old) =>
      old.style != style ||
      old.page != page ||
      old.spread != spread ||
      old.leftOpen != leftOpen ||
      old.leftShare != leftShare ||
      old.rightShare != rightShare ||
      old.board != board ||
      old.rtl != rtl;
}

/// What the lifted flap does to the pages around it: the shade it throws on the page it uncovers (dark at the fold,
/// fading out) and its soft shadow on what it lies over.
class _CurlShadowPainter extends CustomPainter {
  _CurlShadowPainter({required this.curl, required this.pageLeft, required this.style, this.mirror});

  final BookCurl curl;
  final double pageLeft;
  final BookStyle style;
  final Matrix4? mirror;

  @override
  void paint(Canvas canvas, Size size) {
    if (curl.isFlat) return;
    if (mirror != null) canvas.transform(mirror!.storage);
    canvas.translate(pageLeft, 0);
    final w = curl.page.width;
    final t = curl.progress;
    final lift = math.sin(math.pi * t);

    // under the flap: the page it uncovers, darkest along the fold
    final revealed = curl.flap;
    if (revealed.length >= 3) {
      final reach = w * (0.10 + 0.22 * lift);
      final a = curl.origin, b = curl.origin + curl.normal * reach;
      canvas.save();
      canvas.clipPath(Path()..addPolygon(revealed, true));
      canvas.drawPaint(Paint()
        ..shader = ui.Gradient.linear(a, b, [
          style.ink.withValues(alpha: 0.42 * (0.4 + 0.6 * lift)),
          style.ink.withValues(alpha: 0.10 * lift),
          style.ink.withValues(alpha: 0),
        ], const [0, 0.35, 1]));
      canvas.restore();
    }

    // the flap's own shadow on the page it lies over
    final folded = curl.folded;
    if (folded.length >= 3) {
      final path = Path()..addPolygon(folded, true);
      canvas.save();
      // only outside the flap's outline, never across the uncovered page
      canvas.clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Rect.fromLTWH(-w * 2, -w, w * 4, curl.page.height + 2 * w))
        ..addPolygon(revealed, true));
      canvas.drawShadow(path, style.ink, w * (0.012 + 0.03 * lift), false);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CurlShadowPainter old) => true;
}

/// The flap's light: a crease at the fold, a highlight where the paper bends toward the light, then a shade
/// growing to its edge. Drawn in the back page's own box (the flap is transformed afterwards).
class _FlapShadePainter extends CustomPainter {
  _FlapShadePainter({required this.curl, required this.style, required this.mirrored});

  final BookCurl curl;
  final BookStyle style;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    if (curl.isFlat) return;
    final w = curl.page.width;
    // in the back page's box, the fold runs through the mirror of the fold's origin; the flap lies on the corner
    // side of it (the mirror of the normal)
    Offset back(Offset p) => Offset(w - p.dx, p.dy);
    var o = back(curl.origin);
    var n = Offset(-curl.normal.dx, curl.normal.dy);
    if (mirrored) {
      o = Offset(w - o.dx, o.dy);
      n = Offset(-n.dx, n.dy);
    }
    double reach = 0;
    for (final p in curl.flap) {
      final q = back(p);
      final qq = mirrored ? Offset(w - q.dx, q.dy) : q;
      reach = math.max(reach, (qq - o).dx * n.dx + (qq - o).dy * n.dy);
    }
    if (reach < 1) return;
    final a = o, b = o + n * reach;
    final crease = math.min(0.06, w * 0.02 / reach);
    canvas.drawPaint(Paint()
      ..shader = ui.Gradient.linear(a, b, [
        style.ink.withValues(alpha: 0.28),
        style.shine.withValues(alpha: 0.55),
        style.shine.withValues(alpha: 0.0),
        style.ink.withValues(alpha: 0.0),
        style.ink.withValues(alpha: 0.12),
      ], [0, crease * 1.2, crease * 5, 0.55, 1]));
  }

  @override
  bool shouldRepaint(_FlapShadePainter old) => true;
}
