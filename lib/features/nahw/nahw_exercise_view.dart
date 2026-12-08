// lib/features/nahw/nahw_exercise_view.dart — one nahw exercise over plain values, drawn with the learn kit
// (D-1349): `choose` = a lettered option list, `fill` = the sentence with its gap + choice chips, `classify` = the
// words dragged (or tapped, then a category tapped) into one card per category, `case_ending` (V5 G8) = the sentence
// with the target word lit + the same word with each ending as large chips, `fix` (V5 G8) = the sentence's words to
// tap the wrong one, then its correct form (an option, or typed with the harakat row), or the whole sentence written
// again. A question that carries its sentence draws it word by word with the asked word lit (nahw_roles.dart), and after
// the check the words the explanation names wear their role (إعراب). A question without its answer (a level test, a
// review: the server grades) is drawn the same, only never `checked`. After the check every choice shows right / wrong / the missed answer (a wrong pick in the calm warning tone).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale, appMotionOff;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart';

import 'nahw_harakat.dart';
import 'nahw_models.dart';
import 'nahw_roles.dart';

/// The marks of a single-pick question: [picked] and, once [checked], right / wrong / missed against [answer].
List<LearnMark> nahwPickMarks(int count, int? picked, int answer, bool checked) => [
      for (var i = 0; i < count; i++)
        !checked
            ? (i == picked ? LearnMark.selected : LearnMark.idle)
            : i == answer
                ? (picked == answer ? LearnMark.correct : LearnMark.missed)
                : (i == picked ? LearnMark.wrong : LearnMark.idle),
    ];

/// The colours of a mark on the nahw pieces: a wrong pick is the calm warning tone, never the error red.
({Color fill, Color edge, Color ink, IconData? glyph}) nahwMarkStyle(BuildContext context, LearnMark m) {
  final c = context.colors;
  switch (m) {
    case LearnMark.correct:
      final tint = appTintOn(context, c.success);
      return (fill: tint, edge: c.success, ink: appInkOn(context, c.success, tint), glyph: Icons.check_circle_rounded);
    case LearnMark.wrong:
      final tint = appTintOn(context, c.warning);
      return (fill: tint, edge: c.warning, ink: appInkOn(context, c.warning, tint), glyph: Icons.replay_circle_filled_rounded);
    case LearnMark.missed:
      return (fill: c.cardBg, edge: c.success, ink: c.textDark, glyph: Icons.check_circle_outline_rounded);
    case LearnMark.selected:
      return (fill: c.primaryWash, edge: c.primary, ink: c.textDark, glyph: null);
    case LearnMark.idle:
      return (fill: c.cardBg, edge: c.divider, ink: c.textDark, glyph: null);
  }
}

String _markWord(LearnMark m) => switch (m) {
      LearnMark.correct => t('صحيح', 'correct'),
      LearnMark.wrong => t('غير صحيح', 'not right'),
      LearnMark.missed => t('الإجابة الصحيحة', 'the right answer'),
      LearnMark.selected => t('مختار', 'selected'),
      LearnMark.idle => '',
    };

/// Arabic with its harakat legible: the editorial heading role (Amiri, drawn larger) with room for the marks, shared
/// evenly above and below (a shadda with its haraka stands above the line, a kasra under it).
TextStyle nahwArabicStyle(BuildContext context, {bool large = true}) =>
    (large ? AppType.headline(context) : AppType.section(context)).copyWith(height: 1.9, leadingDistribution: TextLeadingDistribution.even);

class NahwExerciseView extends StatelessWidget {
  const NahwExerciseView({
    super.key,
    required this.exercise,
    required this.response,
    required this.onChanged,
    this.checked = false,
  });

  final NahwExercise exercise;
  final NahwResponse response;
  final ValueChanged<NahwResponse> onChanged;

  /// Graded: the choices are locked and marked.
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    switch (e.kind) {
      case 'choose':
        final w = nahwWordChoice(e);
        if (w != null) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AutoDirText(w, style: AppType.section(context).copyWith(height: 1.7)),
            AppSpace.gapSm,
            NahwWordBoard(
              words: e.options,
              marks: nahwPickMarks(e.options.length, response.choice, e.answerIndex, checked),
              roles: checked ? nahwCheckedRoles(e, response.choice) : const {},
              keyPrefix: 'nahw.word.${e.id}',
              onTap: checked ? null : (i) => onChanged(response.withChoice(i)),
            ),
          ]);
        }
        final split = nahwSplitPrompt(e.title);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (split == null)
            LearnPrompt(text: e.title, icon: Icons.help_outline_rounded)
          else ...[
            AutoDirText(split.question, style: AppType.section(context).copyWith(height: 1.7)),
            AppSpace.gapSm,
            NahwWordBoard(
              key: ValueKey('nahw.sentence.${e.id}'),
              words: split.words,
              plain: true,
              marks: [for (var i = 0; i < split.words.length; i++) i == split.target ? LearnMark.selected : LearnMark.idle],
              roles: !checked
                  ? const {}
                  : {
                      ...nahwNoteRoles(split.words, e.explanation),
                      // "what is its i'rab": the right option names the role
                      if (split.target >= 0 && e.answerIndex >= 0 && e.answerIndex < e.options.length)
                        split.target: ?nahwRoleAt(e.options[e.answerIndex]),
                    },
            ),
          ],
          AppSpace.gapSm,
          LearnOptionList(
            options: e.options,
            marks: nahwPickMarks(e.options.length, response.choice, e.answerIndex, checked),
            onSelect: checked ? null : (i) => onChanged(response.withChoice(i)),
          ),
        ]);
      case 'fill':
        final answer = e.options.indexWhere((o) => nahwNorm(o) == nahwNorm('${e.answer['text']}'));
        final picked = response.choice;
        final typed = (response.text ?? '').trim();
        final shown = picked != null && picked < e.options.length ? e.options[picked] : (typed.isEmpty ? '___' : typed);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LearnPrompt(
            text: e.text.isEmpty ? e.title : e.text.replaceFirst('___', shown),
            caption: e.text.isEmpty ? null : e.title,
            icon: Icons.edit_note_rounded,
          ),
          AppSpace.gapSm,
          if (e.options.isEmpty)
            NahwTypedAnswer(key: ValueKey('nahw.fill.typed.${e.id}'), exerciseId: e.id, response: response, onChanged: checked ? null : onChanged)
          else
            LearnChoiceChips(
              keyPrefix: 'nahw.fill.${e.id}',
              options: e.options,
              marks: nahwPickMarks(e.options.length, picked, answer, checked),
              onSelect: checked ? null : (i) => onChanged(response.withChoice(i)),
            ),
        ]);
      case 'classify':
        if (!checked) return NahwSortBoard(key: ValueKey('nahw.sort.${e.id}'), exercise: e, response: response, onChanged: onChanged);
        final cats = e.categories;
        final want = e.answerItems;
        final items = e.items;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LearnPrompt(text: e.title, icon: Icons.category_rounded),
          AppSpace.gapSm,
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.xs),
            _ClassifyRow(
              key: ValueKey('nahw.classify.${e.id}.$i'),
              index: i,
              exerciseId: e.id,
              text: items[i],
              categories: [for (final c in cats) c.label],
              marks: nahwPickMarks(
                cats.length,
                i < response.items.length ? cats.indexWhere((c) => c.key == response.items[i]) : null,
                cats.indexWhere((c) => c.key == want[i]),
                checked,
              ),
            ),
          ],
        ]);
      case 'case_ending':
        return NahwCaseEndingView(exercise: e, response: response, onChanged: onChanged, checked: checked);
      case 'fix':
        return NahwFixView(key: ValueKey('nahw.fixview.${e.id}'), exercise: e, response: response, onChanged: onChanged, checked: checked);
    }
    return const SizedBox.shrink();
  }
}

class _ClassifyRow extends StatelessWidget {
  const _ClassifyRow({
    super.key,
    required this.index,
    required this.exerciseId,
    required this.text,
    required this.categories,
    required this.marks,
  });

  final int index;
  final int exerciseId;
  final String text;
  final List<String> categories;
  final List<LearnMark> marks;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: AppSpace.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(text, style: AppType.bodyStrong(context).copyWith(color: context.colors.textDark)),
        const SizedBox(height: AppSpace.xs),
        LearnChoiceChips(
          keyPrefix: 'nahw.classify.$exerciseId.$index',
          options: categories,
          marks: marks,
          // a screen reader hears "كتاب: اسم", not the same three category names on every row
          semanticsPrefix: text,
        ),
      ]),
    );
  }
}

/// The checked exercise's verdict line for a classify (how many of the items were sorted right).
String nahwPartText(NahwGrade g) => t('${g.score} من ${g.max} صحيحة', '${g.score} of ${g.max} right');

// ── a large piece: a word / an ending / a category's word ─────────────────────

/// One tappable piece drawn large (Arabic with harakat): [mark] colours it, [onTap] null = locked.
class NahwPiece extends StatelessWidget {
  const NahwPiece({
    super.key,
    required this.label,
    this.mark = LearnMark.idle,
    this.onTap,
    this.large = true,
    this.semanticsLabel,
    this.role,
    this.plain = false,
  });

  /// The word's grammatical role, as a small tag under it.
  final String? role;

  /// A word that is only read: no box of its own until it has a [mark] or a [role].
  final bool plain;

  final String label;
  final LearnMark mark;
  final VoidCallback? onTap;
  final bool large;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = nahwMarkStyle(context, mark);
    final tag = role;
    // a word with a role and no verdict wears the role's own colour
    final KitTone? tone = tag == null || mark != LearnMark.idle ? null : c.kit.accent(nahwRoleAccent(tag));
    final s = tone == null
        ? m
        : (fill: tone.tint, edge: tone.color, ink: appInkOn(context, c.textDark, tone.tint), glyph: null);
    final tagFill = tone?.ink ?? (mark == LearnMark.missed ? c.success : m.edge);
    final word = plain ? '' : _markWord(mark);
    final bare = plain && mark == LearnMark.idle && tag == null;
    final r = BorderRadius.circular(AppRadius.control);
    return Semantics(
      button: onTap != null,
      selected: mark == LearnMark.selected,
      label: [semanticsLabel ?? label, ?tag, if (word.isNotEmpty) word].join(', '),
      excludeSemantics: true,
      child: AppPressScale(
        enabled: onTap != null,
        child: Material(
          color: bare ? Colors.transparent : s.fill,
          shape: RoundedRectangleBorder(
            borderRadius: r,
            side: bare ? BorderSide.none : BorderSide(color: s.edge, width: mark == LearnMark.idle && tone == null ? AppBorder.hairline : AppBorder.strong),
          ),
          child: InkWell(
            borderRadius: r,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: AppTouch.min, minWidth: plain ? 0 : AppTouch.min),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: plain ? AppSpace.xs : AppSpace.md, vertical: AppSpace.xxs),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (s.glyph != null) ...[
                      Icon(s.glyph, size: AppIconSize.sm, color: s.edge),
                      const SizedBox(width: AppSpace.xxs),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        textDirection: TextDirection.rtl,
                        style: nahwArabicStyle(context, large: large).copyWith(color: s.ink),
                      ),
                    ),
                  ]),
                  if (tag != null) ...[NahwRoleTag(role: tag, fill: tagFill), const SizedBox(height: AppSpace.xxs)],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A role's name on its colour, under its word.
class NahwRoleTag extends StatelessWidget {
  const NahwRoleTag({super.key, required this.role, required this.fill});

  final String role;
  final Color fill;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs / 2),
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.chip)),
        child: Text(
          role,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: AppType.meta(context).copyWith(color: appInkOnFill(context, fill), fontWeight: FontWeight.w700, height: 1.5, fontFamilyFallback: AppFonts.fallback),
        ),
      );
}

/// The roles on a word board once it is checked: the asked role on the right word, "not …" on a wrong pick (Stu2Nahw
/// `checked=1`), and what the explanation names on the others.
Map<int, String> nahwCheckedRoles(NahwExercise e, int? picked) {
  final asked = nahwAskedRole(e.prompt);
  return {
    ...nahwNoteRoles(e.options, e.explanation),
    if (asked != null && e.answerIndex >= 0) e.answerIndex: asked,
    // Arabic in both languages, like the names of the roles
    if (asked != null && picked != null && picked != e.answerIndex) picked: 'ليس $asked',
  };
}

/// A gap with no choices: the word is typed, with the harakat row.
class NahwTypedAnswer extends StatefulWidget {
  const NahwTypedAnswer({super.key, required this.exerciseId, required this.response, this.onChanged});

  final int exerciseId;
  final NahwResponse response;
  final ValueChanged<NahwResponse>? onChanged;

  @override
  State<NahwTypedAnswer> createState() => _NahwTypedAnswerState();
}

class _NahwTypedAnswerState extends State<NahwTypedAnswer> {
  late final _text = TextEditingController(text: widget.response.text ?? '');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.onChanged == null
      ? const SizedBox.shrink()
      : NahwHarakatField(
          fieldKey: ValueKey('nahw.fill.${widget.exerciseId}.typed'),
          keyPrefix: 'nahw.fill.${widget.exerciseId}.haraka',
          controller: _text,
          label: t('اكتب الكلمة الناقصة', 'Write the missing word'),
          onChanged: (v) => widget.onChanged?.call(widget.response.withText(v)),
        );
}

/// "Where is the subject in the sentence: …?" whose options ARE the sentence's words in order: the question without
/// the sentence (it is drawn as the board), else null.
String? nahwWordChoice(NahwExercise e) {
  if (e.kind != 'choose' || e.options.length < 2) return null;
  // the sentence is in the Arabic question; an English one may be the question alone
  final at = e.prompt.indexOf(':');
  if (at < 0) return null;
  String bare(String s) => nahwNorm(s.replaceAll(RegExp(r'[.؟?!«»]'), ''), marks: false).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (bare(e.prompt.substring(at + 1)) != bare(e.options.join(' '))) return null;
  final cut = e.title.indexOf(':');
  if (cut < 0) return e.title;
  return '${e.title.substring(0, cut).trim()}${e.title == e.prompt ? '؟' : '?'}';
}

/// A sentence word by word on the warm board (Stu2Nahw step=ex): read only, or tapped ([onTap]) and marked.
class NahwWordBoard extends StatelessWidget {
  const NahwWordBoard({
    super.key,
    required this.words,
    this.marks = const [],
    this.roles = const {},
    this.onTap,
    this.plain = false,
    this.keyPrefix = 'nahw.board',
  });

  /// A word's index → its role, drawn under it.
  final Map<int, String> roles;

  /// Only read: the words stand on the board itself.
  final bool plain;

  final List<String> words;
  final List<LearnMark> marks;
  final ValueChanged<int>? onTap;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.md),
      decoration: BoxDecoration(
        color: c.kit.warmTone.tint.withValues(alpha: .4),
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Wrap(alignment: WrapAlignment.center, spacing: plain ? AppSpace.xxs : AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final (i, w) in words.indexed)
            NahwPiece(
              key: ValueKey('$keyPrefix.$i'),
              label: w,
              mark: i < marks.length ? marks[i] : LearnMark.idle,
              role: roles[i],
              plain: plain,
              onTap: onTap == null ? null : () => onTap!(i),
            ),
        ]),
      ),
    );
  }
}

// ── case_ending ───────────────────────────────────────────────────────────────

/// The sentence split around its target word: (before, the word, after); the word is empty when it is not found.
(String, String, String) nahwSplitTarget(String sentence, String word, List<String> options) {
  final words = sentence.split(RegExp(r'\s+'));
  final bare = nahwNorm(word.isNotEmpty ? word : (options.isEmpty ? '' : options.first), marks: false);
  if (bare.isEmpty) return (sentence, '', '');
  final i = words.indexWhere((w) => nahwNorm(w, marks: false) == bare);
  if (i < 0) return (sentence, '', '');
  return (words.take(i).join(' '), words[i], words.skip(i + 1).join(' '));
}

class NahwCaseEndingView extends StatelessWidget {
  const NahwCaseEndingView({super.key, required this.exercise, required this.response, required this.onChanged, this.checked = false});

  final NahwExercise exercise;
  final NahwResponse response;
  final ValueChanged<NahwResponse> onChanged;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final e = exercise;
    final c = context.colors;
    final picked = response.choice;
    final (before, word, after) = nahwSplitTarget(e.sentence, e.targetWord, e.options);
    final shown = picked != null && picked < e.options.length ? e.options[picked] : word;
    final style = nahwArabicStyle(context).copyWith(color: c.textDark);
    final role = checked && word.isNotEmpty ? nahwNoteRoles([word], e.explanation)[0] : null;
    final lit = checked
        ? nahwMarkStyle(context, picked == e.answerIndex ? LearnMark.correct : LearnMark.wrong)
        : nahwMarkStyle(context, LearnMark.selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LearnPrompt(text: e.title, icon: Icons.spellcheck_rounded),
      AppSpace.gapSm,
      AppCard(
        padding: AppSpace.card,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text.rich(
            key: ValueKey('nahw.case.sentence.${e.id}'),
            TextSpan(style: style, children: [
              if (word.isEmpty)
                TextSpan(text: e.sentence)
              else ...[
                if (before.isNotEmpty) TextSpan(text: '$before '),
                TextSpan(
                  text: shown,
                  style: style.copyWith(
                    color: lit.ink,
                    backgroundColor: lit.fill,
                    decoration: TextDecoration.underline,
                    decorationColor: lit.edge,
                    decorationThickness: 2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (after.isNotEmpty) TextSpan(text: ' $after'),
              ],
            ]),
            ),
            if (role != null) NahwRoleTag(role: '$word: $role', fill: c.kit.accent(nahwRoleAccent(role)).ink),
          ]),
        ),
      ),
      AppSpace.gapSm,
      Text(t('اختر الحركة الصحيحة لآخر الكلمة', 'Pick the right ending of the word'), style: AppType.meta(context)),
      AppSpace.gapXs,
      Directionality(
        textDirection: TextDirection.rtl,
        child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final (i, m) in nahwPickMarks(e.options.length, picked, e.answerIndex, checked).indexed)
            NahwPiece(
              key: ValueKey('nahw.case.${e.id}.$i'),
              label: e.options[i],
              mark: m,
              onTap: checked ? null : () => onChanged(response.withChoice(i)),
            ),
        ]),
      ),
    ]);
  }
}

// ── fix ───────────────────────────────────────────────────────────────────────

/// `fix`: tap the wrong word, then give its correct form (an option, or typed with the harakat row); or write the
/// whole sentence again. Holds the typing controllers; the answer lives in [response].
class NahwFixView extends StatefulWidget {
  const NahwFixView({super.key, required this.exercise, required this.response, required this.onChanged, this.checked = false});

  final NahwExercise exercise;
  final NahwResponse response;
  final ValueChanged<NahwResponse> onChanged;
  final bool checked;

  @override
  State<NahwFixView> createState() => _NahwFixViewState();
}

class _NahwFixViewState extends State<NahwFixView> {
  late final _word = TextEditingController(text: widget.response.choice == null ? widget.response.text ?? '' : '');
  late final _sentence = TextEditingController(text: widget.response.sentence ?? '');
  late bool _rebuild = (widget.response.sentence ?? '').isNotEmpty;

  NahwExercise get e => widget.exercise;
  NahwResponse get r => widget.response;

  @override
  void didUpdateWidget(NahwFixView old) {
    super.didUpdateWidget(old);
    // a new round (the response cleared) empties the fields
    if (r.text == null && r.sentence == null && r.wrongIndex == null) {
      if (_word.text.isNotEmpty) _word.clear();
      if (old.exercise.id != e.id) {
        _rebuild = false;
        if (_sentence.text.isNotEmpty) _sentence.clear();
      }
    }
  }

  @override
  void dispose() {
    _word.dispose();
    _sentence.dispose();
    super.dispose();
  }

  void _setRebuild(bool on) {
    setState(() => _rebuild = on);
    if (on) {
      if (_sentence.text.isEmpty) _sentence.text = e.sentence;
      widget.onChanged(r.withSentence(_sentence.text.trim() == e.sentence.trim() ? '' : _sentence.text));
    } else {
      widget.onChanged(const NahwResponse());
    }
  }

  @override
  Widget build(BuildContext context) {
    final checked = widget.checked;
    final words = e.words;
    final wrong = r.wrongIndex;
    final roles = checked ? nahwNoteRoles(words, e.explanation) : const <int, String>{};
    final g = checked ? nahwGrade(e, r) : null;
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LearnPrompt(
        text: e.title,
        caption: _rebuild
            ? t('اكتب الجملة صحيحة', 'Write the sentence correctly')
            : t('اضغط الكلمة الخطأ، ثم اكتبها صحيحة', 'Tap the wrong word, then write it correctly'),
        icon: Icons.build_circle_outlined,
      ),
      AppSpace.gapSm,
      if (!_rebuild || checked)
        AppCard(
          padding: AppSpace.card,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (var i = 0; i < words.length; i++)
                NahwPiece(
                  key: ValueKey('nahw.fix.${e.id}.word.$i'),
                  label: words[i],
                  large: false,
                  role: roles[i],
                  semanticsLabel: t('الكلمة ${i + 1}: ${words[i]}', 'Word ${i + 1}: ${words[i]}'),
                  mark: !checked
                      ? (i == wrong ? LearnMark.selected : LearnMark.idle)
                      : i == e.fixIndex
                          ? (g!.correct ? LearnMark.correct : LearnMark.missed)
                          : (i == wrong ? LearnMark.wrong : LearnMark.idle),
                  onTap: checked
                      ? null
                      : () {
                          _word.clear();
                          widget.onChanged(r.withWrong(i));
                        },
                ),
            ]),
          ),
        ),
      if (!checked && !_rebuild && wrong != null && wrong < words.length) ...[
        AppSpace.gapSm,
        Text(t('الصواب بدل «${words[wrong]}»', 'The right form of «${words[wrong]}»'), style: AppType.label(context)),
        AppSpace.gapXs,
        if (e.options.isNotEmpty)
          Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (var i = 0; i < e.options.length; i++)
                NahwPiece(
                  key: ValueKey('nahw.fix.${e.id}.option.$i'),
                  label: e.options[i],
                  large: false,
                  mark: r.choice == i ? LearnMark.selected : LearnMark.idle,
                  onTap: () => widget.onChanged(r.withChoice(i)),
                ),
            ]),
          )
        else
          NahwHarakatField(
            fieldKey: ValueKey('nahw.fix.${e.id}.typed'),
            keyPrefix: 'nahw.fix.${e.id}.haraka',
            controller: _word,
            label: t('اكتب الكلمة صحيحة بحركاتها', 'Write the word correctly, with its harakat'),
            onChanged: (v) => widget.onChanged(r.withText(v)),
          ),
      ],
      if (!checked && _rebuild)
        NahwHarakatField(
          fieldKey: ValueKey('nahw.fix.${e.id}.sentence'),
          keyPrefix: 'nahw.fix.${e.id}.haraka',
          controller: _sentence,
          maxLines: 3,
          label: t('الجملة صحيحة', 'The sentence, corrected'),
          onChanged: (v) => widget.onChanged(r.withSentence(v.trim() == e.sentence.trim() ? '' : v)),
        ),
      if (!checked) ...[
        AppSpace.gapXs,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.ghost(
            key: ValueKey('nahw.fix.${e.id}.mode'),
            label: _rebuild ? t('اختر الكلمة الخطأ بدلاً من ذلك', 'Tap the wrong word instead') : t('أعد كتابة الجملة كلها', 'Rewrite the whole sentence'),
            icon: _rebuild ? Icons.touch_app_rounded : Icons.edit_rounded,
            onPressed: () => _setRebuild(!_rebuild),
          ),
        ),
      ],
      if (checked) ...[
        AppSpace.gapSm,
        Container(
          key: ValueKey('nahw.fix.${e.id}.fixed'),
          padding: AppSpace.card,
          decoration: BoxDecoration(
            color: appTintOn(context, c.success),
            borderRadius: AppRadius.cardAll,
            border: Border.all(color: c.success, width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('الجملة الصحيحة', 'The correct sentence'), style: AppType.label(context)),
            Text(e.fixedSentence, textDirection: TextDirection.rtl, style: nahwArabicStyle(context, large: false).copyWith(color: c.textDark)),
          ]),
        ),
      ],
    ]);
  }
}

// ── classify: drag the words into their categories ─────────────────────────────

/// `classify` before the check: one card per category (a drop target) and the words still to sort. A word is
/// dragged (long press) onto a card, or tapped and then a card tapped (a mouse, a keyboard: Tab to the word, Enter,
/// Tab to the card, Enter; a screen reader the same). A sorted word is tapped to send it back.
class NahwSortBoard extends StatefulWidget {
  const NahwSortBoard({super.key, required this.exercise, required this.response, required this.onChanged});

  final NahwExercise exercise;
  final NahwResponse response;
  final ValueChanged<NahwResponse> onChanged;

  @override
  State<NahwSortBoard> createState() => _NahwSortBoardState();
}

class _NahwSortBoardState extends State<NahwSortBoard> {
  int? _picked;

  NahwExercise get e => widget.exercise;

  String? _at(int i) => i < widget.response.items.length ? widget.response.items[i] : null;

  void _place(int item, String key) {
    setState(() => _picked = null);
    widget.onChanged(widget.response.withItem(item, key, e.items.length));
  }

  void _back(int item) => widget.onChanged(widget.response.withoutItem(item, e.items.length));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = e.items;
    final cats = e.categories;
    final left = [for (var i = 0; i < items.length; i++) if (_at(i) == null) i];
    final off = appMotionOff(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LearnPrompt(
        text: e.title,
        caption: t('اسحب كل كلمة إلى قسمها، أو اضغطها ثم اضغط القسم', 'Drag each word to its group, or tap it and then the group'),
        icon: Icons.category_rounded,
      ),
      AppSpace.gapSm,
      LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 640 ? (cats.length >= 3 ? 3 : 2) : 1;
        final w = (box.maxWidth - (cols - 1) * AppSpace.sm) / cols;
        return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final cat in cats)
            SizedBox(
              width: w,
              child: DragTarget<int>(
                key: ValueKey('nahw.sort.${e.id}.cat.${cat.key}'),
                onWillAcceptWithDetails: (_) => true,
                onAcceptWithDetails: (d) => _place(d.data, cat.key),
                builder: (context, cand, rej) {
                  final hover = cand.isNotEmpty;
                  final inside = [for (var i = 0; i < items.length; i++) if (_at(i) == cat.key) i];
                  return Semantics(
                    button: _picked != null,
                    label: t('قسم ${cat.label}', 'Group ${cat.label}'),
                    child: Material(
                      color: hover || _picked != null ? c.primaryWash : c.cardBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.cardAll,
                        side: BorderSide(color: hover ? c.primary : c.divider, width: hover ? AppBorder.strong : AppBorder.hairline),
                      ),
                      child: InkWell(
                        key: ValueKey('nahw.sort.${e.id}.drop.${cat.key}'),
                        borderRadius: AppRadius.cardAll,
                        onTap: _picked == null ? null : () => _place(_picked!, cat.key),
                        child: AnimatedContainer(
                          duration: Duration(milliseconds: off ? 0 : 160),
                          constraints: const BoxConstraints(minHeight: AppTouch.primary + AppSpace.lg),
                          padding: AppSpace.card,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Text(cat.label, style: AppType.section(context)),
                            AppSpace.gapXs,
                            if (inside.isEmpty)
                              Text(_picked == null ? t('ضع الكلمات هنا', 'Put words here') : t('اضغط لوضع الكلمة هنا', 'Tap to put the word here'),
                                  style: AppType.meta(context))
                            else
                              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                                for (final i in inside)
                                  NahwPiece(
                                    key: ValueKey('nahw.sort.${e.id}.placed.$i'),
                                    label: items[i],
                                    large: false,
                                    mark: LearnMark.selected,
                                    semanticsLabel: t('${items[i]} في ${cat.label}، اضغط لإرجاعها', '${items[i]} in ${cat.label}, tap to take it back'),
                                    onTap: () => _back(i),
                                  ),
                              ]),
                          ]),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ]);
      }),
      AppSpace.gapSm,
      Container(
        padding: AppSpace.card,
        decoration: BoxDecoration(color: c.inputBg, borderRadius: AppRadius.cardAll),
        child: left.isEmpty
            ? Text(t('صنّفت كل الكلمات', 'Every word is sorted'), style: AppType.meta(context))
            : Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                for (final i in left)
                  LongPressDraggable<int>(
                    key: ValueKey('nahw.sort.${e.id}.word.$i'),
                    data: i,
                    delay: const Duration(milliseconds: 150),
                    feedback: Material(
                      color: Colors.transparent,
                      child: Directionality(
                        textDirection: Directionality.of(context),
                        child: NahwPiece(label: items[i], large: false, mark: LearnMark.selected),
                      ),
                    ),
                    childWhenDragging: Opacity(opacity: 0.3, child: NahwPiece(label: items[i], large: false)),
                    child: NahwPiece(
                      label: items[i],
                      large: false,
                      mark: _picked == i ? LearnMark.selected : LearnMark.idle,
                      onTap: () => setState(() => _picked = _picked == i ? null : i),
                    ),
                  ),
              ]),
      ),
    ]);
  }
}
