// lib/features/nahw/nahw_session.dart — a drawn set of questions the SERVER grades (hubs B5): the level test and the
// review of weak rules share this one round. One question at a time with the lesson's own widgets (no verdict and no
// answer is on the device), Back / Skip / "Hide this question", then every answer goes in one request and the result lists
// each question with the right answer and the explanation.
//
//   NahwSession          the round and its result. The answers stay until the server took them: a lost answer is sent again
//                        with the same token (the server counts it once); a token that died offers a new set
//   nahwHubRows          the result's rows (pure): a question with no verdict is "not counted" and one the student hid is "left
//                        out" (`excluded`), never wrong. No answer is sent for a hidden question; the total is the server's
//   NahwRuleMovesCard    how each rule moved
//   nahwStateText / nahwStateAccent   where the student stands on a rule
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/hubs/question_report.dart';

import 'nahw_api.dart' show nahwErrorText;
import 'nahw_lesson_page.dart' show NahwBus, NahwRoundView;
import 'nahw_models.dart';
import 'nahw_path_views.dart';

String nahwStateText(String state) => switch (state) {
      'weak' => 'nh_state_weak'.tr,
      'learning' => 'nh_state_learning'.tr,
      'mastered' => 'nh_state_mastered'.tr,
      _ => 'nh_state_new'.tr,
    };

AppAccent nahwStateAccent(String state) => switch (state) {
      'weak' => AppAccent.sun,
      'mastered' => AppAccent.mint,
      _ => AppAccent.sky,
    };

/// The drawn question [q] as the exercise of place [i]: its id is the place, because a lesson's exercise and a question of
/// the games bank may have the same number.
NahwExercise nahwHubExercise(NahwHubQuestion q, int i, {Object? expected, String explanation = ''}) {
  final e = q.toExercise(expected: expected, explanation: explanation);
  return NahwExercise(
    id: i + 1,
    kind: e.kind,
    prompt: e.prompt,
    promptEn: e.promptEn,
    data: e.data,
    answer: e.answer,
    explanation: e.explanation,
    stage: e.stage,
  );
}

/// The exercises with their right answers and a verdict each, in the order asked ([leave]: the places not shown).
({List<NahwExercise> exercises, List<NahwResult> results}) nahwHubRows(List<NahwHubQuestion> questions, NahwHubResult result,
    {Set<int> leave = const {}}) {
  final byKey = {for (final r in result.results) r.key: r};
  final exercises = <NahwExercise>[], results = <NahwResult>[];
  for (final (i, q) in questions.indexed) {
    final r = byKey[q.key], out = r?.excluded ?? false;
    if (leave.contains(i) && !out) continue;
    exercises.add(nahwHubExercise(q, i, expected: r?.expected, explanation: r?.explanation ?? ''));
    results.add(NahwResult(
      exerciseId: i + 1,
      kind: q.kind,
      answered: r?.answered ?? true,
      correct: r?.correct ?? false,
      graded: r != null && !out,
      leftOut: out,
      expected: r?.expected,
      explanation: r?.explanation ?? '',
    ));
  }
  return (exercises: exercises, results: results);
}

/// The codes after which this token can never be accepted: only a new set helps.
const _deadCodes = {'nahw_draw_expired', 'nahw_draw_changed', 'nahw_bad_token', 'nahw_bad_answers'};

class NahwSession extends StatefulWidget {
  const NahwSession({
    super.key,
    required this.draw,
    required this.submit,
    required this.hero,
    required this.card,
    required this.onRestart,
    this.test = true,
    this.ruleTitles = const {},
    this.onRule,
  });

  /// "Review this rule" under a wrong answer whose question names its rule (null: not offered).
  final ValueChanged<String>? onRule;

  final NahwHubDraw draw;
  final Future<NahwHubResult> Function(List<Map<String, dynamic>> answers) submit;

  /// The page's hero, over the questions and over the result.
  final Widget hero;

  /// The result card.
  final NahwResultCard Function(NahwHubResult result) card;

  /// A new set of questions (this one's token died, or every question was hidden).
  final VoidCallback onRestart;

  /// A level test, or a review (false): its words, and a skipped question does not count.
  final bool test;

  /// A rule's key → its name, for the pill over a question (a review).
  final Map<String, String> ruleTitles;

  @override
  State<NahwSession> createState() => _NahwSessionState();
}

class _NahwSessionState extends State<NahwSession> {
  late final List<NahwHubQuestion> _all = widget.draw.questions;

  /// The place in [_all] on screen.
  int _at = 0;
  final Map<int, NahwResponse> _responses = {};

  /// Hidden by the student.
  final Set<int> _hidden = {};
  NahwHubResult? _result;
  bool _busy = false;
  bool _dead = false;
  String? _error;

  List<int> get _live => [for (var i = 0; i < _all.length; i++) if (!_hidden.contains(i)) i];

  bool get _midRound => _result == null && !_dead && _responses.isNotEmpty;

  void _go(int step) {
    final live = _live;
    final next = live.indexOf(_at) + step;
    if (next >= live.length) {
      _send();
      return;
    }
    setState(() {
      _at = live[next < 0 ? 0 : next];
      _error = null;
    });
  }

  void _skip() {
    _responses.remove(_at);
    _go(1);
  }

  Future<void> _send() async {
    final answers = [
      for (var i = 0; i < _all.length; i++)
        if (_responses[i]?.complete(nahwHubExercise(_all[i], i)) ?? false) _all[i].answer(_responses[i]!),
    ];
    if (answers.isEmpty) {
      // the server takes no empty test
      setState(() {
        if (_live.isNotEmpty) _at = _live.first;
        _error = 'nh_answer_one'.tr;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.submit(answers);
      NahwBus.revision.value++;
      if (!mounted) return;
      setState(() {
        _busy = false;
        _result = r;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = nahwErrorText(e);
        _dead = _deadCodes.contains(ApiException.from(e).code);
      });
    }
  }

  Future<void> _hide(int i) async {
    final q = _all[i];
    final h = await showHideQuestion(context, QuestionRef(q.source, q.ref));
    if (h == null || !mounted) return;
    final gone = {for (var k = 0; k < _all.length; k++) if (_all[k].source == q.source && h.refs.contains(_all[k].ref)) k};
    setState(() {
      _hidden.addAll(gone);
      if (_result == null) _responses.removeWhere((k, _) => gone.contains(k));
      final live = _live;
      if (_result == null && live.isNotEmpty && _hidden.contains(_at)) _at = live.firstWhere((k) => k > _at, orElse: () => live.last);
    });
    if (_result != null || _live.isNotEmpty) return;
    // nothing left to ask
    widget.onRestart();
  }

  /// The rule of the question at place [i], from the result (else the drawn question), as "Review this rule".
  VoidCallback? _ruleAction(NahwHubResult r, int i) {
    if (i < 0 || i >= _all.length) return null;
    final q = _all[i];
    final key = r.results.where((a) => a.key == q.key).firstOrNull?.ruleKey ?? q.ruleKey;
    if (key == null || key.isEmpty) return null;
    return () => widget.onRule?.call(key);
  }

  Widget _body(BuildContext context) {
    final r = _result;
    final canHide = canHideQuestions(context);
    if (r != null) {
      final rows = nahwHubRows(_all, r, leave: _hidden);
      return NahwStageResultView(
        hero: widget.hero,
        stage: 'test',
        score: r.score,
        max: r.maxScore,
        exercises: rows.exercises,
        results: rows.results,
        responses: {for (final e in _responses.entries) e.key + 1: e.value},
        card: widget.card(r),
        after: [if (r.rules.isNotEmpty) NahwRuleMovesCard(rules: r.rules)],
        onHide: canHide ? (id) => _hide(id - 1) : null,
        onRuleOf: widget.onRule == null ? null : (id) => _ruleAction(r, id - 1),
      );
    }
    final live = _live;
    if (_dead || live.isEmpty) {
      return ListView(padding: AppSpace.card, children: [
        AppCard(
          child: _busy
              ? const AppListSkeleton(items: 3, padding: EdgeInsets.zero)
              : AppEmpty(
                  icon: Icons.refresh_rounded,
                  title: 'nh_dead_title'.tr,
                  message: _error,
                  actionLabel: _dead ? (widget.test ? 'nh_test_new' : 'nh_rev_new').tr : 'nh_retry'.tr,
                  onAction: _dead ? widget.onRestart : _send,
                  hot: true,
                ),
        ),
      ]);
    }
    final n = live.indexOf(_at);
    final q = _all[_at];
    return NahwRoundView(
      key: ValueKey('nahw.q.$_at'),
      hero: widget.hero,
      exercise: nahwHubExercise(q, _at),
      index: n,
      total: live.length,
      score: null,
      reveal: false,
      test: widget.test,
      segments: true,
      count: appDigits((widget.test ? 'nh_test_n' : 'nh_rev_n').tr.replaceAll('{n}', '${n + 1}').replaceAll('{t}', '${live.length}')),
      tag: widget.ruleTitles[q.ruleKey],
      busy: _busy,
      error: _error,
      response: _responses[_at] ?? const NahwResponse(),
      onChanged: (v) {
        if (!_busy) setState(() => _responses[_at] = v);
      },
      onNext: () => _go(1),
      onSkip: _skip,
      onBack: n > 0 ? () => _go(-1) : null,
      onHide: canHide ? () => _hide(_at) : null,
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_midRound,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final nav = Navigator.of(context);
          if (await appConfirm(context, message: 'nh_leave'.tr, confirmLabel: t('خروج', 'Leave')) && mounted) nav.pop();
        },
        child: _body(context),
      );
}

/// Each rule of a test or a review: its name, how many were right, where it stands now.
class NahwRuleMovesCard extends StatelessWidget {
  const NahwRuleMovesCard({super.key, required this.rules});

  final List<NahwRuleMove> rules;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('nahw.rules'),
      title: 'nh_rules_title'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, r) in rules.indexed) ...[
          if (i > 0) Divider(height: AppSpace.md, thickness: AppBorder.hairline, color: c.divider),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Row(children: [
              Expanded(
                flex: 2,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(r.title.text, style: AppType.row(context)),
                  Text(
                    's7q_res_right'.tr.replaceAll('{n}', appDigits('${r.correct}')).replaceAll('{t}', appDigits('${r.correct + r.wrong}')),
                    style: AppType.meta(context),
                  ),
                ]),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppStatusBadge(label: nahwStateText(r.after.state), accent: nahwStateAccent(r.after.state)),
                ),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}
