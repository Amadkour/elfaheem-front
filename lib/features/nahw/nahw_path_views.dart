// lib/features/nahw/nahw_path_views.dart — the parts of a Nahw lesson's path (V5 G8), over plain values:
//
//   NahwStagePath        the steps in a row: Explanation → Examples → Practice → Test (a skipped stage is not
//                        drawn). Each says done ✓ / open / locked 🔒 by icon AND words, with its stars; a tap opens it
//                        (a locked one says why)
//   NahwExamplesView     the worked examples: each exercise filled in with its answer marked and its explanation
//                        always shown; "Got it" finishes the stage
//   NahwLockedView       a locked stage: what opens it, and the button to the stage that does
//   NahwResultCard       the result card in three tiers (Stu2Nahw `step=result`, `state=mid|low`)
//   NahwStageResultView  after Practice / Test: the result card, then one card per exercise. A wrong one is open and shows
//                        the student's answer, the right answer and the explanation; a right one is folded (tap to
//                        read its explanation). Calm tones: success and the warning amber, never the error red
//   nahwAnswerText / nahwGivenText   the right answer / the student's answer as one line (pure)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show appMotionOff, AppInkRing, AppPopIn;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart';

import 'nahw_exercise_view.dart';
import 'nahw_lesson_parts.dart' show NahwHideButton;
import 'nahw_models.dart';
import 'nahw_roles.dart';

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
            AutoDirText(text, style: AppType.body(context).copyWith(color: c.textDark, height: 1.9, fontFamilyFallback: AppFonts.fallback)),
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

/// The three result tiers of Stu2Nahw `step=result`: all right (ممتاز!), passed (بداية حلوة), not yet (جرّب مرة ثانية).
enum NahwResultTier { high, mid, low }

NahwResultTier nahwResultTier(int score, int max) => max > 0 && score >= max
    ? NahwResultTier.high
    : nahwPassed(score, max)
        ? NahwResultTier.mid
        : NahwResultTier.low;

/// The result card (Stu2Nahw `step=result`, `state=mid|low`): the big ring with the percent, the tier's stamp, "3 of
/// 4 right" with a line, the save state, then the tier's forward button and the quiet way back. Every way out of the
/// old result screen stays: [onNext] (to the test / finished), [onReplay], [onDone], the save retry.
class NahwResultCard extends StatelessWidget {
  const NahwResultCard({
    super.key,
    required this.score,
    required this.max,
    this.saving = false,
    this.saveError,
    this.onRetrySave,
    this.note,
    this.badge,
    this.onReplay,
    this.onNext,
    this.nextLabel,
    this.onDone,
    this.points = 0,
    this.tier,
    this.head,
    this.message,
    this.againLabel,
    this.more = const [],
  });

  /// Points this round earned (0: none told, nothing is drawn).
  final int points;

  /// A level test's own verdict, stamp and line (null: the lesson's, from the score).
  final NahwResultTier? tier;
  final String? head, message;

  /// The words of [onReplay] (null: the tier's).
  final String? againLabel;

  /// More quiet buttons, before the way back.
  final List<Widget> more;

  final int score, max;
  final bool saving;
  final String? saveError;
  final VoidCallback? onRetrySave;
  final String? note;

  /// The badge this round has just earned.
  final Widget? badge;
  final VoidCallback? onReplay, onNext, onDone;
  final String? nextLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final tier = this.tier ?? nahwResultTier(score, max);
    final pct = max <= 0 ? 0 : (score * 100 / max).round();
    final tone = switch (tier) {
      NahwResultTier.high => kit.accent(AppAccent.mint),
      NahwResultTier.mid => kit.accent(AppAccent.sun),
      NahwResultTier.low => kit.hotTone,
    };
    final ink = tier == NahwResultTier.low ? appInk(context, c.danger) : appInkOn(context, tone.ink, c.cardBg);
    final (tierHead, tierLine) = switch (tier) {
      NahwResultTier.high => ('s7q_res_high'.tr, 's7q_res_high_msg'.tr),
      NahwResultTier.mid => ('s7q_res_mid'.tr, 's7q_res_mid_msg'.tr),
      NahwResultTier.low => ('s7q_res_low'.tr, 's7q_res_low_msg'.tr),
    };
    final head = this.head ?? tierHead, line = message ?? tierLine;
    final right = 's7q_res_right'.tr.replaceAll('{n}', appDigits('$score')).replaceAll('{t}', appDigits('$max'));
    // the forward button: all right → on (next / done); passed → practise again; not yet → try again
    final VoidCallback? primaryTap;
    final String primaryLabel;
    final Key primaryKey;
    if (tier == NahwResultTier.high || onReplay == null) {
      primaryTap = onNext ?? onDone;
      primaryLabel = onNext != null ? (nextLabel ?? t('التالي', 'Next')) : 's7q_res_back'.tr;
      primaryKey = ValueKey(onNext != null ? 'nahw.result.next' : 'learn.result.done');
    } else {
      primaryTap = onReplay;
      primaryLabel = againLabel ?? (tier == NahwResultTier.mid ? 's7q_res_again_mid'.tr : 's7q_res_low'.tr);
      primaryKey = const ValueKey('learn.result.replay');
    }
    final quiet = <Widget>[
      if (primaryTap != onNext && onNext != null)
        AppButton.ghost(key: const ValueKey('nahw.result.next'), label: nextLabel ?? t('التالي', 'Next'), onPressed: onNext),
      if (tier == NahwResultTier.high && onReplay != null)
        AppButton.ghost(label: againLabel ?? t('أعد المرحلة', 'Do this stage again'), icon: Icons.replay_rounded, onPressed: onReplay),
      ...more,
      if (primaryTap != onDone && onDone != null)
        AppButton.ghost(key: const ValueKey('learn.result.done'), label: 's7q_res_back'.tr, onPressed: onDone),
    ];
    return AppPopIn(
      child: AppCard(
        key: const ValueKey('nahw.result.card'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: AppSpace.sm),
          Center(
            child: AppInkRing(
              value: max <= 0 ? 0 : score / max,
              color: tone.color,
              track: tone.tint,
              size: AppDashSize.avatar * 2,
              stroke: AppSpace.md,
              center: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(appDigits('$pct%'),
                    key: const ValueKey('learn.result.score'),
                    maxLines: 1,
                    style: AppType.display(context).copyWith(color: c.textDark)),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Center(
            child: Semantics(
              header: true,
              child: Transform.rotate(angle: -0.03, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xxs),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.tile),
                  border: Border.all(color: ink, width: AppBorder.line),
                ),
                child: Text(head, textAlign: TextAlign.center, style: AppType.headline(context).copyWith(color: ink)),
              )),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text('$right $line', textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
          // Stu2Nahw step=result: the points and the new badge as two tags
          if (points > 0 || badge != null) ...[
            const SizedBox(height: AppSpace.sm),
            Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              if (points > 0)
                AppStatusBadge(
                  key: const ValueKey('nahw.result.points'),
                  accent: AppAccent.sun,
                  label: countText(points, ar1: '+نقطة واحدة', ar2: '+نقطتان', arFew: '+{n} نقاط', arMany: '+{n} نقطة', en1: '+1 point', en: '+{n} points'),
                ),
              ?badge,
            ]),
          ],
          if (note != null && note!.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xs),
            Text(note!, textAlign: TextAlign.center, style: AppType.meta(context)),
          ],
          if (saving) ...[
            const SizedBox(height: AppSpace.sm),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox.square(
                dimension: AppIconSize.sm,
                child: CircularProgressIndicator(strokeWidth: AppBorder.strong, color: c.primary),
              ),
              const SizedBox(width: AppSpace.xs),
              Flexible(child: Text(t('جارٍ حفظ النتيجة…', 'Saving your result…'), style: AppType.meta(context))),
            ]),
          ],
          if (saveError != null) ...[
            const SizedBox(height: AppSpace.sm),
            Text(saveError!, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.danger)),
            if (onRetrySave != null)
              Center(
                child: AppButton.ghost(
                  key: const ValueKey('learn.result.retry'),
                  label: t('أعد محاولة الحفظ', 'Try saving again'),
                  icon: Icons.refresh_rounded,
                  onPressed: onRetrySave,
                ),
              ),
          ],
          const SizedBox(height: AppSpace.md),
          if (primaryTap != null)
            AppButton.hot(key: primaryKey, label: primaryLabel, expand: true, onPressed: primaryTap),
          for (final q in quiet) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: Center(child: q)),
        ]),
      ),
    );
  }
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
    this.badge,
    this.onReplay,
    this.onNext,
    this.nextLabel,
    this.onDone,
    this.hero,
    this.card,
    this.after = const [],
    this.onHide,
    this.points = 0,
    this.onRuleOf,
  });

  /// "Review this rule" under a wrong answer, by its exercise id (null, or null for that id: not offered).
  final VoidCallback? Function(int exerciseId)? onRuleOf;

  /// The result card (null: the lesson's own), and what follows it before the answers (a test's rules).
  final NahwResultCard? card;
  final List<Widget> after;

  /// "Hide this question" under an answer, by its exercise id (null: not offered).
  final Future<void> Function(int exerciseId)? onHide;

  /// See [NahwResultCard.points].
  final int points;

  /// The lesson's hero the card rides up over (the page gives it).
  final Widget? hero;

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

  /// The badge this round has just earned.
  final Widget? badge;
  final VoidCallback? onReplay;

  /// The way forward (to the test, or the lesson finished); null = none yet.
  final VoidCallback? onNext;
  final String? nextLabel;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final e in exercises) e.id: e};
    final rows = <Widget>[
      card ?? NahwResultCard(
        score: score,
        max: max,
        saving: saving,
        saveError: saveError,
        onRetrySave: onRetrySave,
        note: note,
        badge: badge,
        onReplay: onReplay,
        onNext: onNext,
        nextLabel: nextLabel,
        onDone: onDone,
        points: points,
      ),
      for (final w in after) ...[AppSpace.gapMd, w],
      if (results.isNotEmpty) ...[
        AppSpace.gapLg,
        Text(t('إجاباتك واحدة واحدة', 'Your answers, one by one'), style: AppType.section(context)),
        AppSpace.gapSm,
      ],
      for (var i = 0; i < results.length; i++)
        if (byId[results[i].exerciseId] != null) ...[
          NahwResultTile(
            key: ValueKey('nahw.result.${results[i].exerciseId}'),
            number: i + 1,
            exercise: byId[results[i].exerciseId]!,
            result: results[i],
            response: responses[results[i].exerciseId],
            onHide: onHide == null || results[i].leftOut ? null : () => onHide!(results[i].exerciseId),
            onRule: results[i].graded && !results[i].correct ? onRuleOf?.call(results[i].exerciseId) : null,
          ),
          AppSpace.gapSm,
        ],
    ];
    final h = hero;
    if (h == null) return ListView(padding: AppSpace.card, children: rows);
    return ListView(padding: const EdgeInsets.only(bottom: AppSpace.xl), children: [
      AppHeroOverlap(
        hero: h,
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          child: AppWidthBox(
              width: AppWidth.reading, gutters: false, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows)),
        ),
      ),
    ]);
  }
}

/// One exercise's verdict: wrong = open with the student's answer, the right one and the explanation; right =
/// folded (tap to read why). Left out (the student hid it) = a neutral, folded card. No verdict (the question was changed meanwhile) = a neutral card that says so.
class NahwResultTile extends StatefulWidget {
  const NahwResultTile({super.key, required this.number, required this.exercise, required this.result, this.response, this.onHide, this.onRule});

  final Future<void> Function()? onHide;

  /// "Review this rule" (a wrong answer whose rule is known).
  final VoidCallback? onRule;
  final int number;
  final NahwExercise exercise;
  final NahwResult result;
  final NahwResponse? response;

  @override
  State<NahwResultTile> createState() => _NahwResultTileState();
}

class _NahwResultTileState extends State<NahwResultTile> {
  late bool _open = !widget.result.correct && !widget.result.leftOut;

  /// The server's verdict may replace the device's while the page is open.
  @override
  void didUpdateWidget(NahwResultTile old) {
    super.didUpdateWidget(old);
    if (old.result.correct != widget.result.correct) _open = !widget.result.correct && !widget.result.leftOut;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = widget.exercise;
    final r = widget.result;
    final tone = !r.graded ? c.primary : (r.correct ? c.success : c.warning);
    final answer = r.graded && (r.expected != null || e.answer.isNotEmpty) ? nahwAnswerText(e, r.expected) : '';
    final split = nahwSplitPrompt(e.title);
    final verdict = !r.graded
        ? (r.leftOut ? 'nh_left_out' : 'nh_no_verdict').tr
        : r.correct
            ? t('صحيح', 'Right')
            : (r.answered ? t('راجعه', 'Look again') : t('لم تُجب', 'Not answered'));
    final tint = appTintOn(context, tone);
    final ink = appInkOn(context, tone, tint);
    final given = nahwGivenText(e, widget.response);
    final why = r.leftOut ? '' : (r.explanation.trim().isNotEmpty ? r.explanation : e.explanation);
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
                    child: Icon(!r.graded ? Icons.info_outline_rounded : (r.correct ? Icons.check_rounded : Icons.lightbulb_outline_rounded), size: AppIconSize.sm, color: ink),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        '${appDigits(t('التمرين ${widget.number}', 'Exercise ${widget.number}'))} · ${_kindName(e.kind)} · $verdict',
                        style: AppType.meta(context),
                      ),
                      // a tall line: an ellipsis clips what stands outside the line box, harakat first
                      AutoDirText(split == null || !_open ? e.title.replaceAll('\n', ' ') : split.question,
                          maxLines: _open ? null : 1,
                          overflow: _open ? null : TextOverflow.ellipsis,
                          style: AppType.row(context).copyWith(height: 1.9, leadingDistribution: TextLeadingDistribution.even)),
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
                    if (!r.graded) ...[Text((r.leftOut ? 'nh_left_out_why' : 'nh_no_verdict_why').tr, style: AppType.body(context).copyWith(height: 1.7)), AppSpace.gapXs],
                    if (split != null) ...[
                      NahwWordBoard(
                        words: split.words,
                        plain: true,
                        marks: [for (var i = 0; i < split.words.length; i++) i == split.target ? LearnMark.selected : LearnMark.idle],
                        roles: r.graded ? nahwNoteRoles(split.words, why) : const {},
                      ),
                      AppSpace.gapSm,
                    ],
                    if (!r.correct && given.isNotEmpty) _Line(label: t('إجابتك', 'Your answer'), text: given),
                    if (!r.correct && answer.isNotEmpty) _Line(key: ValueKey('nahw.result.${e.id}.expected'), label: t('الإجابة الصحيحة', 'The right answer'), text: answer, strong: true),
                    if (why.trim().isNotEmpty) ...[
                      AppSpace.gapXs,
                      Container(
                        key: ValueKey('nahw.result.${e.id}.why'),
                        padding: AppSpace.card,
                        decoration: BoxDecoration(color: c.primaryWash, borderRadius: AppRadius.cardAll),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Text(t('الشرح', 'Explanation'), style: AppType.label(context).copyWith(color: c.textDark)),
                          AutoDirText(why, style: AppType.body(context).copyWith(color: c.textDark, height: 1.9, fontFamilyFallback: AppFonts.fallback)),
                        ]),
                      ),
                    ],
                    if (widget.onRule != null) ...[
                      AppSpace.gapXs,
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AppButton.ghost(
                          key: ValueKey('nahw.result.${e.id}.rule'),
                          label: 'nahw_learn_review_rule'.tr,
                          icon: Icons.menu_book_outlined,
                          size: AppButtonSize.sm,
                          onPressed: widget.onRule,
                        ),
                      ),
                    ],
                    if (widget.onHide != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: NahwHideButton(key: ValueKey('nahw.result.${e.id}.hide'), onPressed: widget.onHide),
                      ),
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
