// lib/features/quran/memo/quran_question_view.dart — one question of a Quran test and, after it was graded, its answer
// (plain values).
//
//   QuranQuestionView   the question and its choices: missing_word (a gap; pick the word or type it), next_ayah, order (tap
//                       the ayat one after the other), which_surah
//   QuranAnswerTile     the question with the RIGHT text, and what the student gave when it was something else
//   quranAnswered       whether an answer is complete enough to send
//
// The text is drawn exactly as sent, in the Quran role. A gap is one whole item of `words`; a picked word is never put into
// it, so a wrong ayah is never written out, and the result always shows the ayah as it is. The question's key is never
// drawn, and no widget is named after it: it can hold the answer. Nothing is red and nothing shakes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranTextStyle;
import 'package:flutter_education_app/features/games/paths/path_kit.dart' show AyahText;
import 'package:flutter_education_app/features/games/paths/paths_api.dart' show PathAyah;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';

/// [answer] as `QuranHubApi.submitTest` takes it is complete.
bool quranAnswered(QuranTestQuestion q, Object? answer) => switch (q.kind) {
      'order' => answer is List<int> && answer.length == q.options.length,
      'missing_word' => answer is int || answer is String && answer.trim().isNotEmpty,
      _ => answer is int,
    };

/// What to do, as the pill on the card.
String quranKindHint(String kind) => 'hub_q_kind_$kind'.tr;

double _size(BuildContext context) => MediaQuery.sizeOf(context).width >= AppWidth.phoneMax ? QuranTextSize.steps[2] : QuranTextSize.steps[1];

/// The warm frame a question's ayah stands in (Stu2Quran `mode=lesson`).
class _Board extends StatelessWidget {
  const _Board({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sun = context.colors.kit.accent(AppAccent.sun);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: context.colors.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: sun.color.withValues(alpha: 0.5), width: AppBorder.strong),
      ),
      child: child,
    );
  }
}

/// An ayah of which word [gap] is a gap, or ([fill]) that word in the right ink.
class QuranGapText extends StatelessWidget {
  const QuranGapText({super.key, required this.words, required this.gap, this.fill});

  final List<String?> words;
  final int gap;
  final String? fill;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = _size(context);
    final style = quranTextStyle(size, color: c.textDark);
    final before = [for (final w in words.take(gap)) '$w '].join(), after = [for (final w in words.skip(gap + 1)) ' $w'].join();
    final ink = appInkOn(context, c.kit.ok.ink, c.cardBg);
    return Semantics(
      label: fill != null ? '$before$fill$after' : '$before${'hub_q_gap'.tr}$after',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: before),
          if (fill != null)
            TextSpan(text: fill, style: TextStyle(color: ink))
          else
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                key: const ValueKey('quran.q.gap'),
                width: size * 3,
                height: size * 1.5,
                decoration: BoxDecoration(
                  color: c.kit.ok.tint,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  border: Border.all(color: c.kit.ok.color, width: AppBorder.strong),
                ),
              ),
            ),
          TextSpan(text: after),
        ]),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        style: style,
      ),
    );
  }
}

/// An ayah with its number, or ([number] null) without: the number would tell its place.
class _Ayah extends StatelessWidget {
  const _Ayah(this.text, {this.number, this.color, this.align = TextAlign.center});

  final String text;
  final int? number;
  final Color? color;
  final TextAlign align;

  @override
  Widget build(BuildContext context) => AyahText(
      ayah: PathAyah(surah: 0, ayah: number ?? 1, text: text), size: _size(context), marker: number != null, color: color, textAlign: align);
}

/// One choice: a surah's name, a word or an ayah. [place] is its place in the order the student gives.
class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.text, required this.selected, required this.onTap, this.quran = false, this.place, this.ordered = false});

  final String text;
  final bool selected, quran, ordered;
  final int? place;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final tone = AppAreaScope.of(context).tone;
    final ink = selected ? appInkOn(context, c.textDark, tone.tint) : c.textDark;
    final r = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: place == null ? text : '${'hub_q_place'.tr.replaceAll('{n}', appDigits('$place'))}. $text',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? tone.tint : c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide(color: selected ? tone.color : k.line, width: AppBorder.strong)),
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: quran ? AppSpace.xxs : AppSpace.sm),
              child: Row(textDirection: quran ? TextDirection.rtl : null, children: [
                if (ordered) ...[
                  Container(
                    width: AppIconSize.xl,
                    height: AppIconSize.xl,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? tone.color : k.well,
                      border: Border.all(color: selected ? tone.color : k.line, width: AppBorder.strong),
                    ),
                    child: place == null
                        ? null
                        : Text(appDigits('$place'),
                            textScaler: TextScaler.noScaling, style: AppType.label(context).copyWith(color: appInkOnFill(context, tone.color))),
                  ),
                  const SizedBox(width: AppSpace.sm),
                ],
                Expanded(
                  child: quran
                      ? _Ayah(text, color: ink, align: TextAlign.start)
                      : Text(text, style: AppType.tileTitle(context).copyWith(color: ink)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class QuranQuestionView extends StatefulWidget {
  const QuranQuestionView({super.key, required this.question, required this.answer, required this.onChanged, required this.surahName});

  final QuranTestQuestion question;
  final Object? answer;

  /// Null = it was taken back.
  final ValueChanged<Object?>? onChanged;
  final String Function(int surah) surahName;

  @override
  State<QuranQuestionView> createState() => _QuranQuestionViewState();
}

class _QuranQuestionViewState extends State<QuranQuestionView> {
  late final _word = TextEditingController(text: widget.answer is String ? widget.answer! as String : '');

  /// The word is typed instead of picked.
  late bool _typing = widget.question.kind == 'missing_word' && (widget.answer is String || widget.question.options.isEmpty);

  @override
  void dispose() {
    _word.dispose();
    super.dispose();
  }

  QuranTestQuestion get _q => widget.question;
  ValueChanged<Object?>? get _set => widget.onChanged;

  void _toggleTyping() {
    setState(() => _typing = !_typing);
    _word.clear();
    _set?.call(null);
  }

  void _order(int i) {
    final now = widget.answer is List<int> ? widget.answer! as List<int> : const <int>[];
    final next = now.contains(i) ? [for (final x in now) if (x != i) x] : [...now, i];
    _set?.call(next.isEmpty ? null : next);
  }

  Widget _picks(List<String> options, {required bool quran}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, o) in options.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs),
          _Choice(key: ValueKey('quran.q.option.$i'), text: o, quran: quran, selected: widget.answer == i, onTap: _set == null ? null : () => _set!(i)),
        ],
      ]);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = _q;
    final s = q.surah, where = s == null ? null : quranJoin([
            quranSurahTitle(widget.surahName(s)),
            if (q.kind == 'missing_word' && q.ayah != null) 'hub_q_ayah_n'.tr.replaceAll('{n}', appDigits('${q.ayah}')),
          ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Semantics(header: true, child: Text('hub_q_ask_${q.kind}'.tr, style: AppType.section(context))),
      if (where != null) Text(where, style: AppType.meta(context).copyWith(color: c.textMedium)),
      const SizedBox(height: AppSpace.sm),
      ...switch (q.kind) {
        'missing_word' => [
            _Board(child: QuranGapText(words: q.words, gap: q.index)),
            const SizedBox(height: AppSpace.md),
            if (_typing)
              AppField(
                key: const ValueKey('quran.q.typed'),
                controller: _word,
                label: 'hub_q_typed'.tr,
                helper: 'hub_q_typed_help'.tr,
                enabled: _set != null,
                onChanged: (v) => _set?.call(v.trim().isEmpty ? null : v.trim()),
              )
            else
              _picks(q.options, quran: true),
            if (q.typed && q.options.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton.ghost(
                  key: const ValueKey('quran.q.typing'),
                  label: (_typing ? 'hub_q_pick_instead' : 'hub_q_type_instead').tr,
                  icon: _typing ? Icons.list_rounded : Icons.keyboard_outlined,
                  size: AppButtonSize.sm,
                  onPressed: _set == null ? null : _toggleTyping,
                ),
              ),
          ],
        'next_ayah' => [
            _Board(child: _Ayah(q.prompt!.text, number: q.prompt!.ayah)),
            const SizedBox(height: AppSpace.md),
            _picks(q.options, quran: true),
          ],
        'order' => [
            for (final (i, o) in q.options.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpace.xs),
              _Choice(
                key: ValueKey('quran.q.option.$i'),
                text: o,
                quran: true,
                ordered: true,
                selected: widget.answer is List<int> && (widget.answer! as List<int>).contains(i),
                place: switch (widget.answer) { final List<int> l when l.contains(i) => l.indexOf(i) + 1, _ => null },
                onTap: _set == null ? null : () => _order(i),
              ),
            ],
          ],
        _ => [
            _Board(child: _Ayah(q.text)),
            const SizedBox(height: AppSpace.md),
            _picks([for (final o in q.surahOptions) quranSurahTitle(o.name.text)], quran: false),
          ],
      },
    ]);
  }
}

/// A graded question. No [result], or one whose answer the server did not tell (it was skipped) = "not counted".
class QuranAnswerTile extends StatelessWidget {
  const QuranAnswerTile({
    super.key,
    required this.number,
    required this.question,
    required this.surahName,
    this.result,
    this.given,
    this.onRead,
    this.onHide,
  });

  final int number;
  final QuranTestQuestion question;
  final QuranTestAnswer? result;

  /// What the student answered.
  final Object? given;
  final String Function(int surah) surahName;

  /// Opens the ayah in the reader (only where the question itself names its place).
  final ValueChanged<QuranPlace>? onRead;
  final Future<void> Function()? onHide;

  bool get _counted {
    final r = result;
    return r != null && !r.skipped && (r.correctIndex != null || r.correctOrder.isNotEmpty || r.correctText.isNotEmpty || r.correctSurah != null);
  }

  /// The right text, whole.
  Widget _right(BuildContext context, QuranTestAnswer r) {
    final q = question, i = r.correctIndex;
    switch (q.kind) {
      case 'missing_word':
        final word = r.correctText.isNotEmpty ? r.correctText : (i != null && i >= 0 && i < q.options.length ? q.options[i] : '');
        return QuranGapText(words: q.words, gap: q.index, fill: word.isEmpty ? null : word);
      case 'next_ayah':
        final text = r.correctText.isNotEmpty ? r.correctText : (i != null && i >= 0 && i < q.options.length ? q.options[i] : '');
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          _Ayah(q.prompt!.text, number: q.prompt!.ayah),
          if (text.isNotEmpty) _Ayah(text, number: q.prompt!.ayah + 1, color: appInkOn(context, context.colors.kit.ok.ink, context.colors.cardBg)),
        ]);
      case 'order':
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (final (n, o) in r.correctOrder.indexed)
            if (o >= 0 && o < q.options.length) _Ayah(q.options[o], number: n < r.correctAyat.length ? r.correctAyat[n].ayah : n + 1),
        ]);
      default:
        return _Ayah(q.text);
    }
  }

  /// The student's own answer in a few words (an order is not written out again).
  ({String text, bool quran})? _mine() {
    final g = given, q = question;
    if (g is String) return (text: g, quran: false);
    if (g is! int) return null;
    if (q.kind == 'which_surah') return g < q.surahOptions.length ? (text: quranSurahTitle(q.surahOptions[g].name.text), quran: false) : null;
    return g < q.options.length ? (text: q.options[g], quran: true) : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final q = question, r = result, counted = _counted, out = r?.excluded == true;
    final right = counted && r!.right;
    final mine = counted && !right ? _mine() : null;
    final surah = counted && q.kind == 'which_surah' ? r!.correctSurah : null;
    final place = q.surah == null ? null : QuranPlace.surah(q.surah!, ayah: q.ayah);
    Widget label(String s) => Text(s, style: AppType.meta(context).copyWith(color: c.textMedium));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xxs,
          children: [
            Text('${appDigits('$number')}. ${quranKindHint(q.kind)}', style: AppType.tileTitle(context).copyWith(color: c.textDark)),
            AppStatusBadge(
              label: (out ? 'hub_q_left_out' : !counted ? 'hub_q_not_counted' : (right ? 'hub_q_right' : 'hub_q_again_soon')).tr,
              tone: !counted ? AppTone.neutral : (right ? AppTone.success : AppTone.gold),
              icon: !counted ? null : (right ? Icons.check_rounded : Icons.replay_rounded),
              dense: true,
            ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        if (!counted)
          Text((out ? 'hub_q_left_out_sub' : 'hub_q_not_counted_sub').tr, style: AppType.body(context).copyWith(color: c.textMedium))
        else ...[
          _Board(child: _right(context, r!)),
          if (surah != null) ...[
            const SizedBox(height: AppSpace.xs),
            label('hub_q_right_answer'.tr),
            Text(quranSurahTitle(surah.name.text), style: AppType.bodyStrong(context).copyWith(color: appInkOn(context, k.ok.ink, c.cardBg))),
          ],
          if (mine != null) ...[
            const SizedBox(height: AppSpace.xs),
            label('hub_q_your_answer'.tr),
            mine.quran ? _Ayah(mine.text, color: c.textMedium, align: TextAlign.start) : Text(mine.text, style: AppType.body(context)),
          ],
          if (!right && q.kind == 'order') ...[const SizedBox(height: AppSpace.xs), label('hub_q_order_right'.tr)],
        ],
        if (onHide != null || !right && place != null && onRead != null)
          Wrap(spacing: AppSpace.xs, children: [
            if (!right && place != null && onRead != null)
              AppButton.ghost(
                  label: 'hub_q_read_there'.tr, icon: Icons.menu_book_rounded, size: AppButtonSize.sm, onPressed: () => onRead!(place)),
            if (onHide != null)
              AppButton.ghost(
                  key: ValueKey('quran.result.$number.hide'),
                  label: 'hub_hide_title'.tr,
                  icon: Icons.visibility_off_outlined,
                  size: AppButtonSize.sm,
                  onPressed: onHide),
          ]),
      ]),
    );
  }
}
