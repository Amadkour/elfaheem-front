// lib/features/notebook/notebook_paper.dart
//
// The look of the دفتر: a ruled sheet with the margin line on the reading-start edge (SubjectProfile `pv-nb`), the
// pages drawn on it (caption, headings in the editorial face, paragraphs, bullets, highlighted lines, equations,
// the sticky note that slaps on, M4), captured video frames (D-1961) and the ink of a page. Plain values only: tests
// pump these directly.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/notebook/notebook_models.dart';
import 'package:flutter_education_app/features/notebook/notebook_workspace.dart'
    show NotebookStampChip, NotebookSeekScope, notebookStampOf, notebookStampTime;

/// The ruled lines' pitch: one line of the sheet.
const double kNotebookLine = AppSpace.xl;

/// How far the margin line sits from the reading-start edge.
const double kNotebookMargin = AppSpace.xl + AppSpace.xs;

/// The paper's colours, from the theme's roles: a warm tint of the card, the kit's hairline for the rules, the live
/// colour (softened) for the margin.
class NotebookPaperColors {
  const NotebookPaperColors({required this.paper, required this.edge, required this.rule, required this.margin});

  final Color paper, edge, rule, margin;

  static NotebookPaperColors of(BuildContext context) {
    final c = context.colors;
    final warm = c.kit.warmTone;
    return NotebookPaperColors(
      paper: Color.lerp(c.cardBg, warm.tint, c.isDark ? 0.18 : 0.45)!,
      edge: Color.lerp(warm.tint, warm.color, 0.25)!,
      rule: c.kit.line,
      margin: c.kit.live.color.withValues(alpha: 0.55),
    );
  }
}

/// The ruled sheet around [child]. [lines] draws the rules (off for a loading bone).
class NotebookPaper extends StatelessWidget {
  const NotebookPaper({super.key, required this.child, this.lines = true});

  final Widget child;
  final bool lines;

  @override
  Widget build(BuildContext context) {
    final p = NotebookPaperColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.paper,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: p.edge, width: AppBorder.hairline),
        boxShadow: AppShadow.card(context),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: CustomPaint(
          painter: lines ? _RulesPainter(rule: p.rule, margin: p.margin, rtl: rtl) : null,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              kNotebookMargin + AppSpace.md,
              AppSpace.lg,
              AppSpace.lg,
              AppSpace.lg,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _RulesPainter extends CustomPainter {
  _RulesPainter({required this.rule, required this.margin, required this.rtl});

  final Color rule, margin;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Paint()
      ..color = rule
      ..strokeWidth = AppBorder.hairline;
    for (var y = kNotebookLine + AppSpace.xs; y < size.height; y += kNotebookLine) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), r);
    }
    final x = rtl ? size.width - kNotebookMargin : kNotebookMargin;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = margin
        ..strokeWidth = AppBorder.strong,
    );
  }

  @override
  bool shouldRepaint(_RulesPainter old) => old.rule != rule || old.margin != margin || old.rtl != rtl;
}

/// A colour of a stroke (`#RRGGBB`) on the canvas; an unreadable value draws in [fallback].
Color notebookInkColor(String hex, Color fallback) {
  final h = hex.startsWith('#') ? hex.substring(1) : hex;
  final v = int.tryParse(h, radix: 16);
  if (v == null || h.length != 6) return fallback;
  return Color(v).withAlpha(255);
}

/// A theme colour as the server's `#RRGGBB`.
String notebookHex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Text line height that sits a body line on the sheet's rules.
double _ruled(double fontSize) => kNotebookLine / fontSize;

/// One page on the sheet: its caption, then its blocks, then its ink. [onLongPress] opens the page's actions.
class NotebookPageView extends StatelessWidget {
  const NotebookPageView({super.key, required this.page, required this.caption, this.onTap, this.onLongPress, this.index = 0});

  final NotePage page;
  final String caption;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sticky = page.blocks.where((b) => b.kind == NoteBlockKind.sticky).toList();
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta(context).copyWith(color: c.textLight, height: _ruled(AppType.meta(context).fontSize ?? 12)),
        ),
        for (final b in page.blocks)
          if (b.kind != NoteBlockKind.sticky && b.text.trim().isNotEmpty) NotebookBlockView(block: b),
        if (page.ink != null && !page.ink!.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: NotebookInkView(ink: page.ink!),
          ),
        if (page.isEmpty && (page.preview ?? '').isNotEmpty)
          Text(page.preview!, style: AppType.body(context).copyWith(height: _ruled(AppType.body(context).fontSize ?? 14))),
        for (final s in sticky)
          if (s.text.trim().isNotEmpty) NotebookSticky(text: s.text),
      ],
    );
    if (onTap == null && onLongPress == null) return body;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        child: body,
      ),
    );
  }
}

/// One typed block drawn on the sheet.
class NotebookBlockView extends StatelessWidget {
  const NotebookBlockView({super.key, required this.block});

  final NoteBlock block;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (block.isImage) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: AspectRatio(aspectRatio: 16 / 9, child: NotebookFrameImage(block: block)),
      );
    }
    // "⏱ 12:34 …" written beside a video: the time as a chip (it seeks when the video is there), then the line
    final stamp = switch (block.kind) {
      NoteBlockKind.paragraph || NoteBlockKind.bullet || NoteBlockKind.highlight => notebookStampOf(block.text),
      _ => null,
    };
    if (stamp != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.hair),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NotebookStampChip(at: stamp.at, label: stamp.label),
            if (stamp.rest.isNotEmpty) ...[
              const SizedBox(width: AppSpace.xs),
              Expanded(child: NotebookBlockView(block: NoteBlock(block.kind, stamp.rest))),
            ],
          ],
        ),
      );
    }
    final body = AppType.body(context).copyWith(color: c.textDark);
    final line = _ruled(body.fontSize ?? 14);
    switch (block.kind) {
      case NoteBlockKind.heading:
        final h = AppType.pageTitle(context).copyWith(color: c.kit.hot);
        return Text(block.text, style: h.copyWith(height: kNotebookLine * 1.25 / (h.fontSize ?? 24)));
      case NoteBlockKind.bullet:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('•', style: body.copyWith(height: line, color: c.kit.hot)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: _superText(block.text, body.copyWith(height: line))),
          ],
        );
      case NoteBlockKind.highlight:
        return _superText(
          block.text,
          body.copyWith(height: line, background: Paint()..color = c.kit.accent(AppAccent.sun).color.withValues(alpha: 0.55)),
        );
      case NoteBlockKind.equation:
        return _superText(
          block.text,
          AppType.bodyStrong(context).copyWith(color: c.textDark, height: line),
          textDirection: AppConfig.lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
      case NoteBlockKind.sticky:
        return NotebookSticky(text: block.text);
      case NoteBlockKind.paragraph:
      case NoteBlockKind.image:
        return _superText(block.text, body.copyWith(height: line));
    }
  }
}

/// A time stamp line ("⏱ 12:34 …") as a compact row for the pen page's rail, else null.
Widget? notebookStampLine(NoteBlock block) {
  if (block.isImage) return null;
  final stamp = notebookStampOf(block.text);
  if (stamp == null) return null;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      NotebookStampChip(at: stamp.at, label: stamp.label),
      if (stamp.rest.isNotEmpty) ...[
        const SizedBox(width: AppSpace.xs),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Builder(
            builder: (context) => Text(
              stamp.rest,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(color: context.colors.textDark),
            ),
          ),
        ),
      ],
    ],
  );
}

/// A captured video frame (D-1961): the picture from its signed URL, the video time on a corner; a tap shows it
/// large (and, beside the video, a tap on the time seeks it). A missing or expired picture draws a calm placeholder.
class NotebookFrameImage extends StatelessWidget {
  const NotebookFrameImage({super.key, required this.block, this.compact = false, this.onPin});

  final NoteBlock block;
  final bool compact;

  /// Offered in the large view: "Pin it on the page" (the pen page's rail).
  final VoidCallback? onPin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final url = block.imageUrl;
    final at = block.at == null ? null : Duration(seconds: block.at!);
    final label = at == null ? '' : notebookStampTime(at);
    final placeholder = ColoredBox(
      color: c.kit.track,
      child: Center(child: Icon(Icons.image_outlined, color: c.textLight, size: compact ? AppIconSize.md : AppIconSize.xl)),
    );
    final picture = url == null || url.isEmpty
        ? placeholder
        : Image.network(
            url,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => placeholder,
            loadingBuilder: (_, child, progress) => progress == null ? child : placeholder,
          );
    return Semantics(
      image: true,
      button: true,
      label: 'nb_frame_alt'.tr.replaceAll('{time}', label),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(compact ? AppRadius.chip : AppRadius.tile),
        child: Material(
          color: c.kit.track,
          child: InkWell(
            onTap: () => showNotebookFrame(context, block, onPin: onPin),
            child: Stack(
              fit: StackFit.expand,
              children: [
                picture,
                if (label.isNotEmpty && !compact)
                  PositionedDirectional(
                    start: AppSpace.xs,
                    bottom: AppSpace.xs,
                    child: NotebookStampChip(at: at!, label: label),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The large frame's height while its picture is missing.
const double kNotebookFrameMinHeight = AppSpace.xl * 4;

/// The frame large, over everything (pinch to zoom); its time seeks the video when one is beside.
Future<void> showNotebookFrame(BuildContext context, NoteBlock block, {VoidCallback? onPin}) {
  final seek = NotebookSeekScope.maybeOf(context)?.seek;
  final at = block.at == null ? null : Duration(seconds: block.at!);
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(AppSpace.md),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: InteractiveViewer(
              maxScale: 5,
              child: (block.imageUrl ?? '').isEmpty
                  ? const SizedBox(height: kNotebookFrameMinHeight, child: Center(child: Icon(Icons.image_outlined)))
                  : Image.network(block.imageUrl!, fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox(height: kNotebookFrameMinHeight)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            // a phone: the time on its own line, the buttons under it
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: [
                if (at != null)
                  NotebookSeekScope(
                    seek: (d) {
                      Navigator.of(ctx).pop();
                      seek?.call(d);
                    },
                    child: NotebookStampChip(at: at, label: notebookStampTime(at)),
                  ),
                Wrap(
                  spacing: AppSpace.xs,
                  runSpacing: AppSpace.xs,
                  children: [
                    if (onPin != null)
                      AppButton.tonal(
                        key: const ValueKey('nb.frame.pin'),
                        label: 'nb_photo_pin'.tr,
                        icon: Icons.push_pin_outlined,
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          onPin();
                        },
                      ),
                    AppButton.ghost(label: 'close'.tr, icon: Icons.close_rounded, onPressed: () => Navigator.of(ctx).pop()),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// The yellow sticky note ("واجب: …"), slapped on once (M4).
class NotebookSticky extends StatelessWidget {
  const NotebookSticky({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final sun = context.colors.kit.accent(AppAccent.sun);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: AppSlap(
          tilt: -2,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            decoration: BoxDecoration(
              color: Color.lerp(sun.tint, sun.color, 0.45),
              boxShadow: AppShadow.card(context),
            ),
            child: Text(text, style: AppType.label(context).copyWith(color: sun.ink, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}

/// A page's ink, scaled to the width it is given (the canvas's own aspect kept).
class NotebookInkView extends StatelessWidget {
  const NotebookInkView({super.key, required this.ink});

  final NoteInk ink;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: ink.width / ink.height,
    child: CustomPaint(painter: NotebookInkPainter(strokes: ink.strokes, space: Size(ink.width, ink.height), fallback: context.colors.textDark)),
  );
}

/// Draws strokes held in [space] coordinates into the painter's size: smooth quadratic paths with round caps, the
/// highlighter wide and see-through.
class NotebookInkPainter extends CustomPainter {
  NotebookInkPainter({required this.strokes, required this.space, required this.fallback, this.live});

  final List<InkStroke> strokes;
  final Size space;
  final Color fallback;

  /// The stroke being drawn right now (repaints on every point).
  final InkStroke? live;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / space.width, sy = size.height / space.height;
    canvas.save();
    canvas.scale(sx, sy);
    for (final s in [...strokes, ?live]) {
      _stroke(canvas, s);
    }
    canvas.restore();
  }

  void _stroke(Canvas canvas, InkStroke s) {
    if (s.points.isEmpty) return;
    final color = notebookInkColor(s.color, fallback);
    final hl = s.tool == InkTool.highlighter;
    final paint = Paint()
      ..color = hl ? color.withValues(alpha: 0.35) : color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width
      ..strokeCap = hl ? StrokeCap.square : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..blendMode = hl ? BlendMode.multiply : BlendMode.srcOver;
    final pts = s.points;
    if (pts.length == 1) {
      canvas.drawCircle(pts.first, s.width / 2, paint..style = PaintingStyle.fill);
      return;
    }
    final path = ui.Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = (pts[i] + pts[i + 1]) / 2;
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(NotebookInkPainter old) => true;
}

/// `x^y` drawn as x with y raised and smaller ("٢^س" -> ٢ to the power س). [text] without a caret is a plain Text.
Widget _superText(String text, TextStyle style, {TextDirection? textDirection}) {
  final re = RegExp(r'\^([\p{L}\p{N}+\-]+)', unicode: true);
  final hits = re.allMatches(text).toList();
  if (hits.isEmpty) return Text(text, style: style, textDirection: textDirection);
  final size = style.fontSize ?? 14;
  final spans = <InlineSpan>[];
  var at = 0;
  for (final m in hits) {
    if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Transform.translate(
          offset: Offset(0, -size * 0.4),
          child: Text(m.group(1)!, style: style.copyWith(fontSize: size * 0.7, height: 1, background: null)),
        ),
      ),
    );
    at = m.end;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
  return Text.rich(TextSpan(style: style, children: spans), textDirection: textDirection);
}
