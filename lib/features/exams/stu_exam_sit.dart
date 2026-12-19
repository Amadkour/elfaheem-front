// stu_exam_sit.dart: the student's sitting page pieces (Stu2Exams?screen=take), plain values only.
//
//   ExamSitBar        the bar: close, the exam's name, "Your answer is saved", what else the page needs, the timer
//   ExamProctorPill   "Proctored · what do we record?" on that bar
//   ExamRichText      a teacher's text with its powers raised (2^x) and its figures in the person's digits
//   ExamBlankLine     a fill-the-blank prompt with the boxes inside the sentence (and the word bank when there is one)
//   ExamTrueFalse     the two large tiles of a true / false question
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart' show AppFonts;
import 'package:flutter_education_app/design/app_bidi.dart' show autoDirOf, contentDirection;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppEase, AppJelly;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/stu_exam_parts.dart' show ExamDashedEdge;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show xw;

/// A question's figures in the person's digits: a text with Latin letters ("Unit 4", "H2O") stays as it was written.
String examDigits(String s) => RegExp(r'[A-Za-z]').hasMatch(s) ? s : appDigits(s.replaceAllMapped(RegExp(r'(\d)\.(\d)'), (m) => AppDigits.arabicIndic ? '${m[1]}٫${m[2]}' : m[0]!));

/// The sitting's bar (S02): a calm white bar with the exam's name and "Your answer is saved", and at its end what the
/// page needs (the proctoring pill, the timer).
class ExamSitBar extends StatelessWidget implements PreferredSizeWidget {
  const ExamSitBar({super.key, required this.title, this.subtitle, this.saved, this.statusLabel, this.actions = const [], this.onClose});

  final String title;
  final String? subtitle;

  /// [subtitle] is the saved state: true draws its check, false the cloud on its way; null = a plain line.
  final bool? saved;

  /// What a screen reader hears for [subtitle].
  final String? statusLabel;
  final List<Widget> actions;
  final VoidCallback? onClose;

  static const double height = 64;

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final wide = MediaQuery.sizeOf(context).width >= AppWidth.content.max;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.cardBg, border: Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline))),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: height * (1 + (scale - 1) * .7),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: wide ? AppSpace.lg : AppSpace.xs),
            child: Row(children: [
              AppIconButton(icon: Icons.close_rounded, tooltip: t('خروج', 'Leave'), onPressed: onClose ?? () => Navigator.maybePop(context)),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.bodyStrong(context).copyWith(fontFamilyFallback: AppFonts.fallback, fontWeight: FontWeight.w700, height: 1.35)),
                  if (subtitle != null)
                    Semantics(
                      label: statusLabel ?? subtitle,
                      excludeSemantics: true,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(height: 1.35)),
                        ),
                        if (saved != null) ...[
                          const SizedBox(width: AppSpace.xxs),
                          Icon(saved! ? Icons.check_rounded : Icons.cloud_upload_outlined, size: AppIconSize.xs, color: c.textMedium),
                        ],
                      ]),
                    ),
                ]),
              ),
              for (final a in actions) ...[const SizedBox(width: AppSpace.xxs), a],
            ]),
          ),
        ),
      ),
    );
  }
}

/// «مراقَب · ماذا نسجّل؟» on the bar: a glyph on a phone, the words from a tablet up; a tap says what is recorded.
/// [lost]: something stopped, on the danger tint with its own words.
class ExamProctorPill extends StatelessWidget {
  const ExamProctorPill({super.key, required this.lost, required this.semantics, required this.onTap});
  final bool lost;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = lost ? c.kit.live : c.kit.primaryTone;
    final ink = appInkOn(context, tone.ink, tone.tint);
    final words = MediaQuery.sizeOf(context).width >= AppWidth.content.max;
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: InkWell(
        key: const ValueKey('exam.proctor.pill'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(lost ? Icons.gpp_maybe_outlined : Icons.verified_user_outlined, size: AppIconSize.sm, color: ink),
                if (words) ...[
                  const SizedBox(width: AppSpace.xxs),
                  Text(xw(lost ? 'xw_p8_pill_lost' : 'xw_p8_pill_proctor'),
                      maxLines: 1, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

const String _sup = '⁰¹²³⁴⁵⁶⁷⁸⁹';

/// The parts of a text around its powers: `2^x`, `2^{n+1}`; a text without `^` is one plain part.
List<(String, bool)> examPowers(String raw) {
  // the superscript characters (m²) read as powers too: the app's fonts do not carry them
  final s = raw.replaceAllMapped(RegExp('[$_sup]+'), (m) => '^{${[for (final r in m[0]!.split('')) _sup.indexOf(r)].join()}}');
  final out = <(String, bool)>[];
  var from = 0;
  for (final m in RegExp(r'\^(?:\{([^}]*)\}|([0-9A-Za-zء-يٰ-ۓ٠-٩]+))').allMatches(s)) {
    if (m.start > from) out.add((s.substring(from, m.start), false));
    out.add((m[1] ?? m[2] ?? '', true));
    from = m.end;
  }
  if (from < s.length || out.isEmpty) out.add((s.substring(from), false));
  return out;
}

/// [text] as spans: figures in the person's digits, powers raised in the exam colour.
List<InlineSpan> examSpans(BuildContext context, String text, TextStyle style) => [
      for (final (part, raised) in examPowers(text))
        if (!raised)
          TextSpan(text: examDigits(part))
        else
          WidgetSpan(
            alignment: PlaceholderAlignment.top,
            child: Text(examDigits(part),
                style: style.copyWith(
                    fontSize: (style.fontSize ?? 16) * .68, height: 1.1, color: AppAreaScope.of(context).ink)),
          ),
    ];

/// A teacher's text (a prompt, a choice): in its own direction (an English question on an Arabic page keeps its "?" at
/// its end), on the page's start edge unless [textAlign] says otherwise.
class ExamRichText extends StatelessWidget {
  const ExamRichText(this.text, {super.key, required this.style, this.textAlign, this.maxLines});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final overflow = maxLines == null ? null : TextOverflow.ellipsis;
    // "2. the question": the number follows the page, the question inside it its own direction (an isolate)
    final numbered = RegExp(r'^([0-9٠-٩]+\. )(.+)$', dotAll: true).firstMatch(this.text);
    final text = numbered == null ? this.text : '${numbered[1]}${String.fromCharCode(0x2068)}${numbered[2]}${String.fromCharCode(0x2069)}';
    final (dir, start) = numbered == null ? autoDirOf(context, text) : (Directionality.of(context), TextAlign.start);
    final align = textAlign ?? start;
    // an Arabic question on an English page (and the other way round) has its letters
    final style = this.style.copyWith(fontFamilyFallback: this.style.fontFamilyFallback ?? AppFonts.fallback);
    if (!text.contains(RegExp('[\\^$_sup]'))) {
      return Text(examDigits(text), style: style, textDirection: dir, textAlign: align, maxLines: maxLines, overflow: overflow);
    }
    return Text.rich(TextSpan(children: examSpans(context, text, style)), style: style, textDirection: dir, textAlign: align, maxLines: maxLines, overflow: overflow);
  }
}

/// A fill-the-blank prompt: each `___` is a box in the sentence. [bank]: values to tap into the next empty box.
class ExamBlankLine extends StatefulWidget {
  const ExamBlankLine({super.key, required this.prompt, required this.blanks, required this.enabled, required this.onChanged, this.bank = const []});

  final String prompt;
  final List<TextEditingController> blanks;
  final bool enabled;
  final VoidCallback onChanged;
  final List<String> bank;

  static final RegExp gap = RegExp(r'_{3,}');

  /// The boxes sit in the sentence only when the sentence marks every one of them.
  static bool fits(String prompt, int blanks) => gap.allMatches(prompt).length == blanks;

  @override
  State<ExamBlankLine> createState() => _ExamBlankLineState();
}

class _ExamBlankLineState extends State<ExamBlankLine> {
  late final List<FocusNode> _focus = [for (final _ in widget.blanks) FocusNode()..addListener(_paint)];

  static const double _box = 96, _high = 42;

  void _paint() => setState(() {});

  @override
  void dispose() {
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  void _put(String v) {
    var i = _focus.indexWhere((f) => f.hasFocus);
    if (i < 0) i = widget.blanks.indexWhere((b) => b.text.trim().isEmpty);
    if (i < 0) i = widget.blanks.length - 1;
    widget.blanks[i].text = v;
    widget.onChanged();
    setState(() {});
  }

  Widget _field(int i) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final filled = widget.blanks[i].text.trim().isNotEmpty;
    final here = _focus[i].hasFocus;
    final field = Container(
      width: _box,
      constraints: const BoxConstraints(minHeight: _high),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? set.tint : Color.lerp(c.cardBg, set.tint, .35),
        borderRadius: BorderRadius.circular(AppRadius.glyph),
        border: filled ? Border.all(color: set.a, width: AppBorder.focus) : null,
      ),
      child: TextField(
        controller: widget.blanks[i],
        focusNode: _focus[i],
        enabled: widget.enabled,
        textAlign: TextAlign.center,
        style: AppType.bodyStrong(context).copyWith(color: set.ink, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          isDense: true,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xs),
          semanticCounterText: '',
          hintText: here ? null : '…',
          hintStyle: AppType.bodyStrong(context).copyWith(color: c.textLight),
        ),
        onChanged: (_) {
          widget.onChanged();
          setState(() {});
        },
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xxs),
      child: Semantics(
        label: t('الفراغ ${i + 1}', 'Blank ${i + 1}'),
        child: filled
            ? field
            : CustomPaint(foregroundPainter: ExamDashedEdge(here ? set.a : Color.lerp(set.tint, set.a, .45)!, AppRadius.glyph), child: field),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = AppType.bodyStrong(context).copyWith(fontFamilyFallback: AppFonts.fallback, fontSize: 16.5, height: 1.9);
    final parts = widget.prompt.split(ExamBlankLine.gap);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // word by word, not one Text with inline boxes: an RTL line swaps the places of two inline widgets
      Directionality(
        textDirection: contentDirection(widget.prompt) ?? Directionality.of(context),
        child: Wrap(spacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final (i, p) in parts.indexed) ...[
            for (final w in p.trim().split(RegExp(r'\s+')))
              if (w.isNotEmpty) ExamRichText(w, style: style),
            if (i < widget.blanks.length) _field(i),
          ],
        ]),
      ),
      if (widget.bank.isNotEmpty) ...[
        const SizedBox(height: AppSpace.md),
        Row(children: [
          Icon(Icons.touch_app_outlined, size: AppIconSize.sm, color: c.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('s7e_bank_hint'.tr, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final v in widget.bank)
            Opacity(
              opacity: widget.blanks.any((b) => b.text.trim() == v) ? .4 : 1,
              child: Material(
                color: c.cardBg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.glyph), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
                child: InkWell(
                  onTap: widget.enabled ? () => _put(v) : null,
                  borderRadius: BorderRadius.circular(AppRadius.glyph),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 56, minHeight: AppTouch.min),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                      child: Center(
                          widthFactor: 1, heightFactor: 1, child: ExamRichText(v, style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w700))),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ],
    ]);
  }
}

/// `.ex-tf`: "True" on the mint tint, "False" on the red one; the chosen one fills.
class ExamTrueFalse extends StatelessWidget {
  const ExamTrueFalse({super.key, required this.value, this.onPick});

  final bool? value;
  final ValueChanged<bool>? onPick;

  static const double _high = 100, _mark = 48;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    Widget tile(bool v) {
      final on = value == v;
      final tone = v ? c.kit.ok : c.kit.live;
      final label = v ? t('صح', 'True') : t('خطأ', 'False');
      return Semantics(
        container: true,
        button: true,
        enabled: onPick != null,
        checked: on,
        inMutuallyExclusiveGroup: true,
        label: label,
        excludeSemantics: true,
        onTap: onPick == null ? null : () => onPick!(v),
        child: AppJelly(
          enabled: onPick != null,
          wide: true,
          child: AnimatedContainer(
            duration: AppMotion.of(context).fast,
            curve: AppEase.out,
            decoration: BoxDecoration(
              color: on ? set.tint : c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: on ? set.a : c.kit.line, width: AppBorder.strong),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPick == null ? null : () => onPick!(v),
                borderRadius: BorderRadius.circular(AppRadius.tile),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _high),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: _mark,
                        height: _mark,
                        decoration: BoxDecoration(color: on ? set.a : tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                        child: Icon(v ? Icons.check_rounded : Icons.close_rounded, color: on ? c.onHero : tone.ink),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(label, textAlign: TextAlign.center, style: AppType.section(context).copyWith(height: 1.3)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(children: [Expanded(child: tile(true)), const SizedBox(width: AppSpace.sm), Expanded(child: tile(false))]);
  }
}
