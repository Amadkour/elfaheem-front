// stu_exam_parts.dart: pieces of the student's sitting (v7 fidelity pass, Stu2Exams?screen=take), plain values only so
// the layout harness pumps them.
//
//   ExamFlagPill        "Flag for review" on the question's head row; flagged: the orange tint and its words
//   ExamMatchBoard      a matching question as tap and match: tap an item, then its value; each pair wears a number
//                       and a colour (the answer is still `encodeMatching`, left → right)
//   ExamUploadZone      the dashed "Take a photo of your answer or upload it" box and the uploaded file's line
//   ExamPaperNote       "You answer this question on paper in class"
//   ExamWordCount       "24 words, saved" under a written answer
//   ExamQuestionPanel   the wide page's side card: the questions as a grid with the legend and "Hand in the exam"
//   showExamQuestionGrid  the same grid in a sheet (phones, the strip or the Questions button opens it)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPop;
import 'package:flutter_education_app/features/exams/stu_exam_sit.dart' show ExamRichText;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show xw;
import 'package:flutter_education_app/features/help/help_info_button.dart' show HelpInfoButton;

/// "Flag for review": a button at the end of the question's number row. Only this sitting remembers it (the strip and
/// the grid show the flagged questions in orange), nothing is sent.
class ExamFlagPill extends StatelessWidget {
  const ExamFlagPill({super.key, required this.flagged, required this.onTap});

  final bool flagged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warm = c.kit.warmTone;
    final ink = flagged ? appInkOn(context, warm.ink, warm.tint) : c.textDark;
    final label = xw(flagged ? 'xw_p8_flag_on' : 'xw_p8_flag');
    final shape = RoundedRectangleBorder(
        borderRadius: AppRadius.controlAll, side: BorderSide(color: flagged ? warm.color : c.kit.line, width: AppBorder.strong));
    return Semantics(
      button: true,
      toggled: flagged,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: flagged ? warm.tint : c.cardBg,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(flagged ? Icons.flag_rounded : Icons.outlined_flag_rounded, size: AppIconSize.sm, color: ink),
                const SizedBox(width: AppSpace.xxs),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A matching question drawn as two columns of tiles: tap an item (it lights up), then the value it goes with. A
/// pair wears the same number and colour on both sides; tapping a paired item again picks it to pair anew.
class ExamMatchBoard extends StatefulWidget {
  const ExamMatchBoard({super.key, required this.left, required this.right, required this.pairs, this.onChanged});

  final List<String> left;
  final List<String> right;

  /// left → right.
  final Map<String, String> pairs;

  /// Null: read only.
  final ValueChanged<Map<String, String>>? onChanged;

  @override
  State<ExamMatchBoard> createState() => _ExamMatchBoardState();
}

class _ExamMatchBoardState extends State<ExamMatchBoard> {
  String? _picked;

  List<KitTone> _tones(BuildContext context) {
    final k = context.colors.kit;
    return [for (final a in const [AppAccent.sun, AppAccent.mint, AppAccent.sky, AppAccent.pink, AppAccent.lime]) k.accent(a)];
  }

  void _tapLeft(String l) => setState(() => _picked = _picked == l ? null : l);

  void _tapRight(String r) {
    final l = _picked;
    if (l == null || widget.onChanged == null) return;
    final next = Map<String, String>.from(widget.pairs)..removeWhere((k, v) => v == r || k == l);
    next[l] = r;
    setState(() => _picked = null);
    widget.onChanged!(next);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tones = _tones(context);
    // the pair's number follows the items' order, so it never jumps while the student works
    final order = [for (final l in widget.left) if (widget.pairs.containsKey(l)) l];
    int? numberOfLeft(String l) => order.contains(l) ? order.indexOf(l) + 1 : null;
    int? numberOfRight(String r) {
      for (final e in widget.pairs.entries) {
        if (e.value == r) return numberOfLeft(e.key);
      }
      return null;
    }

    Widget tile(String text, int? n, bool picked, VoidCallback? onTap, String semantic) {
      final tone = n == null ? null : tones[(n - 1) % tones.length];
      final set = AppAreaScope.of(context);
      final fill = tone?.tint ?? (picked ? set.tint : c.cardBg);
      final edge = tone?.color ?? (picked ? set.a : c.kit.line);
      return Semantics(
        button: true,
        selected: picked,
        label: n == null ? semantic : '$semantic, ${appDigits('$n')}',
        excludeSemantics: true,
        child: Stack(clipBehavior: Clip.none, children: [
          Material(
            color: fill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              side: BorderSide(color: edge, width: picked ? AppBorder.focus : AppBorder.strong),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                  child: Center(
                    child: ExamRichText(text,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        style: AppType.bodyStrong(context).copyWith(fontSize: 16.5, fontWeight: FontWeight.w700, color: tone?.ink ?? c.textDark)),
                  ),
                ),
              ),
            ),
          ),
          if (n != null)
            PositionedDirectional(
              top: -AppSpace.xs,
              end: -AppSpace.xs,
              child: AppPop(
                trigger: true,
                child: Container(
                  width: AppSpace.lg,
                  height: AppSpace.lg,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tone!.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.cardBg, width: AppBorder.focus),
                  ),
                  child: Text(appDigits('$n'), style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
        ]),
      );
    }

    final rows = widget.left.length > widget.right.length ? widget.left.length : widget.right.length;
    final enabled = widget.onChanged != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(Icons.touch_app_outlined, size: AppIconSize.sm, color: c.textMedium),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text('s7e_match_hint'.tr, style: AppType.meta(context))),
      ]),
      const SizedBox(height: AppSpace.md),
      for (var i = 0; i < rows; i++) ...[
        if (i > 0) const SizedBox(height: AppSpace.sm - 2),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: i < widget.left.length
                ? tile(widget.left[i], numberOfLeft(widget.left[i]), _picked == widget.left[i],
                    enabled ? () => _tapLeft(widget.left[i]) : null, widget.left[i])
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: i < widget.right.length
                ? tile(widget.right[i], numberOfRight(widget.right[i]), false,
                    enabled ? () => _tapRight(widget.right[i]) : null, widget.right[i])
                : const SizedBox.shrink(),
          ),
        ]),
      ],
    ]);
  }
}

/// "Take a photo of your answer or upload it" in a dashed box, then the uploaded file on the mint tint with
/// "Change it".
class ExamUploadZone extends StatelessWidget {
  const ExamUploadZone({super.key, this.fileName, this.onPick});

  final String? fileName;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final ok = c.kit.ok;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CustomPaint(
        foregroundPainter: ExamDashedEdge(Color.lerp(set.tint, set.a, .45)!, AppRadius.tile),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.lg),
          decoration: BoxDecoration(color: Color.lerp(c.cardBg, set.tint, .35), borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Column(children: [
            AppIconBox(icon: Icons.photo_camera_outlined, tone: set.tone),
            const SizedBox(height: AppSpace.sm),
            Text('s7e_upload_title'.tr, textAlign: TextAlign.center, style: AppType.bodyStrong(context)),
            const SizedBox(height: AppSpace.sm),
            AppButton.secondary(label: 's7e_upload_pick'.tr, size: AppButtonSize.sm, onPressed: onPick),
          ]),
        ),
      ),
      if (fileName != null) ...[
        const SizedBox(height: AppSpace.sm),
        Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(color: ok.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Row(children: [
            Container(
              width: AppTouch.min,
              height: AppTouch.min,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.glyph)),
              child: Icon(Icons.image_outlined, size: AppIconSize.md, color: ok.ink),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(fileName!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: ok.ink)),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(child: Text('s7e_upload_done'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ok.ink, fontWeight: FontWeight.w600))),
                  const SizedBox(width: AppSpace.xxs),
                  Icon(Icons.check_rounded, size: AppIconSize.xs, color: ok.ink),
                ]),
              ]),
            ),
            if (onPick != null)
              Flexible(
                child: TextButton(
                  onPressed: onPick,
                  child: Text('s7e_upload_change'.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: ok.ink, fontWeight: FontWeight.w600)),
                ),
              ),
          ]),
        ),
      ],
    ]);
  }
}

/// "You answer this question on paper in class. Nothing to do here."
class ExamPaperNote extends StatelessWidget {
  const ExamPaperNote({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: sun.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(children: [
        Container(
          width: AppTouch.primary,
          height: AppTouch.primary,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.tile)),
          child: Icon(Icons.description_outlined, size: AppIconSize.md, color: sun.ink),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(child: Text('s7e_paper_note'.tr, style: AppType.bodyStrong(context).copyWith(color: sun.ink))),
      ]),
    );
  }
}

/// "24 words, saved" under a written answer.
class ExamWordCount extends StatelessWidget {
  const ExamWordCount({super.key, required this.text, required this.saved});

  final String text;
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final n = text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;
    final words = countText(n, ar1: 'كلمة', ar2: 'كلمتين', arFew: '{n} كلمات', arMany: '{n} كلمة', en1: '1 word', en: '{n} words');
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Text(appDigits(saved ? 's7e_words_saved'.tr.replaceAll('{w}', words) : words), style: AppType.meta(context)),
    );
  }
}

/// A dashed rounded edge (the upload box).
class ExamDashedEdge extends CustomPainter {
  ExamDashedEdge(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(AppBorder.strong / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += AppSpace.xs + AppSpace.xxs) {
        canvas.drawPath(m.extractPath(d, d + AppSpace.xs), p);
      }
    }
  }

  @override
  bool shouldRepaint(ExamDashedEdge old) => old.color != color || old.radius != radius;
}

/// The questions as a grid (S02): answered in petrol, flagged on the orange tint, the open one ringed in orange.
class ExamQuestionDots extends StatelessWidget {
  const ExamQuestionDots({
    super.key,
    required this.answered,
    required this.questionIds,
    required this.current,
    required this.onJump,
    this.flagged = const {},
    this.columns,
  });

  final Map<int, bool> answered;
  final List<int> questionIds;
  final int current;
  final void Function(int index) onJump;
  final Set<int> flagged;

  /// Null: as many as fit.
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final warm = c.kit.warmTone;
    Widget cell(int i) {
      final id = questionIds[i];
      final done = answered[id] == true;
      final here = i == current;
      final marked = flagged.contains(id);
      final open = here && (marked || !done); // the current one keeps its «answered» fill: the orange edge says where you are
      final fill = open ? c.cardBg : (marked ? warm.tint : (done ? set.a : c.inputBg));
      final ink = open ? c.textDark : (marked ? appInkOn(context, warm.ink, warm.tint) : (done ? c.onHero : c.textDark));
      return Semantics(
        button: true,
        selected: here,
        label: [
          done ? 's7e_grid_answered'.tr.replaceAll('{n}', '${i + 1}') : 's7e_grid_left'.tr.replaceAll('{n}', '${i + 1}'),
          if (marked) xw('xw_p8_flag_on'),
        ].join('، '),
        excludeSemantics: true,
        child: Stack(clipBehavior: Clip.none, children: [
          Material(
            color: fill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.glyph),
              side: here ? BorderSide(color: warm.color, width: AppBorder.focus) : BorderSide.none,
            ),
            child: InkWell(
              onTap: () => onJump(i),
              borderRadius: BorderRadius.circular(AppRadius.glyph),
              child: SizedBox(
                height: AppTouch.min,
                child: Center(
                  child: Text(appDigits('${i + 1}'),
                      style: AppType.label(context).copyWith(
                          color: ink, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ),
            ),
          ),
          // flagged and answered: the petrol dot says it is not empty; flagged and open: the orange one
          if (marked && (done || here))
            PositionedDirectional(
              top: -AppSpace.xxs,
              end: -AppSpace.xxs,
              child: Container(
                width: AppSpace.sm,
                height: AppSpace.sm,
                decoration: BoxDecoration(color: here ? warm.color : set.a, shape: BoxShape.circle, border: Border.all(color: c.cardBg, width: AppBorder.strong)),
              ),
            ),
        ]),
      );
    }

    return LayoutBuilder(builder: (context, box) {
      final per = columns ?? ((box.maxWidth + AppSpace.xs) / (AppTouch.min + AppSpace.xs)).floor().clamp(1, 10);
      final rows = (questionIds.length / per).ceil();
      return Column(children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) const SizedBox(height: AppSpace.xs),
          Row(children: [
            for (var k = 0; k < per; k++) ...[
              if (k > 0) const SizedBox(width: AppSpace.xs),
              Expanded(child: r * per + k < questionIds.length ? cell(r * per + k) : const SizedBox.shrink()),
            ],
          ]),
        ],
      ]);
    });
  }
}

/// The legend under the grid: answered · left · saved for review.
class ExamDotsLegend extends StatelessWidget {
  const ExamDotsLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    Widget key(Color fill, Color edge, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: AppSpace.sm,
            height: AppSpace.sm,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AppSpace.xxs),
              border: Border.all(color: edge, width: AppBorder.hairline),
            ),
          ),
          const SizedBox(width: AppSpace.xxs),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        ]);
    final warm = c.kit.warmTone;
    return Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, children: [
      key(set.a, set.a, xw('xw_p8_legend_answered')),
      key(warm.tint, warm.color, xw('xw_p8_legend_flagged')),
      key(c.inputBg, c.kit.line, xw('xw_p8_legend_left')),
    ]);
  }
}

/// The wide page's side card: "Questions", "Answered 18 of 20", the grid, the legend and "Hand in the exam".
class ExamQuestionPanel extends StatelessWidget {
  const ExamQuestionPanel({
    super.key,
    required this.answered,
    required this.questionIds,
    required this.current,
    required this.onJump,
    this.flagged = const {},
    this.onSubmit,
  });

  final Map<int, bool> answered;
  final List<int> questionIds;
  final int current;
  final void Function(int index) onJump;
  final Set<int> flagged;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final done = answered.values.where((v) => v).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppCard(
        title: 's7e_grid_title'.tr,
        action: Text(appDigits('s7e_grid_count'.tr.replaceAll('{n}', '$done').replaceAll('{m}', '${questionIds.length}')),
            style: AppType.meta(context)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ExamQuestionDots(answered: answered, questionIds: questionIds, current: current, onJump: onJump, flagged: flagged, columns: 5),
          const SizedBox(height: AppSpace.md),
          const ExamDotsLegend(),
        ]),
      ),
      if (onSubmit != null) ...[
        const SizedBox(height: AppSpace.md),
        AppButton.secondary(label: 's7e_hand_in'.tr, expand: true, onPressed: onSubmit),
      ],
    ]);
  }
}

/// The questions in a sheet (phones): the grid, the legend, how many are answered, and "Hand in the exam" ([onSubmit],
/// which asks before it sends). [helpPageId]: the page's "i", where the bar has no room for it.
Future<void> showExamQuestionGrid(
  BuildContext context, {
  required Map<int, bool> answered,
  required List<int> questionIds,
  required int current,
  required void Function(int index) onJump,
  Set<int> flagged = const {},
  VoidCallback? onSubmit,
  String? helpPageId,
}) {
  final done = answered.values.where((v) => v).length;
  return showAppSheet<void>(
    context,
    (sheet) => AppSheetContent(title: 's7e_grid_title'.tr, headerTrailing: helpPageId == null ? null : HelpInfoButton(pageId: helpPageId), children: [
      Text(appDigits('s7e_grid_count'.tr.replaceAll('{n}', '$done').replaceAll('{m}', '${questionIds.length}')),
          style: AppType.meta(sheet)),
      const SizedBox(height: AppSpace.sm),
      ExamQuestionDots(
        answered: answered,
        questionIds: questionIds,
        current: current,
        flagged: flagged,
        columns: 5,
        onJump: (i) {
          Navigator.pop(sheet);
          onJump(i);
        },
      ),
      const SizedBox(height: AppSpace.md),
      const ExamDotsLegend(),
      if (onSubmit != null) ...[
        const SizedBox(height: AppSpace.md),
        AppButton.secondary(
            key: const ValueKey('exam.grid.submit'),
            label: 's7e_hand_in'.tr,
            expand: true,
            onPressed: () {
              Navigator.pop(sheet);
              onSubmit();
            }),
      ],
    ]),
  );
}
