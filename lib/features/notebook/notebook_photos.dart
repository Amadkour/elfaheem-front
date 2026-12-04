// lib/features/notebook/notebook_photos.dart
//
// Video frames pinned on the notebook's pen page (the owner's ask): a frame captured from the lesson lands ON the
// page like a photo pinned to the paper — a white print with a thin margin and a wider strip under it (the video
// time is written there), a drawn push pin on top and a soft shadow under it — and the student moves it, resizes it
// and turns it by hand:
//
//   drag the photo            moves it (a finger, the mouse or the pen)
//   two fingers on it         moves, resizes and turns it at once
//   tap                       selects it: the corner handles appear (resize · turn · view large · take off the page)
//
// Where it is lives in the board's `ph` ([NotePhoto], notebook_board.dart); its picture is the page's image block
// with the same key (the server signs its URL on every read). Two layers of the board stage
// ([WhiteboardStage.pageDecor] / [WhiteboardStage.pageControls]): the print is drawn ON the page under the ink (the
// pen writes on it, Save as PNG takes it), its handles sit over the drawing layer and claim their pointers.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/live/room/whiteboard/board_painter.dart' show BoardPaper;
import 'package:flutter_education_app/features/live/room/whiteboard/board_stage.dart' show BoardPageFrame;
import 'package:flutter_education_app/features/live/room/widgets/live_palette.dart' show LivePalette;
import 'package:flutter_education_app/features/notebook/notebook_board.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_workspace.dart' show notebookStampTime;

/// The print's proportions, in its own width: the margin round the picture, the strip under it, the picture (16:9).
abstract final class NotebookPrint {
  static const double margin = 0.04;
  static const double strip = 0.13;
  static const double picture = 9 / 16;

  /// The pin's head, in the print's width (never smaller than [minPin] px, never larger than [maxPin] px).
  static const double pin = 0.075;
  static const double minPin = AppSpace.md;
  static const double maxPin = AppSpace.xl;

  /// The print's height for a print [w] px wide.
  static double height(double w) => w * (margin + (1 - 2 * margin) * picture + strip);
}

/// A turn this close to straight snaps straight while it is being turned.
const double kNotebookPhotoSnap = 0.04;

/// One print: the picture from [url] (a calm placeholder while it loads or when it is gone), the time [label] on the
/// strip, the pin on top. [width] px wide; plain values (tests and goldens pump it directly).
class NotebookPhotoPrint extends StatelessWidget {
  const NotebookPhotoPrint({super.key, required this.width, this.url, this.label = '', this.lifted = false});

  final double width;
  final String? url;
  final String label;

  /// Being moved: a deeper shadow (the print lifts off the paper).
  final bool lifted;

  /// Goldens: the picture of a URL without the network.
  @visibleForTesting
  static ImageProvider Function(String url)? debugImageOf;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = NotebookPrint.height(width);
    final m = width * NotebookPrint.margin;
    final corner = m / 2; // the sheet's corner: half its margin
    final pin = (width * NotebookPrint.pin).clamp(NotebookPrint.minPin, NotebookPrint.maxPin).toDouble();
    final placeholder = ColoredBox(
      color: c.kit.track,
      child: Center(child: Icon(Icons.image_outlined, color: c.textLight, size: math.min(AppIconSize.xl, width / 5))),
    );
    final u = url;
    final debug = debugImageOf;
    final picture = u == null || u.isEmpty
        ? placeholder
        : debug != null
        ? Image(image: debug(u), fit: BoxFit.cover)
        : Image.network(
            u,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => placeholder,
            loadingBuilder: (_, child, progress) => progress == null ? child : placeholder,
          );
    final fontSize = (width * 0.055).clamp(AppIconSize.xs * 0.6, AppIconSize.md).toDouble();
    return SizedBox(
      width: width,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedContainer(
              duration: AppMotion.of(context).fast,
              curve: AppMotion.curve,
              padding: EdgeInsets.fromLTRB(m, m, m, 0),
              decoration: BoxDecoration(
                color: BoardPaper.white,
                borderRadius: BorderRadius.circular(corner),
                boxShadow: [
                  BoxShadow(
                    color: LivePalette.shade(lifted ? 0.34 : 0.22),
                    blurRadius: lifted ? m * 5 : m * 2.2,
                    offset: Offset(0, lifted ? m * 2.4 : m * 0.9),
                  ),
                  BoxShadow(color: LivePalette.shade(0.10), blurRadius: m / 2, offset: Offset(0, m / 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AspectRatio(aspectRatio: 1 / NotebookPrint.picture, child: ClipRect(child: picture)),
                  Expanded(
                    child: Center(
                      child: label.isEmpty
                          ? const SizedBox.shrink()
                          : Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              textDirection: TextDirection.ltr,
                              style: AppType.meta(context).copyWith(
                                fontSize: fontSize,
                                height: 1,
                                color: LivePalette.shade(0.55),
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // the pin, a little over the top edge
          Positioned(
            top: -pin * 0.45,
            left: (width - pin) / 2,
            width: pin,
            height: pin * 1.25,
            child: CustomPaint(painter: NotebookPinPainter(color: c.kit.live.color)),
          ),
        ],
      ),
    );
  }
}

/// A push pin seen from above: a round head lit from the top start, a darker rim, the short shadow it casts.
class NotebookPinPainter extends CustomPainter {
  const NotebookPinPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    // the shadow it casts on the print (down and to the end)
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(r * 0.35, r * 0.75), width: r * 1.7, height: r * 1.1),
      Paint()
        ..color = LivePalette.shade(0.28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.35),
    );
    final dark = Color.lerp(color, LivePalette.shade(1), 0.35)!;
    final light = Color.lerp(color, BoardPaper.white, 0.45)!;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.95,
          colors: [light, color, dark],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // the shine
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(-r * 0.32, -r * 0.36), width: r * 0.62, height: r * 0.42),
      Paint()..color = BoardPaper.white.withValues(alpha: 0.7),
    );
  }

  @override
  bool shouldRepaint(NotebookPinPainter old) => old.color != color;
}

/// The frame's picture and time, by key (the page's image blocks).
typedef NotebookFrameOf = NoteBlock? Function(String key);

/// The size of [p]'s print in the layer, and its centre.
({Offset center, double w, double h}) notebookPhotoBox(NotePhoto p, BoardPageFrame f) {
  final w = p.width * f.pw;
  return (center: f.toLocal(p.x, p.y), w: w, h: NotebookPrint.height(w));
}

String _labelOf(NoteBlock? b) => b?.at == null ? '' : notebookStampTime(Duration(seconds: b!.at!));

/// The prints of the board's current page, ON the page (under the ink). [moving] lifts the one being moved.
class NotebookPhotosDecor extends StatelessWidget {
  const NotebookPhotosDecor({super.key, required this.frame, required this.photos, required this.frameOf, this.moving});

  final BoardPageFrame frame;
  final List<NotePhoto> photos;
  final NotebookFrameOf frameOf;
  final String? moving;

  @override
  Widget build(BuildContext context) {
    final here = [
      for (final p in photos)
        if (p.page == frame.page && frameOf(p.key) != null) p,
    ];
    if (here.isEmpty || frame.pw <= 0) return const SizedBox.shrink();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final p in here)
          _placed(
            p,
            frame,
            NotebookPhotoPrint(
              key: ValueKey('nb.photo.${p.id}'),
              width: notebookPhotoBox(p, frame).w,
              url: frameOf(p.key)?.imageUrl,
              label: _labelOf(frameOf(p.key)),
              lifted: p.id == moving,
            ),
          ),
      ],
    );
  }
}

/// [child] the size of [p]'s print (inflated by [pad] each side), centred on it and turned with it.
Widget _placed(NotePhoto p, BoardPageFrame f, Widget child, {double pad = 0}) {
  final b = notebookPhotoBox(p, f);
  return Positioned(
    left: b.center.dx - b.w / 2 - pad,
    top: b.center.dy - b.h / 2 - pad,
    width: b.w + pad * 2,
    height: b.h + pad * 2,
    child: Transform.rotate(angle: p.turn, child: child),
  );
}

/// The prints' handles over the drawing layer: what a pointer does on a print ([NotebookPhotosDecor] draws it).
class NotebookPhotosControls extends StatefulWidget {
  const NotebookPhotosControls({
    super.key,
    required this.frame,
    required this.photos,
    required this.frameOf,
    required this.selected,
    required this.onSelect,
    required this.onChange,
    required this.onRemove,
    this.onView,
  });

  final BoardPageFrame frame;
  final List<NotePhoto> photos;
  final NotebookFrameOf frameOf;
  final String? selected;
  final ValueChanged<String?> onSelect;

  /// While a print moves ([done] false) and once it is let go ([done] true: the page saves).
  final void Function(NotePhoto photo, {required bool done}) onChange;
  final ValueChanged<NotePhoto> onRemove;
  final ValueChanged<NotePhoto>? onView;

  @override
  State<NotebookPhotosControls> createState() => _NotebookPhotosControlsState();
}

class _NotebookPhotosControlsState extends State<NotebookPhotosControls> {
  /// The print as the gesture began, and where it began in the layer.
  NotePhoto? _start;
  Offset _from = Offset.zero;

  static const double _pad = AppTouch.min / 2;

  Offset _local(Offset global) {
    final box = context.findRenderObject();
    return box is RenderBox ? box.globalToLocal(global) : global;
  }

  NotePhoto _moved(NotePhoto s, Offset by, {double scale = 1, double turn = 0}) {
    final f = widget.frame;
    var r = s.turn + turn;
    if (turn != 0 && (r % (2 * math.pi)).abs() < kNotebookPhotoSnap) r = 0;
    return s.copyWith(
      x: s.x + (f.pw <= 0 ? 0 : by.dx / f.pw),
      y: s.y + (f.ph <= 0 ? 0 : by.dy / f.ph),
      width: s.width * scale,
      turn: r,
    );
  }

  void _begin(NotePhoto p, Offset global) {
    _start = p;
    _from = _local(global);
  }

  void _end(NotePhoto p) {
    final s = _start;
    _start = null;
    if (s == null) return;
    widget.onChange(p, done: true);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.frame;
    final here = [
      for (final p in widget.photos)
        if (p.page == f.page && widget.frameOf(p.key) != null) p,
    ];
    if (here.isEmpty || f.pw <= 0) return const SizedBox.shrink();
    // the selected print last: its handles over the others
    here.sort((a, b) => (a.id == widget.selected ? 1 : 0) - (b.id == widget.selected ? 1 : 0));
    return Stack(
      clipBehavior: Clip.none,
      children: [for (final p in here) _placed(p, f, _photo(context, p), pad: _pad)],
    );
  }

  Widget _photo(BuildContext context, NotePhoto p) {
    final selected = p.id == widget.selected;
    final area = AppAreaScope.of(context).tone;
    final label = 'nb_frame_alt'.tr.replaceAll('{time}', _labelOf(widget.frameOf(p.key)));
    NotePhoto now() => widget.photos.firstWhere((x) => x.id == p.id, orElse: () => p);
    final body = Listener(
      onPointerDown: (e) => widget.frame.claim(e.pointer),
      child: MouseRegion(
        cursor: SystemMouseCursors.move,
        child: GestureDetector(
          key: ValueKey('nb.photo.body.${p.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onSelect(selected ? null : p.id),
          onScaleStart: (d) {
            _begin(now(), d.focalPoint);
            if (!selected) widget.onSelect(p.id);
          },
          onScaleUpdate: (d) {
            final s = _start;
            if (s == null) return;
            widget.onChange(_moved(s, _local(d.focalPoint) - _from, scale: d.scale, turn: d.rotation), done: false);
          },
          onScaleEnd: (_) => _end(now()),
          child: const SizedBox.expand(),
        ),
      ),
    );
    final edge = selected
        ? IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.chip),
                border: Border.all(color: area.color, width: AppBorder.strong),
              ),
            ),
          )
        : null;
    return TapRegion(
      groupId: this,
      onTapOutside: selected ? (_) => widget.onSelect(null) : null,
      child: Semantics(
        container: true,
        image: true,
        selected: selected,
        label: label,
        onTap: () => widget.onSelect(selected ? null : p.id),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(left: _pad, top: _pad, right: _pad, bottom: _pad, child: body),
            if (edge != null) Positioned.fill(left: _pad, top: _pad, right: _pad, bottom: _pad, child: edge),
            if (selected) ...[
              // take it off the page (it goes back to the strip above the page)
              PositionedDirectional(
                top: 0,
                start: 0,
                child: _Handle(
                  key: ValueKey('nb.photo.remove.${p.id}'),
                  icon: Icons.close_rounded,
                  tooltip: 'nb_photo_remove'.tr,
                  claim: widget.frame.claim,
                  onTap: () => widget.onRemove(now()),
                ),
              ),
              // turn it
              PositionedDirectional(
                top: 0,
                end: 0,
                child: _Handle(
                  key: ValueKey('nb.photo.turn.${p.id}'),
                  icon: Icons.rotate_right_rounded,
                  tooltip: 'nb_photo_turn'.tr,
                  cursor: SystemMouseCursors.grab,
                  claim: widget.frame.claim,
                  onStart: (g) => _begin(now(), g),
                  onMove: (g) {
                    final s = _start;
                    if (s == null) return;
                    final c = notebookPhotoBox(s, widget.frame).center;
                    final a0 = (_from - c).direction, a1 = (_local(g) - c).direction;
                    widget.onChange(_moved(s, Offset.zero, turn: a1 - a0), done: false);
                  },
                  onEnd: () => _end(now()),
                ),
              ),
              // larger / smaller
              PositionedDirectional(
                bottom: 0,
                end: 0,
                child: _Handle(
                  key: ValueKey('nb.photo.size.${p.id}'),
                  icon: Icons.open_in_full_rounded,
                  tooltip: 'nb_photo_size'.tr,
                  cursor: SystemMouseCursors.resizeUpLeftDownRight,
                  claim: widget.frame.claim,
                  onStart: (g) => _begin(now(), g),
                  onMove: (g) {
                    final s = _start;
                    if (s == null) return;
                    final c = notebookPhotoBox(s, widget.frame).center;
                    final d0 = (_from - c).distance;
                    if (d0 < 1) return;
                    widget.onChange(_moved(s, Offset.zero, scale: (_local(g) - c).distance / d0), done: false);
                  },
                  onEnd: () => _end(now()),
                ),
              ),
              if (widget.onView != null)
                PositionedDirectional(
                  bottom: 0,
                  start: 0,
                  child: _Handle(
                    key: ValueKey('nb.photo.view.${p.id}'),
                    icon: Icons.zoom_in_rounded,
                    tooltip: 'nb_frame_view'.tr,
                    claim: widget.frame.claim,
                    onTap: () => widget.onView!(now()),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A round handle on a selected print's corner: a tap ([onTap]) or a drag ([onStart] / [onMove] / [onEnd], global
/// positions). A 48 px target round a small disc.
class _Handle extends StatelessWidget {
  const _Handle({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.claim,
    this.onTap,
    this.onStart,
    this.onMove,
    this.onEnd,
    this.cursor = SystemMouseCursors.click,
  });

  final IconData icon;
  final String tooltip;
  final void Function(int pointer) claim;
  final VoidCallback? onTap;
  final ValueChanged<Offset>? onStart, onMove;
  final VoidCallback? onEnd;
  final MouseCursor cursor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context).tone;
    final drag = onMove != null;
    return Semantics(
      button: true,
      label: tooltip,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        child: Listener(
          onPointerDown: (e) => claim(e.pointer),
          child: MouseRegion(
            cursor: cursor,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              onPanStart: drag ? (d) => onStart?.call(d.globalPosition) : null,
              onPanUpdate: drag ? (d) => onMove!(d.globalPosition) : null,
              onPanEnd: drag ? (_) => onEnd?.call() : null,
              onPanCancel: drag ? () => onEnd?.call() : null,
              child: SizedBox.square(
                dimension: AppTouch.min,
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: area.color, width: AppBorder.strong),
                      boxShadow: AppShadow.card(context),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.xxs),
                      child: Icon(icon, size: AppIconSize.xs, color: area.color),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
