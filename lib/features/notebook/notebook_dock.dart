// lib/features/notebook/notebook_dock.dart
//
// The course page's notebook (دفتر المادة) as a panel the student keeps beside the page while it is studied:
//
//   wide window   a panel on the end side, full height, no scrim (the page stays usable). Its start edge is a grip:
//                 drag it to make the panel wider or narrower (remembered on this device; a double tap puts it back),
//                 or use the screen reader's increase / decrease on it.
//   phone         a tall sheet from the bottom over a scrim (a tap on the scrim shrinks it, nothing is lost).
//   shrunk        on both, "–" in the header shrinks the notebook into a small floating card in a bottom corner. The
//                 card is dragged anywhere and snaps to the nearest side (kept on screen, remembered); a tap or ⤢
//                 opens the panel again just as it was (the panel stays alive while it is a card), × closes it.
//
// The header is the title, a labelled "Full screen" (the icon alone on a narrow panel) with Ctrl+Shift+F, shrink and
// close. Full screen saves what is being written, opens the notebook on its own page over this one, and reads the
// pages again on the way back.
//
// [NotebookDockHost] sits around the course page (course_detail_screen.dart) so the panel belongs to that page:
// another page pushed on top covers it, leaving the course closes it.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppFlipIn;
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_panel.dart' show kSubjectPanelNarrow;
import 'package:flutter_education_app/features/notebook/notebook_api.dart';
import 'package:flutter_education_app/features/notebook/notebook_panel.dart';
import 'package:flutter_education_app/features/notebook/notebook_workspace.dart';

/// The narrowest and the default width of the side panel.
const double kNotebookDockMinWidth = 360;
const double kNotebookDockDefaultWidth = kSubjectPanelNarrow;

/// The widest the side panel gets, as a share of the window.
const double kNotebookDockMaxShare = 0.75;

/// The floating card's width at most, and its height.
const double kNotebookCardWidth = 280;
const double kNotebookCardHeight = AppTouch.primary + AppSpace.md;

/// From this panel width the header's Full screen keeps its words (a 390 phone included).
const double kNotebookDockLabelWidth = 380;

/// How much of a phone's height the sheet takes.
const double kNotebookDockPhoneHeight = 0.92;

/// Where the width and the card's place are remembered.
const String kNotebookDockWidthPref = 'nb.dock.width';
const String kNotebookDockCardPref = 'nb.dock.card';

/// What a dock shows: the course's notebook.
class NotebookDockSpec {
  const NotebookDockSpec({
    required this.courseId,
    this.subjectId,
    this.lessonId,
    required this.subjectTitle,
    this.api,
  });

  final int courseId;
  final int? subjectId, lessonId;
  final String subjectTitle;
  final NotebookApi? api;
}

/// Around a page that opens the notebook as a dock: the page, and the dock over it while one is open.
class NotebookDockHost extends StatefulWidget {
  const NotebookDockHost({super.key, required this.child});

  final Widget child;

  static NotebookDockHostState? maybeOf(BuildContext context) => context.findAncestorStateOfType<NotebookDockHostState>();

  @override
  State<NotebookDockHost> createState() => NotebookDockHostState();
}

class NotebookDockHostState extends State<NotebookDockHost> {
  NotebookDockSpec? _spec;
  int _opened = 0;

  /// The dock of [spec]; the same course again just brings it back (open, not a card).
  void open(NotebookDockSpec spec) => setState(() {
    if (_spec?.courseId != spec.courseId) _opened++;
    _spec = spec;
    _expandToken++;
  });

  void close() => setState(() => _spec = null);

  /// A new open of the same course expands a shrunk dock.
  int _expandToken = 0;

  bool get isOpen => _spec != null;

  @override
  Widget build(BuildContext context) {
    final spec = _spec;
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        if (spec != null)
          Positioned.fill(
            child: NotebookDock(
              key: ValueKey('nb.dock.$_opened'),
              spec: spec,
              expandToken: _expandToken,
              onClose: close,
            ),
          ),
      ],
    );
  }
}

/// The dock itself: the panel (side / bottom) and, shrunk, the floating card. Fills its parent (a Stack layer); only
/// what it draws takes pointers.
class NotebookDock extends StatefulWidget {
  const NotebookDock({
    super.key,
    required this.spec,
    required this.onClose,
    this.expandToken = 0,
    this.initiallyMinimized = false,
    this.panel,
  });

  final NotebookDockSpec spec;
  final VoidCallback onClose;
  final int expandToken;
  final bool initiallyMinimized;

  /// Tests and goldens: the body instead of the notebook panel.
  final Widget? panel;

  @override
  State<NotebookDock> createState() => _NotebookDockState();
}

class _NotebookDockState extends State<NotebookDock> {
  final _link = NotebookPanelLink();
  late bool _min = widget.initiallyMinimized;
  double? _width;

  /// The card's place as a share of the free room (0..1 across, 0..1 down); null: the bottom end corner.
  Offset? _card;
  Offset? _drag;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  @override
  void didUpdateWidget(NotebookDock old) {
    super.didUpdateWidget(old);
    if (old.expandToken != widget.expandToken && _min) setState(() => _min = false);
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final w = prefs.getDouble(kNotebookDockWidthPref);
      final card = prefs.getStringList(kNotebookDockCardPref);
      if (!mounted) return;
      setState(() {
        _width ??= w;
        if (card != null && card.length == 2) {
          final x = double.tryParse(card[0]), y = double.tryParse(card[1]);
          if (x != null && y != null) _card ??= Offset(x.clamp(0.0, 1.0).toDouble(), y.clamp(0.0, 1.0).toDouble());
        }
      });
    } catch (_) {
      // nothing remembered: the defaults
    }
  }

  Future<void> _remember() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final w = _width;
      if (w != null) await prefs.setDouble(kNotebookDockWidthPref, w);
      final c = _card;
      if (c != null) await prefs.setStringList(kNotebookDockCardPref, ['${c.dx}', '${c.dy}']);
    } catch (_) {}
  }

  // ── actions ───────────────────────────────────────────────────────────────

  void _shrink() => setState(() => _min = true);
  void _expand() => setState(() => _min = false);

  Future<void> _close() async {
    if (_leaving) return;
    _leaving = true;
    try {
      // what is being written is saved first (a failed save keeps the notebook open: the student sees why)
      if (!await _link.prepareLeave()) return;
      widget.onClose();
    } finally {
      _leaving = false;
    }
  }

  Future<void> _fullScreen() async {
    if (_leaving) return;
    _leaving = true;
    try {
      if (!await _link.prepareLeave()) return;
      if (!mounted) return;
      final s = widget.spec;
      await openNotebookFullScreen(
        context,
        courseId: s.courseId,
        subjectId: s.subjectId,
        subjectTitle: s.subjectTitle,
        api: s.api,
      );
      _link.reload();
    } finally {
      _leaving = false;
    }
  }

  // ── geometry ──────────────────────────────────────────────────────────────

  static double _maxWidth(double w) => math.max(kNotebookDockMinWidth, w * kNotebookDockMaxShare);

  double _panelWidth(double w) {
    final want = _width ?? kNotebookDockDefaultWidth;
    return want.clamp(math.min(kNotebookDockMinWidth, w), math.min(_maxWidth(w), w)).toDouble();
  }

  void _resizeBy(double dx, double screenW, bool rtl) {
    // the grip is on the panel's start edge: towards the page (start) widens it
    final grow = rtl ? dx : -dx;
    setState(() => _width = (_panelWidth(screenW) + grow).clamp(kNotebookDockMinWidth, _maxWidth(screenW)).toDouble());
  }

  ({Rect room, Size card}) _cardRoom(Size size, EdgeInsets pad) {
    final w = math.min(kNotebookCardWidth, size.width - AppSpace.md * 2);
    final room = Rect.fromLTRB(
      pad.left + AppSpace.md,
      pad.top + AppSpace.md,
      size.width - pad.right - AppSpace.md - w,
      size.height - pad.bottom - AppSpace.md - kNotebookCardHeight,
    );
    return (room: room, card: Size(w, kNotebookCardHeight));
  }

  Offset _cardAt(Rect room, bool rtl) {
    final f = _card ?? Offset(rtl ? 0 : 1, 1);
    return Offset(room.left + f.dx * math.max(0, room.width), room.top + f.dy * math.max(0, room.height));
  }

  /// Let go: the nearest side, kept on screen.
  void _snap(Rect room) {
    final at = _drag;
    if (at == null) return;
    final fx = room.width <= 0 ? 0.0 : ((at.dx - room.left) / room.width).clamp(0.0, 1.0);
    final fy = room.height <= 0 ? 1.0 : ((at.dy - room.top) / room.height).clamp(0.0, 1.0);
    // near the top or the bottom: the corner itself
    final y = fy < 0.12 ? 0.0 : (fy > 0.88 ? 1.0 : fy);
    setState(() {
      _card = Offset(fx < 0.5 ? 0 : 1, y.toDouble());
      _drag = null;
    });
    unawaited(_remember());
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final motion = AppMotion.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final phone = size.width < Breakpoints.mobile;
        final pad = MediaQuery.paddingOf(context);
        final title = 'sb_nb_title'.tr.replaceAll('{subject}', widget.spec.subjectTitle);
        final panelW = phone ? size.width : _panelWidth(size.width);
        final body = widget.panel ??
            NotebookPanel(
              courseId: widget.spec.courseId,
              subjectId: widget.spec.subjectId,
              lessonId: widget.spec.lessonId,
              subjectTitle: widget.spec.subjectTitle,
              api: widget.spec.api,
              link: _link,
              onFullScreen: _fullScreen,
            );
        final panel = NotebookDockPanel(
          title: title,
          phone: phone,
          width: panelW,
          onFullScreen: _fullScreen,
          onShrink: _shrink,
          onClose: _close,
          child: body,
        );
        final (:room, :card) = _cardRoom(size, pad);
        final cardAt = _drag ?? _cardAt(room, rtl);
        return NotebookFullScreenKeys(
          onToggle: _min ? null : _fullScreen,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (phone)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: _min,
                    child: AnimatedOpacity(
                      opacity: _min ? 0 : 1,
                      duration: motion.base,
                      child: GestureDetector(
                        key: const ValueKey('nb.dock.scrim'),
                        behavior: HitTestBehavior.opaque,
                        onTap: _shrink,
                        child: ColoredBox(color: appScrimColor(context)),
                      ),
                    ),
                  ),
                ),
              // the panel stays alive while it is a card: what is open, written or scrolled is kept
              if (phone)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: size.height * kNotebookDockPhoneHeight,
                  child: _hideable(motion, panel, from: const Offset(0, 0.12)),
                )
              else
                PositionedDirectional(
                  top: 0,
                  bottom: 0,
                  end: 0,
                  width: panelW,
                  child: _hideable(motion, panel, from: Offset(rtl ? -0.12 : 0.12, 0)),
                ),
              if (!phone && !_min)
                PositionedDirectional(
                  top: 0,
                  bottom: 0,
                  end: panelW - AppTouch.min / 2,
                  width: AppTouch.min,
                  child: NotebookDockGrip(
                    onDrag: (dx) => _resizeBy(dx, size.width, rtl),
                    onDone: () => unawaited(_remember()),
                    onReset: () {
                      setState(() => _width = kNotebookDockDefaultWidth);
                      unawaited(_remember());
                    },
                    onStep: (wider) => _resizeBy((rtl ? 1 : -1) * (wider ? AppSpace.xxl : -AppSpace.xxl), size.width, rtl),
                  ),
                ),
              if (_min)
                AnimatedPositioned(
                  duration: _drag != null ? Duration.zero : motion.base,
                  curve: AppMotion.curve,
                  left: cardAt.dx,
                  top: cardAt.dy,
                  width: card.width,
                  height: card.height,
                  child: GestureDetector(
                    dragStartBehavior: DragStartBehavior.down,
                    onPanStart: (_) => setState(() => _drag = cardAt),
                    onPanUpdate: (d) => setState(() {
                      final at = (_drag ?? cardAt) + d.delta;
                      _drag = Offset(
                        at.dx.clamp(math.min(room.left, room.right), math.max(room.left, room.right)).toDouble(),
                        at.dy.clamp(math.min(room.top, room.bottom), math.max(room.top, room.bottom)).toDouble(),
                      );
                    }),
                    onPanEnd: (_) => _snap(room),
                    onPanCancel: () => _snap(room),
                    child: AppFlipIn(
                      group: 'notebook.card',
                      child: NotebookDockCard(
                        title: title,
                        dragging: _drag != null,
                        onExpand: _expand,
                        onClose: _close,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _hideable(AppMotion motion, Widget panel, {required Offset from}) => IgnorePointer(
    ignoring: _min,
    child: ExcludeSemantics(
      excluding: _min,
      child: AnimatedSlide(
        offset: _min ? from : Offset.zero,
        duration: motion.base,
        curve: AppMotion.curve,
        child: AnimatedOpacity(opacity: _min ? 0 : 1, duration: motion.base, child: panel),
      ),
    ),
  );
}

/// The panel's frame: the header (title · Full screen · shrink · close), a hairline, the notebook. Plain values:
/// tests and goldens pump it directly.
class NotebookDockPanel extends StatelessWidget {
  const NotebookDockPanel({
    super.key,
    required this.title,
    required this.child,
    required this.onFullScreen,
    required this.onShrink,
    required this.onClose,
    this.phone = false,
    this.width = kNotebookDockDefaultWidth,
  });

  final String title;
  final Widget child;
  final VoidCallback? onFullScreen, onShrink, onClose;
  final bool phone;

  /// The panel's width (the full-screen button keeps its words from [kNotebookDockLabelWidth]).
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = phone
        ? const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))
        : const BorderRadiusDirectional.horizontal(start: Radius.circular(AppRadius.sheet)).resolve(Directionality.of(context));
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: AppShadow.raised(context)),
      child: Material(
        color: c.background,
        clipBehavior: Clip.antiAlias,
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (phone)
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: AppSpace.xs),
                  width: AppSpace.xxl,
                  height: AppSpace.xxs,
                  decoration: BoxDecoration(color: c.kit.line, borderRadius: BorderRadius.circular(AppRadius.pill)),
                ),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.lg, AppSpace.sm, AppSpace.xs, AppSpace.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context)),
                    ),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  NotebookFullScreenButton(onPressed: onFullScreen, compact: width < kNotebookDockLabelWidth),
                  AppIconButton(
                    key: const ValueKey('nb.dock.shrink'),
                    icon: Icons.minimize_rounded,
                    tooltip: 'nb_dock_shrink'.tr,
                    onPressed: onShrink,
                  ),
                  AppIconButton(
                    key: const ValueKey('nb.dock.close'),
                    icon: Icons.close_rounded,
                    tooltip: 'nb_ws_close'.tr,
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
            Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.kit.line),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// The side panel's resize grip: a pill on the panel's edge; drag it, double tap to reset, or step it with the
/// screen reader. Plain callbacks ([onDrag] gets the pointer's sideways move in px).
class NotebookDockGrip extends StatefulWidget {
  const NotebookDockGrip({super.key, required this.onDrag, required this.onDone, required this.onReset, required this.onStep});

  final ValueChanged<double> onDrag;
  final VoidCallback onDone, onReset;
  final ValueChanged<bool> onStep;

  @override
  State<NotebookDockGrip> createState() => _NotebookDockGripState();
}

class _NotebookDockGripState extends State<NotebookDockGrip> {
  bool _hot = false, _held = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context).tone;
    final on = _hot || _held;
    return Semantics(
      key: const ValueKey('nb.dock.grip'),
      label: 'nb_dock_resize'.tr,
      onIncrease: () => widget.onStep(true),
      onDecrease: () => widget.onStep(false),
      child: Tooltip(
        message: 'nb_dock_resize'.tr,
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          onEnter: (_) => setState(() => _hot = true),
          onExit: (_) => setState(() => _hot = false),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            // the edge follows the finger from where it came down
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (_) => setState(() => _held = true),
            onHorizontalDragUpdate: (d) => widget.onDrag(d.delta.dx),
            onHorizontalDragEnd: (_) {
              setState(() => _held = false);
              widget.onDone();
            },
            onHorizontalDragCancel: () => setState(() => _held = false),
            onDoubleTap: widget.onReset,
            child: Center(
              child: AnimatedContainer(
                duration: AppMotion.of(context).fast,
                width: on ? AppSpace.xs + AppSpace.xxs : AppSpace.xs,
                height: on ? AppSpace.xxxl + AppSpace.md : AppSpace.xxxl,
                decoration: BoxDecoration(
                  color: on ? area.color : c.cardBg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: on ? area.color : c.controlEdge, width: AppBorder.strong),
                  boxShadow: AppShadow.card(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The shrunk notebook: a small card with the notebook's mark and title, "open again" and close. The whole card is
/// the drag handle (the dock moves it); a tap opens the panel again.
class NotebookDockCard extends StatelessWidget {
  const NotebookDockCard({super.key, required this.title, required this.onExpand, required this.onClose, this.dragging = false});

  final String title;
  final VoidCallback onExpand, onClose;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context).tone;
    return AnimatedScale(
      scale: dragging ? 1.04 : 1,
      duration: AppMotion.of(context).fast,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.cardWide),
          boxShadow: dragging ? AppShadow.raised(context) : AppShadow.card(context),
        ),
        child: Material(
          key: const ValueKey('nb.dock.card'),
          color: c.cardBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.cardWide),
            side: BorderSide(color: c.kit.line, width: AppBorder.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onExpand,
            child: Semantics(
              container: true,
              label: '${'nb_dock_card'.tr}: $title',
              hint: 'nb_dock_drag'.tr,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
                child: Row(
                  children: [
                    Container(
                      width: AppTouch.min - AppSpace.xs,
                      height: AppTouch.min - AppSpace.xs,
                      decoration: BoxDecoration(color: area.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                      child: Icon(Icons.auto_stories_rounded, color: area.color, size: AppIconSize.md),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.tileTitle(context).copyWith(color: c.textDark),
                          ),
                          Text(
                            'nb_dock_drag'.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.meta(context).copyWith(color: c.textLight),
                          ),
                        ],
                      ),
                    ),
                    AppIconButton(
                      key: const ValueKey('nb.dock.expand'),
                      icon: Icons.open_in_full_rounded,
                      tooltip: 'nb_dock_expand'.tr,
                      onPressed: onExpand,
                    ),
                    AppIconButton(
                      key: const ValueKey('nb.dock.card.close'),
                      icon: Icons.close_rounded,
                      tooltip: 'nb_ws_close'.tr,
                      onPressed: onClose,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the course's notebook: as a dock when the page has a [NotebookDockHost], else as the subject panel.
bool openNotebookDock(BuildContext context, NotebookDockSpec spec) {
  final host = NotebookDockHost.maybeOf(context);
  if (host == null) return false;
  host.open(spec);
  return true;
}
