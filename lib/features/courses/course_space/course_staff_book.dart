// lib/features/courses/course_space/course_staff_book.dart
//
// The course's book on the staff's header (CP1, the course desk C2): the teacher, a supervisor or an admin who opens
// the course page sees the course as the same book the student sees (SubjectBook + SubjectBookStage, D-1929), and
// the book opens on the course's figures. The staff book draws its OWN inside page («أرقام الدورة»): up to six
// tiles (students, earnings, classes, hours, price, rating), each with its footer, its mini bars or its tap; the
// cover's back is the student book's picture page with the classes done as a ring. A draft wears «مسودة» as a
// ribbon across the cover's head. Plain values only, no provider and no request of its own: the screen hands over
// the numbers its header already holds.
//
//   wide      the book stands at the END of the header (R2 B1) and its room never changes. A resting mouse opens
//             it, a tap or Enter / Space opens it and holds it. Open, the book is an OVERLAY (OverlayPortal, anchored
//             to the book's end edge by a CompositedTransformFollower): it grows to [CourseStaffBook.spreadPage] and
//             the cover turns toward the start, so the spread lies over the text and nothing below moves. It
//             closes when the mouse leaves a spread the mouse opened, on a tap outside, Esc, its ✕, a second tap or
//             Enter, or any scroll of the page.
//   compact   the small book beside the title: a tap, Enter or Space opens the spread in a sheet.
//   inPlace   the phone's book box: the closed cover stands centred at [CourseStaffBook.width] with «افتح الكتاب»
//             under it; a tap, Enter or Space opens one paper page as an overlay card as wide as the box, anchored
//             at the cover's top (kept on screen, at most AppBookBox.phonePageMax of its height, scrolling inside),
//             over a scrim: a strip (title · ✕), the figures in two columns, then the classes done. The layout under
//             it never moves.
//
// Motion: the stage's own cover turn and the spread's growth (twice the slow step), the phone page's fade (the slow
// step); nothing under Reduce motion.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show lerpDouble;

import 'package:flutter/gestures.dart' show PointerDeviceKind, PointerEnterEvent;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/services.dart';

import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase;
import 'package:flutter_education_app/design/motion/motion.dart' show AppPop, AppWobble;
import 'package:flutter_education_app/features/courses/course_space/subject_space_parts.dart';

/// A figure tile's tint: the brand's petrol, its orange, or the plain paper (never purple or pink).
enum CourseBookTone { petrol, orange, neutral }

/// One figure on the book's inside page (it mirrors `CourseSpaceStat`).
class CourseBookStat {
  const CourseBookStat({
    required this.icon,
    required this.value,
    required this.label,
    this.tone = CourseBookTone.neutral,
    this.footer,
    this.bars,
    this.barsCaption,
    this.onTap,
    this.warn = false,
  });

  final IconData icon;
  final String value, label;
  final CourseBookTone tone;

  /// The hint under the figure («8 محاضرة · 4 سكشن»).
  final String? footer;

  /// Recent values, oldest first (the earnings' last 8 weeks), and their caption («آخر 8 أسابيع»).
  final List<num>? bars;
  final String? barsCaption;

  /// The tile opens something (the students tile → الطلاب); it wears a chevron and is a full touch target.
  final VoidCallback? onTap;

  /// Something here is late: the figure turns to the danger ink.
  final bool warn;

  /// What a screen reader hears for this figure.
  String get spoken => [value, label, if (footer != null && footer!.isNotEmpty) footer!].join(' ');
}

/// Everything the staff's book shows.
class CourseStaffBookData {
  const CourseStaffBookData({
    required this.title,
    this.subject,
    this.grade,
    this.teacher,
    this.imageUrl = '',
    this.stats = const [],
    this.progress,
    this.progressLabel,
    this.draft = false,
  });

  final String title;

  /// The server's subject (slug or name): the cover's colour.
  final String? subject, grade, teacher;
  final String imageUrl;

  /// Up to six: the inside page draws them in two columns.
  final List<CourseBookStat> stats;

  /// The classes done (0..1) on the picture page, and its line.
  final double? progress;
  final String? progressLabel;

  /// Not published yet: «مسودة» lies across the cover's head.
  final bool draft;

  /// What a screen reader says before the tap hint: the title and every figure (where the figures are heard once).
  String get spoken => appDigits([
        title,
        if (draft) 'a2_bk_st_draft'.tr,
        if (stats.isNotEmpty) '${'cp1_book_figures'.tr}: ${[for (final s in stats) s.spoken].join('، ')}',
        if (progressLabel != null && progressLabel!.isNotEmpty) progressLabel!,
      ].join('. '));
}

/// The phone card's figure tile: at least 64 dp tall.
const double _kPhoneTileMin = AppTouch.min + AppSpace.md;

/// The closed book's size for a width.
Size courseStaffBookSize(double width) => subjectBookSize(width);

class CourseStaffBook extends StatefulWidget {
  const CourseStaffBook({
    super.key,
    required this.data,
    required this.width,
    this.compact = false,
    this.inPlace = false,
    this.startOpen = false,
    this.spreadPage,
    this.onOpenChanged,
  });

  /// The book starts to open or to close.
  final ValueChanged<bool>? onOpenChanged;

  /// Wide: the open spread's page width (the book grows to it as it opens, `AppBookBox.spreadPageFor`); null = the
  /// closed [width].
  final double? spreadPage;

  final CourseStaffBookData data;

  /// The closed book's width; a wide book's stage is twice that. In place: the closed cover's width (the box picks
  /// it, about 55 % of its width).
  final double width;

  /// The small book beside the title: it opens in a sheet.
  final bool compact;

  /// The phone's book box: it opens in place into one page at its natural height (wins over [compact]).
  final bool inPlace;

  /// Open from the first frame (renders, tests).
  final bool startOpen;

  @override
  State<CourseStaffBook> createState() => _CourseStaffBookState();
}

class _CourseStaffBookState extends State<CourseStaffBook> with SingleTickerProviderStateMixin {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();

  /// 0 closed → 1 open: the wide spread's growth and shadow, the phone page's fade and scrim.
  late final AnimationController _grow = AnimationController(vsync: this, value: _startsOpen ? 1 : 0);

  /// Wanted open (the overlay is showing or opening) · the overlay stage's cover · held by a tap or a key (the mouse
  /// leaving does not close it) · the keyboard's ring.
  late bool _open = _startsOpen;
  late bool _stageOpen = _startsOpen;
  late bool _held = _startsOpen;
  bool _focused = false;
  Timer? _hoverTimer;
  final List<ScrollPosition> _scrolls = [];

  /// The phone: the closed book's rect in the overlay, and the screen it was measured on.
  Rect? _anchor;
  Size? _screen;

  CourseStaffBookData get d => widget.data;

  bool get _sheet => widget.compact && !widget.inPlace;

  bool get _startsOpen => widget.startOpen && !_sheet;

  Duration get _turnTime => AppMotion.of(context).slow * (widget.inPlace ? 1 : 2);

  @override
  void initState() {
    super.initState();
    if (_startsOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_open) return;
        if (widget.inPlace) _measure();
        _portal.show();
        _watch();
        setState(() {});
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the phone's page stands where the book was measured: a new screen size closes it
    final screen = MediaQuery.maybeSizeOf(context);
    if (widget.inPlace && _open && _screen != null && screen != _screen) _closeSoon();
    _screen = screen;
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    _unwatch();
    _grow.dispose();
    super.dispose();
  }

  Widget _book(SubjectBookFace face, Size size) {
    if (face == SubjectBookFace.inside) return CourseFiguresPage(data: d, size: size);
    final book = SubjectBook(
      title: d.title,
      subject: d.subject,
      grade: d.grade,
      teacher: d.teacher,
      progress: d.progress,
      progressLabel: d.progressLabel == null ? null : appDigits(d.progressLabel!),
      imageUrl: d.imageUrl,
      face: face,
      size: size,
      showOpenChip: !widget.compact && !widget.inPlace && size.width >= kSubjectBookWide.width,
    );
    if (face != SubjectBookFace.cover || !d.draft) return book;
    return Stack(clipBehavior: Clip.none, children: [book, _DraftRibbon(size: size)]);
  }

  // ── open and close ─────────────────────────────────────────────────────────

  void _toggle() {
    if (_sheet) {
      _openSheet();
      return;
    }
    if (_open) {
      _close();
    } else {
      _openBook(held: true);
    }
  }

  /// A tap on the open spread: a spread the mouse opened is held open, a held one closes.
  void _spreadTap() {
    if (_held) {
      _close();
    } else {
      setState(() => _held = true);
    }
  }

  void _openBook({required bool held}) {
    _hoverTimer?.cancel();
    if (_open) {
      if (held && !_held) setState(() => _held = true);
      return;
    }
    if (widget.inPlace) _measure();
    setState(() {
      _open = true;
      _held = held;
      // the overlay's stage is built closed, then turns its cover on the next frame
      _stageOpen = widget.inPlace;
    });
    _portal.show();
    _grow.animateTo(1, duration: _turnTime);
    if (!widget.inPlace) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open && !_stageOpen) setState(() => _stageOpen = true);
      });
    }
    _watch();
    widget.onOpenChanged?.call(true);
  }

  void _close() {
    if (!_open) return;
    _hoverTimer?.cancel();
    setState(() {
      _open = false;
      _stageOpen = false;
      _held = false;
    });
    _unwatch();
    widget.onOpenChanged?.call(false);
    _grow.animateBack(0, duration: _turnTime).whenCompleteOrCancel(() {
      if (mounted && !_open && _portal.isShowing) setState(_portal.hide);
    });
  }

  /// [_close] from a listener that may run inside a frame (a scroll position, a new screen size).
  void _closeSoon() {
    if (WidgetsBinding.instance.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _close();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _close();
    });
  }

  // ── what closes an open book: Esc, any scroll of the page ──────────────────

  void _watch() {
    _unwatch();
    HardwareKeyboard.instance.addHandler(_onKey);
    var s = context.findAncestorStateOfType<ScrollableState>();
    while (s != null) {
      s.position.addListener(_closeSoon);
      _scrolls.add(s.position);
      s = s.context.findAncestorStateOfType<ScrollableState>();
    }
  }

  void _unwatch() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    for (final p in _scrolls) {
      p.removeListener(_closeSoon);
    }
    _scrolls.clear();
  }

  bool _onKey(KeyEvent e) {
    if (!_open || e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) return false;
    _close();
    return true;
  }

  // ── a mouse on the closed wide book ────────────────────────────────────────

  void _enter(PointerEnterEvent e) {
    if (e.kind == PointerDeviceKind.touch || _open) return;
    _hoverTimer?.cancel();
    _hoverTimer = Timer(kSubjectBookHoverIntent, () {
      if (mounted && !_open) _openBook(held: false);
    });
  }

  void _openSheet() => showAppSheet<void>(
        context,
        (sheet) => AppAreaScope(
          area: AppArea.learn,
          child: SubjectBookSheet(book: _book, onClose: () => Navigator.of(sheet).maybePop()),
        ),
      );

  /// The phone: where the closed book stands in the overlay.
  void _measure() {
    final box = context.findRenderObject();
    final overlay = Overlay.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || overlay is! RenderBox || !box.hasSize || !box.attached) return;
    _anchor = MatrixUtils.transformRect(box.getTransformTo(overlay), Offset.zero & box.size);
  }

  // ── the overlays ───────────────────────────────────────────────────────────

  /// The wide spread: two pages, the figures where the closed book stands and the cover's back toward the start,
  /// over the text; it grows from the closed size to [CourseStaffBook.spreadPage].
  Widget _spreadOverlay(BuildContext context) {
    final size = courseStaffBookSize(widget.width);
    final grown = math.max(widget.spreadPage ?? widget.width, widget.width) / widget.width;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final endTop = rtl ? Alignment.topLeft : Alignment.topRight;
    final t = CurvedAnimation(parent: _grow, curve: Curves.easeInOutCubic);
    final settle = CurvedAnimation(parent: _grow, curve: const Interval(.5, 1));
    final spread = SizedBox(
      key: const ValueKey('course_book.spread'),
      width: size.width * 2,
      height: size.height,
      child: Stack(clipBehavior: Clip.none, children: [
        // the dialog-level shadow under the whole spread, once the cover's back lies flat
        Positioned.fill(
          child: IgnorePointer(
            child: FadeTransition(
              opacity: settle,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  boxShadow: AppElevation.of(context, 4),
                ),
              ),
            ),
          ),
        ),
        // the cover's back lies outside the stage's own box: a tap there is the spread's, never the text's below
        Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _spreadTap)),
        PositionedDirectional(
          end: 0,
          top: 0,
          width: size.width,
          height: size.height,
          // the stage's floor shadow widens past the end edge: keep it under the spread
          child: ClipRRect(
            clipper: _SpreadClip(rtl: rtl),
            child: SubjectBookStage(
              open: _stageOpen,
              onToggle: _spreadTap,
              closed: size,
              hint: false,
              followScroll: false,
              semanticsLabel: d.spoken,
              book: _book,
            ),
          ),
        ),
        // the ✕ on the cover's back, at the spread's outer corner
        PositionedDirectional(
          start: AppSpace.xxs,
          top: AppSpace.xxs,
          child: FadeTransition(
            opacity: settle,
            child: AppIconButton(icon: Icons.close_rounded, tooltip: 'sb_subj_close_book'.tr, onPressed: _close),
          ),
        ),
      ]),
    );
    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        targetAnchor: endTop,
        followerAnchor: endTop,
        child: AnimatedBuilder(
          animation: t,
          builder: (context, child) =>
              Transform.scale(scale: ui.lerpDouble(1, grown, t.value)!, alignment: endTop, child: child),
          child: TapRegion(
            onTapOutside: (_) => _close(),
            child: MouseRegion(
              onExit: (e) {
                if (e.kind != PointerDeviceKind.touch && !_held) _closeSoon();
              },
              child: Material(type: MaterialType.transparency, child: spread),
            ),
          ),
        ),
      ),
    );
  }

  /// The phone: a scrim, and one page as wide as the box from the cover's top.
  Widget _pageOverlay(BuildContext context) {
    final c = context.colors;
    final anchor = _anchor;
    final fade = CurvedAnimation(parent: _grow, curve: AppEase.out);
    return SizedBox.expand(
      child: Stack(children: [
        Positioned.fill(
          child: FadeTransition(
            opacity: fade,
            child: Semantics(
              button: true,
              label: 'sb_subj_close_book'.tr,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _close,
                child: ColoredBox(color: c.textDark.withValues(alpha: AppBookBox.phoneScrim)),
              ),
            ),
          ),
        ),
        if (anchor != null)
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _PageAt(anchor: anchor, pad: MediaQuery.paddingOf(context)),
              child: FadeTransition(
                opacity: fade,
                child: ScaleTransition(
                  scale: Tween<double>(begin: .96, end: 1).animate(fade),
                  alignment: Alignment.topCenter,
                  child: Material(
                    type: MaterialType.transparency,
                    child: _PhonePage(data: d, onClose: _close),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = courseStaffBookSize(widget.width);
    final showing = _portal.isShowing;
    final Widget body;
    if (widget.inPlace) {
      // the closed cover never leaves the layout: the open page is the overlay's
      body = _InPlaceBook(data: d, size: size, onToggle: _toggle, cover: (s) => _book(SubjectBookFace.cover, s));
    } else {
      final Widget closed = showing
          // the overlay's spread covers this room while it is open or closing
          ? SizedBox.fromSize(size: size)
          : MouseRegion(
              onEnter: _sheet ? null : _enter,
              onExit: (_) => _hoverTimer?.cancel(),
              child: SubjectBookStage(
                open: false,
                onToggle: _toggle,
                closed: size,
                hint: false,
                followScroll: false,
                semanticsLabel: d.spoken,
                book: _book,
              ),
            );
      body = Stack(clipBehavior: Clip.none, children: [
        CompositedTransformTarget(link: _link, child: closed),
        // the keyboard's ring around the closed book
        if (_focused)
          PositionedDirectional(
            start: -AppSpace.xxs,
            top: -AppSpace.xxs,
            width: size.width + AppSpace.xxs * 2,
            height: size.height + AppSpace.xxs * 2,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: c.onHero, width: AppBorder.focus),
                ),
              ),
            ),
          ),
      ]);
    }
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: widget.inPlace ? _pageOverlay : _spreadOverlay,
      child: FocusableActionDetector(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            _toggle();
            return null;
          }),
        },
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        mouseCursor: SystemMouseCursors.click,
        child: widget.inPlace && _focused
            ? DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: c.primary, width: AppBorder.focus),
                ),
                child: body,
              )
            : body,
      ),
    );
  }
}

/// The overlay stage's clip: the stage itself and the cover's back beside it toward the start. The stage's floor
/// shadow (under and past the end edge) is left out: the spread's own dialog-level shadow gives the depth.
class _SpreadClip extends CustomClipper<RRect> {
  const _SpreadClip({required this.rtl});

  final bool rtl;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
      Rect.fromLTRB(rtl ? 0 : -size.width, 0, rtl ? size.width * 2 : size.width, size.height),
      const Radius.circular(AppRadius.tile));

  @override
  bool shouldReclip(_SpreadClip old) => old.rtl != rtl;
}

/// The phone page's place: from the closed book's top, as wide as its box, kept on screen and at most
/// [AppBookBox.phonePageMax] of its height.
class _PageAt extends SingleChildLayoutDelegate {
  const _PageAt({required this.anchor, required this.pad});

  final Rect anchor;
  final EdgeInsets pad;

  double _top(Size size) => pad.top + AppSpace.md;

  double _bottom(Size size) => size.height - pad.bottom - AppSpace.md;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final h = constraints.maxHeight;
    final room = math.min(h * AppBookBox.phonePageMax, _bottom(constraints.biggest) - _top(constraints.biggest));
    final w = math.min(anchor.width, constraints.maxWidth);
    return BoxConstraints(minWidth: w, maxWidth: w, maxHeight: math.max(0, room));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final top = _top(size);
    final y = anchor.top.clamp(top, math.max(top, _bottom(size) - childSize.height)).toDouble();
    final x = anchor.left.clamp(0, math.max(0, size.width - childSize.width)).toDouble();
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_PageAt old) => old.anchor != anchor || old.pad != pad;
}

/// «مسودة» across the cover's head, under the gold bookmark ribbon.
class _DraftRibbon extends StatelessWidget {
  const _DraftRibbon({required this.size});

  final Size size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(AppAccent.sun);
    final small = size.width < kSubjectBookSheet.width;
    return PositionedDirectional(
      start: small ? AppSpace.xs : AppSpace.lg,
      end: 0,
      top: size.height * (small ? .12 : .2),
      child: IgnorePointer(
        child: Container(
          padding: EdgeInsets.symmetric(vertical: small ? AppSpace.hair : AppSpace.xxs, horizontal: AppSpace.sm),
          decoration: BoxDecoration(
            color: tone.tint,
            boxShadow: AppShadow.card(context),
            borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(AppSpace.xxs)),
          ),
          child: Text(
            'a2_bk_st_draft'.tr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: (small ? AppType.overline(context) : AppType.label(context))
                .copyWith(color: tone.ink, fontWeight: FontWeight.w700, letterSpacing: 0),
          ),
        ),
      ),
    );
  }
}

/// The staff book's inside page «أرقام الدورة»: the figures in two columns, the rows sharing the page's height (the
/// stage draws it at the reference size and scales it). Public so a render can show the page alone.
class CourseFiguresPage extends StatelessWidget {
  const CourseFiguresPage({super.key, required this.data, required this.size});

  final CourseStaffBookData data;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = data.stats.take(6).toList();
    final rows = (shown.length + 1) ~/ 2;
    final pad = size.width < kSubjectBookWide.width ? AppSpace.sm : AppSpace.lg;
    const gap = AppSpace.xs;
    return SizedBox.fromSize(
      size: size,
      child: Container(
        padding: EdgeInsets.all(pad),
        decoration: BoxDecoration(
          color: c.kit.warmTone.tint,
          borderRadius: const BorderRadiusDirectional.horizontal(
            start: Radius.circular(AppSpace.xxs),
            end: Radius.circular(AppRadius.tile),
          ),
          boxShadow: AppShadow.card(context),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('cp1_book_figures'.tr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
          const SizedBox(height: gap),
          for (var r = 0; r < rows; r++) ...[
            if (r > 0) const SizedBox(height: gap),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var k = 0; k < 2; k++) ...[
                  if (k > 0) const SizedBox(width: gap),
                  Expanded(
                    child: r * 2 + k < shown.length
                        ? AppPop(
                            delay: Duration(milliseconds: 100 * (r * 2 + k)),
                            child: CourseFigureTile(stat: shown[r * 2 + k], index: r * 2 + k, fixed: true),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ]),
            ),
          ],
          if (rows == 0) const Spacer(),
        ]),
      ),
    );
  }
}

/// One figure: the icon (and a chevron when it opens something), the value, the label, then its footer or its mini
/// bars. [fixed]: a tile of a fixed-shape page, whose content scales down instead of spilling out; otherwise the tile
/// takes its natural height (at least a touch target).
class CourseFigureTile extends StatelessWidget {
  const CourseFigureTile({super.key, required this.stat, required this.index, this.fixed = false});

  final CourseBookStat stat;
  final int index;
  final bool fixed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final orange = appTintOn(context, c.accent2Base, surface: c.cardBg);
    final (fill, ink) = switch (stat.tone) {
      CourseBookTone.petrol => (Color.alphaBlend(c.primaryTint, c.cardBg), c.primary),
      CourseBookTone.orange => (orange, appInkOn(context, c.accent2Base, orange)),
      CourseBookTone.neutral => (c.cardBg, c.textDark),
    };
    final radius = BorderRadius.circular(AppRadius.tile);
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(stat.icon, size: AppIconSize.sm, color: ink),
          const Spacer(),
          if (stat.onTap != null) Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: ink),
        ]),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(appDigits(stat.value),
              maxLines: 1,
              // the wide page: a headline figure; the phone card: a section-size one (R2 B1)
              style: (fixed ? AppType.headline(context) : AppType.section(context)).copyWith(
                  color: stat.warn ? c.danger : ink, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
        Text(appDigits(stat.label),
            maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
        if (stat.footer != null && stat.footer!.isNotEmpty)
          Text(appDigits(stat.footer!),
              maxLines: fixed ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: c.textLight)),
        if (stat.bars != null && stat.bars!.length > 1) ...[
          const SizedBox(height: AppSpace.xxs),
          AppMiniBars(
            values: stat.bars!,
            color: ink,
            caption: stat.barsCaption == null ? null : appDigits(stat.barsCaption!),
          ),
        ],
      ],
    );
    // a fixed-shape tile: large text scales the content down instead of spilling out
    final Widget inner = fixed
        ? LayoutBuilder(
            builder: (context, box) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(width: box.maxWidth, child: content),
            ),
          )
        : content;
    final tile = Container(
      key: ValueKey('course_book.stat.$index'),
      // the phone card's tiles stand at least 64 dp; a fixed page's rows share its height
      constraints: BoxConstraints(minHeight: (fixed ? AppTouch.min : _kPhoneTileMin) / SubjectBookScale.of(context)),
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: radius,
        border: stat.tone == CourseBookTone.neutral ? Border.all(color: c.kit.line, width: AppBorder.hairline) : null,
      ),
      child: inner,
    );
    if (stat.onTap == null) return tile;
    return Semantics(
      button: true,
      container: true,
      label: appDigits(stat.spoken),
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: radius, onTap: stat.onTap, child: tile),
      ),
    );
  }
}

/// The phone's closed book: the cover centred with «افتح الكتاب» under it. It never leaves the layout: the open page
/// is an overlay card ([_PhonePage]).
class _InPlaceBook extends StatelessWidget {
  const _InPlaceBook({required this.data, required this.size, required this.onToggle, required this.cover});

  final CourseStaffBookData data;
  final Size size;
  final VoidCallback onToggle;
  final Widget Function(Size size) cover;

  /// A face drawn at the reference size and scaled to the book, as the stage does (the small cover has its own).
  Widget _cover() {
    if (size.width < kSubjectBookSheet.width) return cover(size);
    final ref = size.width < kSubjectBookWide.width ? kSubjectBookWide : size;
    return SizedBox.fromSize(
      size: size,
      child: FittedBox(child: SubjectBookScale(scale: size.width / ref.width, child: cover(ref))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      key: const ValueKey('course_book.closed'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: false,
          label: '${data.spoken}. ${'sb_subj_tap_book_hint'.tr}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: AppWobble(child: _cover()),
          ),
        ),
        const SizedBox(height: AppSpace.xs),
        // the hint is part of the book's button above for a screen reader
        ExcludeSemantics(
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onTap: onToggle,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.auto_stories_rounded, size: AppIconSize.sm, color: c.primary),
                  const SizedBox(width: AppSpace.xs),
                  Flexible(
                    child: Text('cd_book_open'.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(context).copyWith(color: c.primary, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The phone's open page, an overlay card: the folded cover as a strip (title · ✕), then the figures in two columns
/// and the classes done; it scrolls inside when the screen is short.
class _PhonePage extends StatelessWidget {
  const _PhonePage({required this.data, required this.onClose});

  final CourseStaffBookData data;
  final VoidCallback onClose;

  Widget _strip(BuildContext context) {
    final s = subjectColors(context, data.subject);
    final c = context.colors;
    return Semantics(
      button: true,
      expanded: true,
      label: '${appDigits(data.title)}. ${'sb_subj_close_book'.tr}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onClose,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xxs),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [Color.lerp(s.tone.color, c.onHero, .28)!, s.tone.color],
            ),
            // the folded cover's spine: the gold edge at the start
            border: BorderDirectional(start: BorderSide(color: c.kit.accent(AppAccent.sun).color, width: AppSpace.xxs)),
          ),
          child: Row(children: [
            Expanded(
              child: Text(data.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyStrong(context).copyWith(color: s.fg)),
            ),
            if (data.draft) ...[
              const SizedBox(width: AppSpace.xs),
              Flexible(child: Text('a2_bk_st_draft'.tr,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: s.fg, fontWeight: FontWeight.w700))),
            ],
            SizedBox.square(
              dimension: AppTouch.min,
              child: Icon(Icons.close_rounded, size: AppIconSize.md, color: s.fg),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = data.stats.take(6).toList();
    const gap = AppSpace.xs;
    final radius = BorderRadius.circular(AppRadius.tile);
    return Container(
      key: const ValueKey('course_book.open'),
      decoration: BoxDecoration(color: c.kit.warmTone.tint, borderRadius: radius, boxShadow: AppElevation.of(context, 4)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _strip(context),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('cp1_book_figures'.tr,
                      style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                  const SizedBox(height: gap),
                  for (var r = 0; r * 2 < shown.length; r++) ...[
                    if (r > 0) const SizedBox(height: gap),
                    IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (var k = 0; k < 2; k++) ...[
                          if (k > 0) const SizedBox(width: gap),
                          Expanded(
                            child: r * 2 + k < shown.length
                                ? CourseFigureTile(stat: shown[r * 2 + k], index: r * 2 + k)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ]),
                    ),
                  ],
                  if (data.progress != null) ...[
                    const SizedBox(height: AppSpace.md),
                    Row(children: [
                      AppProgressRing(value: data.progress!, size: AppDashSize.ringSm),
                      const SizedBox(width: AppSpace.sm),
                      if (data.progressLabel != null)
                        Expanded(
                          child: Text(appDigits(data.progressLabel!),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                        ),
                    ]),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
