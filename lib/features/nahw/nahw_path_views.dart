// lib/features/nahw/nahw_path_views.dart — the parts of a Nahw lesson's path (V5 G8), over plain values:
//
//   NahwStagePath        the steps in a row: Explanation → Examples → Practice → Test (a skipped stage is not
//                        drawn). Each says done ✓ / open / locked 🔒 by icon AND words, with its stars; a tap opens it
//                        (a locked one says why)
//   NahwExamplesView     the worked examples: each exercise filled in with its answer marked and its explanation
//                        always shown; "Got it" finishes the stage
//   NahwLockedView       a locked stage: what opens it, and the button to the stage that does
//   NahwStageResultView  after Practice / Test: the score, then one card per exercise. A wrong one is open and shows
//                        the student's answer, the right answer and the explanation; a right one is folded (tap to
//                        read its explanation). Calm tones: success and the warning amber, never the error red
//   nahwAnswerText / nahwGivenText   the right answer / the student's answer as one line (pure)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show appMotionOff;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart';

import 'nahw_exercise_view.dart';
import 'nahw_models.dart';

/// The rail between two stage dots sits on the dots' centre line.
const double _railTop = AppTouch.min / 2 - AppBorder.strong / 2;

/// A step of the path: `explain` or a stage key.
const kNahwExplainStep = 'explain';

String nahwStepName(String key) => switch (key) {
      kNahwExplainStep => t('الشرح', 'Explanation'),
      'example' => t('أمثلة', 'Examples'),
      'practice' => t('تدريب', 'Practice'),
      'test' => t('اختبار', 'Test'),
      _ => key,
    };

/// Why [key] is locked, in the student's words.
String nahwLockedWhy(String key) => switch (key) {
      'practice' => t('يفتح التدريب بعد أن تمرّ على الأمثلة المحلولة.', 'Practice opens once you have gone through the worked examples.'),
      'test' => t('يفتح الاختبار بعد أن تنجح في التدريب (60% على الأقل).', 'The test opens once you pass the practice (60% or more).'),
      _ => t('أكمل المرحلة السابقة أولاً.', 'Finish the previous stage first.'),
    };

String nahwExampleCountText(int n) => countText(n,
    ar1: 'مثال واحد', ar2: 'مثالان', arFew: '$n أمثلة', arMany: '$n مثالاً', en1: '1 example', en: '$n examples');

// ── the path strip ─────────────────────────────────────────────────────────────

class NahwStagePath extends StatelessWidget {
  const NahwStagePath({super.key, required this.lesson, required this.current, this.onOpen});

  final NahwLesson lesson;

  /// The step on screen (`explain` or a stage key).
  final String current;

  /// A step tapped (locked ones too: the page says why).
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) {
    final stages = lesson.visibleStages;
    final steps = [kNahwExplainStep, for (final s in stages) s.key];
    final done = stages.where((s) => s.passed).length;
    return Semantics(
      container: true,
      label: t('مسار الدرس: ${done + 1} من ${steps.length}', 'Lesson path: step ${done + 1} of ${steps.length}'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: _railTop),
                child: Divider(
                  height: AppBorder.strong,
                  thickness: AppBorder.strong,
                  color: (i == 1 || stages[i - 2].passed) ? context.colors.success : context.colors.divider,
                ),
              ),
            ),
          Expanded(
            flex: 3,
            child: _Step(
              key: ValueKey('nahw.step.${steps[i]}'),
              index: i,
              count: steps.length,
              name: nahwStepName(steps[i]),
              stage: i == 0 ? null : stages[i - 1],
              current: steps[i] == current,
              onTap: onOpen == null ? null : () => onOpen!(steps[i]),
            ),
          ),
        ],
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({super.key, required this.index, required this.count, required this.name, this.stage, this.current = false, this.onTap});

  final int index, count;
  final String name;

  /// Null: the explanation step (always open).
  final NahwStage? stage;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = stage;
    final locked = s?.locked ?? false;
    final passed = s?.passed ?? false;
    final tone = passed ? c.success : (current ? c.primary : c.textLight);
    final fill = current ? c.primaryWash : (passed ? appTintOn(context, c.success) : c.cardBg);
    final state = locked
        ? t('مقفل', 'Locked')
        : passed
            ? t('مكتمل', 'Done')
            : current
                ? t('مفتوح الآن', 'Open now')
                : t('متاح', 'Open');
    return Semantics(
      button: onTap != null,
      selected: current,
      label: [
        t('الخطوة ${index + 1} من $count', 'Step ${index + 1} of $count'),
        name,
        state,
        if (s != null && s.key != 'example' && s.stars > 0) t('${s.stars} من 3 نجوم', '${s.stars} of 3 stars'),
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: AppRadius.cardAll,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: AppTouch.min - AppSpace.xs,
                height: AppTouch.min - AppSpace.xs,
                decoration: BoxDecoration(
                  color: fill,
                  shape: BoxShape.circle,
                  border: Border.all(color: tone, width: current ? AppBorder.strong : AppBorder.hairline),
                ),
                child: Icon(
                  locked
                      ? Icons.lock_outline_rounded
                      : passed
                          ? Icons.check_rounded
                          : switch (s?.key) {
                              null => Icons.auto_stories_rounded,
                              'example' => Icons.lightbulb_outline_rounded,
                              'practice' => Icons.edit_note_rounded,
                              _ => Icons.flag_rounded,
                            },
                  size: AppIconSize.md,
                  color: locked ? c.textLight : tone,
                ),
              ),
              const SizedBox(height: AppSpace.xxs),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  maxLines: 1,
                  style: AppType.meta(context).copyWith(
                    color: current ? c.textDark : c.textMedium,
                    fontWeight: current ? FontWeight.w700 : null,
                  ),
                ),
              ),
              if (s != null && s.key != 'example' && (s.passed || s.stars > 0))
                FittedBox(fit: BoxFit.scaleDown, child: LearnStars(stars: s.stars, size: AppIconSize.sm)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── worked examples ────────────────────────────────────────────────────────────

class NahwExamplesView extends StatelessWidget {
  const NahwExamplesView({super.key, required this.exercises, this.onDone, this.busy = false, this.error, this.passed = false});

  final List<NahwExercise> exercises;
  final VoidCallback? onDone;
  final bool busy;
  final String? error;

  /// Already finished (the button then only moves on).
  final bool passed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(padding: AppSpace.card, children: [
      Text(t('أمثلة محلولة', 'Worked examples'), style: AppType.section(context)),
      AppSpace.gapXs,
      Text(
        t('اقرأ كل مثال وإجابته وسببها، ثم ابدأ التدريب.', 'Read each example, its answer and why, then start the practice.'),
        style: AppType.meta(context),
      ),
      AppSpace.gapMd,
      for (var i = 0; i < exercises.length; i++) ...[
        AppCard(
          key: ValueKey('nahw.example.${exercises[i].id}'),
          padding: AppSpace.card,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppStatusBadge(label: t('مثال ${i + 1}', 'Example ${i + 1}'), tone: AppTone.info, dense: true),
            AppSpace.gapSm,
            NahwExerciseView(
              exercise: exercises[i],
              response: nahwWorkedResponse(exercises[i]),
              checked: true,
              onChanged: (_) {},
            ),
            if (exercises[i].explanation.trim().isNotEmpty) ...[
              AppSpace.gapSm,
              _Why(text: exercises[i].explanation),
            ],
          ]),
        ),
        AppSpace.gapMd,
      ],
      if (error != null) ...[
        Semantics(liveRegion: true, child: Text(error!, style: AppType.body(context).copyWith(color: c.danger))),
        AppSpace.gapSm,
      ],
      AppButton.primary(
        key: const ValueKey('nahw.example.done'),
        label: passed ? t('إلى التدريب', 'On to the practice') : t('فهمت، إلى التدريب', 'Got it — on to the practice'),
        icon: Icons.arrow_forward_rounded,
        expand: true,
        busy: busy,
        onPressed: busy ? null : onDone,
      ),
    ]);
  }
}

/// The explanation box: a lightbulb, "Why", the text.
class _Why extends StatelessWidget {
  const _Why({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: AppSpace.card,
      decoration: BoxDecoration(color: c.primaryWash, borderRadius: AppRadius.cardAll),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.lightbulb_outline_rounded, size: AppIconSize.md, color: c.primary),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('لماذا؟', 'Why?'), style: AppType.label(context).copyWith(color: c.textDark)),
            AutoDirText(text, style: AppType.body(context).copyWith(color: c.textDark, height: 1.8)),
          ]),
        ),
      ]),
    );
  }
}

// ── a locked stage ─────────────────────────────────────────────────────────────

class NahwLockedView extends StatelessWidget {
  const NahwLockedView({super.key, required this.stage, this.onGo, this.goLabel});

  /// The locked stage's key.
  final String stage;
  final VoidCallback? onGo;
  final String? goLabel;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: AppSpace.card, children: [
      AppEmpty(
        icon: Icons.lock_outline_rounded,
        title: t('${nahwStepName(stage)} مقفل الآن', '${nahwStepName(stage)} is locked for now'),
        message: nahwLockedWhy(stage),
        actionLabel: onGo == null ? null : goLabel,
        onAction: onGo,
      ),
    ]);
  }
}

// ── after a stage ──────────────────────────────────────────────────────────────

String _kindName(String kind) => switch (kind) {
      'choose' => t('اختيار', 'Choice'),
      'fill' => t('أكمل', 'Fill the gap'),
      'classify' => t('صنّف', 'Classify'),
      'case_ending' => t('ضبط آخر الكلمة', 'Word ending'),
      'fix' => t('صحّح الخطأ', 'Fix the mistake'),
      _ => kind,
    };

Map<String, dynamic> _asMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};

String _sep() => t('، ', ', ');

/// The right answer of [e] as one line, from the server's `expected` (or the exercise's own answer).
String nahwAnswerText(NahwExercise e, [Object? expected]) {
  final x = _asMap(expected ?? nahwExpected(e));
  switch (e.kind) {
    case 'choose':
    case 'case_ending':
      final i = x['index'] is num ? (x['index'] as num).toInt() : e.answerIndex;
      final text = '${x['text'] ?? ''}'.trim();
      return text.isNotEmpty ? text : (i >= 0 && i < e.options.length ? e.options[i] : '');
    case 'fill':
      return '${x['text'] ?? e.answer['text'] ?? ''}';
    case 'classify':
      final want = x['items'] is List ? [for (final k in x['items'] as List) '$k'] : e.answerItems;
      return _sorted(e, want);
    case 'fix':
      final s = '${x['sentence'] ?? ''}'.trim();
      return s.isNotEmpty ? s : e.fixedSentence;
  }
  return '';
}

String _sorted(NahwExercise e, List<String?> keys) {
  final cats = e.categories;
  final items = e.items;
  return [
    for (var i = 0; i < items.length && i < keys.length; i++)
      // a colon, not an arrow: the line is drawn in the content's direction, which may not be the app's
      if (keys[i] != null) '${items[i]}: ${cats.where((c) => c.key == keys[i]).firstOrNull?.label ?? keys[i]}',
  ].join(_sep());
}

/// "the wrong word, fixed as …" in words: an arrow would point the wrong way in one of the two directions.
String nahwFixGivenText(String word, String fixed) => t('$word، صوابها: $fixed', '$word, corrected to: $fixed');

/// What the student answered on [e], as one line (empty = nothing).
String nahwGivenText(NahwExercise e, NahwResponse? r) {
  if (r == null) return '';
  switch (e.kind) {
    case 'choose':
    case 'case_ending':
      final i = r.choice;
      return i != null && i < e.options.length ? e.options[i] : (r.text ?? '');
    case 'fill':
      final i = r.choice;
      return i != null && i < e.options.length ? e.options[i] : (r.text ?? '').trim();
    case 'classify':
      return _sorted(e, r.items);
    case 'fix':
      if ((r.sentence ?? '').trim().isNotEmpty) return r.sentence!.trim();
      final w = r.wrongIndex;
      if (w == null || w >= e.words.length) return '';
      return nahwFixGivenText(e.words[w], r.fixGiven(e));
  }
  return '';
}

class NahwStageResultView extends StatelessWidget {
  const NahwStageResultView({
    super.key,
    required this.stage,
    required this.score,
    required this.max,
    required this.exercises,
    required this.results,
    required this.responses,
    this.stars,
    this.saving = false,
    this.saveError,
    this.onRetrySave,
    this.note,
    this.onReplay,
    this.onNext,
    this.nextLabel,
    this.onDone,
  });

  /// `practice` | `test`.
  final String stage;
  final int score, max;
  final int? stars;
  final List<NahwExercise> exercises;
  final List<NahwResult> results;
  final Map<int, NahwResponse> responses;
  final bool saving;
  final String? saveError;
  final VoidCallback? onRetrySave;
  final String? note;
  final VoidCallback? onReplay;

  /// The way forward (to the test, or the lesson finished); null = none yet.
  final VoidCallback? onNext;
  final String? nextLabel;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final e in exercises) e.id: e};
    final passed = nahwPassed(score, max);
    return ListView(padding: AppSpace.card, children: [
      LearnResultView(
        score: score,
        max: max,
        stars: stars,
        title: passed
            ? (stage == 'test' ? t('نجحت في الاختبار', 'You passed the test') : t('نجحت في التدريب', 'You passed the practice'))
            : t('اقتربت، راجع الشرح وحاول مرة أخرى', 'Nearly there: read the explanations and try again'),
        saving: saving,
        saveError: saveError,
        onRetrySave: onRetrySave,
        note: note,
        onReplay: passed ? null : onReplay,
        replayLabel: t('حاول مرة أخرى', 'Try again'),
        onDone: onNext == null ? onDone : null,
      ),
      if (onNext != null) ...[
        AppSpace.gapSm,
        AppButton.primary(
          key: const ValueKey('nahw.result.next'),
          label: nextLabel ?? t('التالي', 'Next'),
          icon: Icons.arrow_forward_rounded,
          expand: true,
          onPressed: onNext,
        ),
        if (passed && onReplay != null)
          Align(
            child: AppButton.ghost(label: t('أعد المرحلة', 'Do this stage again'), icon: Icons.replay_rounded, onPressed: onReplay),
          ),
      ],
      AppSpace.gapLg,
      Text(t('إجاباتك واحدة واحدة', 'Your answers, one by one'), style: AppType.section(context)),
      AppSpace.gapSm,
      for (var i = 0; i < results.length; i++)
        if (byId[results[i].exerciseId] != null) ...[
          NahwResultTile(
            key: ValueKey('nahw.result.${results[i].exerciseId}'),
            number: i + 1,
            exercise: byId[results[i].exerciseId]!,
            result: results[i],
            response: responses[results[i].exerciseId],
          ),
          AppSpace.gapSm,
        ],
    ]);
  }
}

/// One exercise's verdict: wrong = open with the student's answer, the right one and the explanation; right =
/// folded (tap to read why).
class NahwResultTile extends StatefulWidget {
  const NahwResultTile({super.key, required this.number, required this.exercise, required this.result, this.response});

  final int number;
  final NahwExercise exercise;
  final NahwResult result;
  final NahwResponse? response;

  @override
  State<NahwResultTile> createState() => _NahwResultTileState();
}

class _NahwResultTileState extends State<NahwResultTile> {
  late bool _open = !widget.result.correct;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = widget.exercise;
    final r = widget.result;
    final tone = r.correct ? c.success : c.warning;
    final tint = appTintOn(context, tone);
    final ink = appInkOn(context, tone, tint);
    final given = nahwGivenText(e, widget.response);
    final why = r.explanation.trim().isNotEmpty ? r.explanation : e.explanation;
    final off = appMotionOff(context);
    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: tone, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            key: ValueKey('nahw.result.${e.id}.toggle'),
            borderRadius: AppRadius.cardAll,
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: AppSpace.card,
                child: Row(children: [
                  Container(
                    width: AppIconSize.xl,
                    height: AppIconSize.xl,
                    decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                    child: Icon(r.correct ? Icons.check_rounded : Icons.lightbulb_outline_rounded, size: AppIconSize.sm, color: ink),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        '${t('التمرين ${widget.number}', 'Exercise ${widget.number}')} · ${_kindName(e.kind)} · ${r.correct ? t('صحيح', 'Right') : (r.answered ? t('راجعه', 'Look again') : t('لم تُجب', 'Not answered'))}',
                        style: AppType.meta(context),
                      ),
                      Text(e.title, maxLines: _open ? 4 : 1, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
                    ]),
                  ),
                  Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: c.textMedium),
                ]),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: Duration(milliseconds: off ? 0 : 180),
          alignment: AlignmentDirectional.topStart,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!r.correct && given.isNotEmpty) _Line(label: t('إجابتك', 'Your answer'), text: given),
                    if (!r.correct) _Line(key: ValueKey('nahw.result.${e.id}.expected'), label: t('الإجابة الصحيحة', 'The right answer'), text: nahwAnswerText(e, r.expected), strong: true),
                    if (why.trim().isNotEmpty) ...[
                      AppSpace.gapXs,
                      Container(
                        key: ValueKey('nahw.result.${e.id}.why'),
                        padding: AppSpace.card,
                        decoration: BoxDecoration(color: c.primaryWash, borderRadius: AppRadius.cardAll),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text(t('الشرح', 'Explanation'), style: AppType.label(context).copyWith(color: c.textDark)),
                          AutoDirText(why, style: AppType.body(context).copyWith(color: c.textDark, height: 1.8)),
                        ]),
                      ),
                    ],
                  ]),
                ),
        ),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({super.key, required this.label, required this.text, this.strong = false});

  final String label, text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: AppType.meta(context)),
        Text(
          text,
          textDirection: TextDirection.rtl,
          style: nahwArabicStyle(context, large: false).copyWith(color: strong ? c.textDark : c.textMedium, fontWeight: strong ? FontWeight.w700 : null),
        ),
      ]),
    );
  }
}
