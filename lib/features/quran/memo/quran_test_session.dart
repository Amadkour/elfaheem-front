// lib/features/quran/memo/quran_test_session.dart — a test of what was memorised, graded on the server.
//
//   QuranTestPage      [scope] given: draws at once (POST …/tests/draw); none: the student chooses first
//   QuranTestPicker    what to be tested on: what is due, today's, a plan, or surahs / pages / juz (plain values)
//   QuranTestSession   one question at a time (Back, Skip, "hide this question"), every answer in one request, then each
//                      question with its right answer. Look: Stu2Quran `mode=review` and `mode=done`
//
// The answers stay until the server took them: a lost answer is sent again with the same token (the cards move once), a
// token that died offers a new test. The token and a question's key are never read, shown or logged here. A question the
// student hid is sent without an answer, and the server leaves it out of `total`: the score shown is the server's.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate;
import 'package:flutter_education_app/features/hubs/question_report.dart';
import 'package:flutter_education_app/features/hubs/question_report_api.dart' show QuestionReportsApi;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/sources_page.dart' show QuranSourceLine;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'plan_text.dart';
import 'quran_question_view.dart';
import 'range_fields.dart';
import 'session_kit.dart';

/// How many questions the student may choose.
const List<int> kQuranTestCounts = [5, 10, 20];

Widget _hero() => AppHero(title: 'hub_q_test'.tr, subtitle: 'hub_q_test_sub'.tr, wipe: false);

class QuranTestPage extends StatefulWidget {
  const QuranTestPage({super.key, this.scope, this.learnedOnly, this.api});

  final QuranTestScope? scope;
  final bool? learnedOnly;
  final QuranHubApi? api;

  @override
  State<QuranTestPage> createState() => _QuranTestPageState();
}

class _QuranTestPageState extends State<QuranTestPage> {
  late final QuranHubApi _api = widget.api ?? QuranHubApi();
  late QuranTestScope? _scope = widget.scope;
  late bool? _learnedOnly = widget.learnedOnly;
  int? _count;
  QuranSurahIndex? _index;

  /// The chooser's: what is due, learned today, and the plans.
  QuranToday? _today;
  List<QuranMemoPlan> _plans = const [];
  QuranTestDraw? _test;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (!quranMemoUnavailable()) _load();
  }

  Future<void> _load() => _scope == null ? _loadChoices() : _draw();

  Future<void> _loadChoices() async {
    setState(() {
      _error = null;
      _today = null;
    });
    try {
      final index = _api.surahs()..ignore(), plans = _api.plans()..ignore();
      final t = await _api.today();
      final p = await plans;
      final i = await index;
      if (!mounted) return;
      setState(() {
        _today = t;
        _plans = p.items;
        _index = i;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _draw() async {
    setState(() {
      _error = null;
      _test = null;
    });
    try {
      // the names are only for the captions: without them the numbers stand there
      final index = _index == null ? _api.surahs().then<QuranSurahIndex?>((i) => i, onError: (Object _) => null) : null;
      final d = await _api.drawTest(_scope!, count: _count, learnedOnly: _learnedOnly);
      if (index != null) _index = await index;
      if (!mounted) return;
      setState(() {
        if (d.questions.isEmpty) {
          _error = const ApiException(statusCode: 409, code: 'quran_no_questions', message: '');
        } else {
          _test = d;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _choose() {
    _scope = null;
    _learnedOnly = null;
    _test = null;
    _loadChoices();
  }

  void _start(QuranTestScope scope, int count) {
    _scope = scope;
    _count = count;
    _draw();
  }

  @override
  Widget build(BuildContext context) {
    final e = _error, d = _test, t = _today, i = _index;
    final Widget body;
    if (!quranMemoUnavailable() && e != null && ApiException.from(e).code == 'quran_no_questions') {
      body = SdHeroList(hero: _hero(), children: [
        AppCard(
          child: AppEmpty(
            key: const ValueKey('quran.test.none'),
            icon: Icons.task_alt_rounded,
            title: 'hub_q_no_questions'.tr,
            message: apiErrorText(ApiException.from(e)),
            actionLabel: 'hub_q_test_other'.tr,
            onAction: _choose,
          ),
        ),
      ]);
    } else if (quranMemoUnavailable() || e != null) {
      body = QuranMemoFailure(error: quranMemoUnavailable() ? null : e, api: _api, title: 'hub_q_test'.tr, subtitle: 'hub_q_test_sub'.tr, onRetry: _load);
    } else if (d != null) {
      body = QuranTestSession(
        key: ValueKey(identityHashCode(d)),
        draw: d,
        surahName: quranNames(_index),
        submit: (answers) => _api.submitTest(d.token, answers),
        onAgain: _draw,
        onChoose: _choose,
        onLeave: () => Navigator.of(context).maybePop(),
        onRead: (p) => openQuranReader(context, p),
      );
    } else if (_scope == null && t != null && i != null) {
      body = QuranTestPicker(index: i, due: t.dueTotal, learnedToday: t.learnedToday, plans: _plans, onStart: _start);
    } else {
      body = const AppListSkeleton(items: 5);
    }
    return SdArea(
      area: AppArea.quran,
      child: BasePage(width: AppWidth.reading, appBar: ScreenAppBar(title: 'hub_q_test'.tr, helpPageId: 'quran.test'), child: SafeArea(child: body)),
    );
  }
}

class QuranTestPicker extends StatefulWidget {
  const QuranTestPicker({super.key, required this.index, required this.onStart, this.due = 0, this.learnedToday = 0, this.plans = const []});

  final QuranSurahIndex index;
  final int due, learnedToday;
  final List<QuranMemoPlan> plans;
  final void Function(QuranTestScope scope, int count) onStart;

  @override
  State<QuranTestPicker> createState() => _QuranTestPickerState();
}

class _QuranTestPickerState extends State<QuranTestPicker> {
  static const _range = 'range';
  late final _from = QuranRange(widget.index);

  /// What can be chosen: an id, its icon, its name, its line. Only what has something to ask about, and always the mushaf.
  List<(String, IconData, String, String)> get _choices => [
        if (widget.due > 0) ('due', Icons.event_repeat_rounded, 'hub_q_scope_due'.tr, quranDueText(widget.due)),
        if (widget.learnedToday > 0) ('today', Icons.today_rounded, 'hub_q_scope_today'.tr, quranAyatText(widget.learnedToday)),
        for (final p in widget.plans)
          if (p.ayatLearned > 0)
            (
              'plan.${p.id}',
              Icons.event_available_rounded,
              quranPlanTitle(p, quranNames(widget.index)),
              'hub_q_learned_of'.tr.replaceAll('{n}', appNumber(p.ayatLearned)).replaceAll('{t}', quranAyatText(p.ayatTotal)),
            ),
        (_range, Icons.menu_book_rounded, 'hub_q_scope_range'.tr, 'hub_q_scope_range_sub'.tr),
      ];
  late String _choice = _choices.first.$1;
  int _count = kQuranTestCounts[1];
  String? _error;

  @override
  void dispose() {
    _from.dispose();
    super.dispose();
  }

  void _start() {
    final bad = _choice == _range ? _from.check() : null;
    if (bad != null) {
      setState(() => _error = bad);
      return;
    }
    final r = _from.value;
    widget.onStart(
        switch (_choice) {
          'due' => const QuranTestScope.due(),
          'today' => const QuranTestScope.today(),
          _range => QuranTestScope.range(_from.scope, r!.$1, r.$2),
          final p => QuranTestScope.plan(int.parse(p.substring('plan.'.length))),
        },
        _count);
  }

  Widget _tile(BuildContext context, (String, IconData, String, String) x) {
    final c = context.colors;
    final k = c.kit, tone = AppAreaScope.of(context).tone;
    final (id, icon, title, sub) = x;
    final on = id == _choice;
    final r = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      selected: on,
      label: '$title، $sub',
      excludeSemantics: true,
      child: Material(
        color: on ? tone.tint : k.well,
        shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide(color: on ? tone.color : k.line, width: AppBorder.strong)),
        child: InkWell(
          key: ValueKey('quran.test.choice.$id'),
          borderRadius: r,
          onTap: () => setState(() {
            _choice = id;
            _error = null;
          }),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(children: [
              AppIconBox(icon: icon, tone: tone),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: AppType.tileTitle(context).copyWith(color: on ? appInkOn(context, c.textDark, tone.tint) : c.textDark)),
                  Text(sub, style: AppType.meta(context).copyWith(color: on ? appInkOn(context, c.textMedium, tone.tint) : c.textMedium)),
                ]),
              ),
              const SizedBox(width: AppSpace.xs),
              Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  size: AppIconSize.md, color: on ? appInkOn(context, tone.color, tone.tint) : c.textLight),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SdHeroList(hero: _hero(), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppFieldLabel('hub_q_test_what'.tr),
          for (final x in _choices) ...[_tile(context, x), const SizedBox(height: AppSpace.xs)],
          if (_choice == _range) ...[
            const SizedBox(height: AppSpace.xs),
            QuranRangeFields(id: 'quran.test', range: _from, onChanged: () => setState(() => _error = null)),
          ],
          const SizedBox(height: AppSpace.sm),
          AppFieldLabel('hub_q_test_count'.tr),
          AppTabs(
            key: const ValueKey('quran.test.count'),
            expand: true,
            index: kQuranTestCounts.indexOf(_count),
            onChanged: (i) => setState(() => _count = kQuranTestCounts[i]),
            items: [for (final n in kQuranTestCounts) AppTabItem(appDigits('$n'))],
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpace.sm),
            Semantics(liveRegion: true, child: AppBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!)),
          ],
          const SizedBox(height: AppSpace.lg),
          AppButton.hot(
            key: const ValueKey('quran.test.start'),
            label: 'hub_q_test_start'.tr,
            icon: Icons.play_arrow_rounded,
            size: AppButtonSize.lg,
            expand: true,
            onPressed: _start,
          ),
        ]),
      ),
    ]);
  }
}

// ── the round ────────────────────────────────────────────────────────────────

/// The codes after which this token can never be accepted: only a new test helps.
const _deadCodes = {'quran_test_expired', 'quran_bad_token'};

class QuranTestSession extends StatefulWidget {
  const QuranTestSession({
    super.key,
    required this.draw,
    required this.submit,
    required this.surahName,
    required this.onAgain,
    this.onChoose,
    this.onLeave,
    this.onRead,
    this.reports,
  });

  final QuranTestDraw draw;
  final Future<QuranTestResult> Function(Map<String, Object> answers) submit;
  final String Function(int surah) surahName;

  /// Another test of the same kind (also when this one's token died).
  final VoidCallback onAgain;
  final VoidCallback? onChoose, onLeave;
  final ValueChanged<QuranPlace>? onRead;

  /// Test seam: the hide sheet's calls.
  final QuestionReportsApi? reports;

  @override
  State<QuranTestSession> createState() => _QuranTestSessionState();
}

class _QuranTestSessionState extends State<QuranTestSession> {
  late final List<QuranTestQuestion> _all = widget.draw.questions;
  int _at = 0;
  final Map<int, Object> _answers = {};

  /// Hidden by the student: out of the round, no answer is sent.
  final Set<int> _hidden = {};
  QuranTestResult? _result;

  /// The answers are on their way, or a hide is not settled yet: nothing else may be sent.
  bool _busy = false;
  bool _dead = false;
  String? _error;

  List<int> get _live => [for (var i = 0; i < _all.length; i++) if (!_hidden.contains(i)) i];

  void _go(int step) {
    final live = _live, next = live.indexOf(_at) + step;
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
    _answers.remove(_at);
    _go(1);
  }

  Future<void> _send() async {
    if (_busy) return;
    final answers = {
      for (final i in _live)
        if (quranAnswered(_all[i], _answers[i])) _all[i].key: _answers[i]!,
    };
    if (answers.isEmpty) {
      setState(() {
        _at = _live.first;
        _error = 'hub_q_answer_one'.tr;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.submit(answers);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _result = r;
      });
    } catch (e) {
      if (!mounted) return;
      final x = ApiException.from(e);
      // the one answer the server could not read
      final bad = x.code == 'quran_bad_answer' ? _all.indexWhere((q) => q.key == x.detail['key']) : -1;
      setState(() {
        _busy = false;
        _error = quranCallError(e);
        _dead = _deadCodes.contains(x.code);
        if (bad >= 0 && !_hidden.contains(bad)) _at = bad;
      });
    }
  }

  Future<void> _hide(int i) async {
    if (_busy) return;
    setState(() => _busy = true);
    final h = await showHideQuestion(context, QuestionRef.quran(_all[i].key), api: widget.reports);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (h == null) return;
      for (var k = 0; k < _all.length; k++) {
        if (!h.refs.contains(_all[k].key)) continue;
        _hidden.add(k);
        if (_result == null) _answers.remove(k);
      }
      final live = _live;
      if (_result == null && live.isNotEmpty && _hidden.contains(_at)) _at = live.firstWhere((k) => k > _at, orElse: () => live.last);
    });
    if (_result == null && _live.isEmpty) widget.onAgain();
  }

  Widget _round(BuildContext context) {
    final c = context.colors;
    final live = _live, n = live.indexOf(_at), last = n == live.length - 1;
    final q = _all[_at];
    return SdHeroList(key: ValueKey('quran.q.$_at'), hero: _hero(), children: [
      AppCard(
        padding: AppSpace.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            children: [
              Text('hub_q_question_n'.tr.replaceAll('{n}', appDigits('${n + 1}')).replaceAll('{t}', appDigits('${live.length}')),
                  style: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
              AppStatusBadge(label: quranKindHint(q.kind), accent: AppAccent.grape, dense: true),
            ],
          ),
          AppSpace.gapSm,
          QuranSegments(index: n, total: live.length),
          AppSpace.gapMd,
          QuranQuestionView(
            key: ValueKey('quran.q.view.$_at'),
            question: q,
            answer: _answers[_at],
            surahName: widget.surahName,
            onChanged: _busy
                ? null
                : (a) => setState(() {
                      if (a == null) {
                        _answers.remove(_at);
                      } else {
                        _answers[_at] = a;
                      }
                      _error = null;
                    }),
          ),
          AppSpace.gapMd,
          if (_error != null) ...[
            Semantics(
              liveRegion: true,
              child: AppBanner(key: const ValueKey('quran.q.error'), icon: Icons.info_outline_rounded, color: c.warning, text: _error!),
            ),
            AppSpace.gapSm,
          ],
          AppButton.hot(
            key: const ValueKey('quran.q.next'),
            label: (last ? 'hub_q_test_finish' : 'hub_q_next').tr,
            trailingIcon: last ? Icons.flag_rounded : Icons.chevron_right_rounded,
            size: AppButtonSize.lg,
            expand: true,
            busy: _busy,
            onPressed: quranAnswered(q, _answers[_at]) && !_busy ? () => _go(1) : null,
          ),
          AppSpace.gapXs,
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, children: [
            if (n > 0)
              AppButton.ghost(
                  key: const ValueKey('quran.q.back'),
                  label: 'hub_q_prev'.tr,
                  icon: Icons.chevron_left_rounded,
                  size: AppButtonSize.sm,
                  onPressed: _busy ? null : () => _go(-1)),
            AppButton.ghost(key: const ValueKey('quran.q.skip'), label: 'hub_q_skip'.tr, size: AppButtonSize.sm, onPressed: _busy ? null : _skip),
            if (canHideQuestions(context))
              AppButton.ghost(
                  key: const ValueKey('quran.q.hide'),
                  label: 'hub_hide_title'.tr,
                  icon: Icons.visibility_off_outlined,
                  size: AppButtonSize.sm,
                  onPressed: _busy ? null : () => _hide(_at)),
          ]),
          QuranSourceLine(source: widget.draw.attribution),
        ]),
      ),
    ]);
  }

  Widget _results(BuildContext context, QuranTestResult r) {
    final byKey = {for (final x in r.results) x.key: x};
    final comesBack = r.results.any((x) => !x.right && x.cards.any((k) => k.moved));
    final canHide = canHideQuestions(context);
    return SdHeroList(key: const ValueKey('quran.result'), hero: _hero(), children: [
      QuranDoneCard(
        title: (r.total > 0 && r.score == r.total ? 'hub_q_res_all' : 'hub_q_res_done').tr,
        message: [
          'hub_q_res_score'.tr.replaceAll('{n}', appDigits('${r.score}')).replaceAll('{t}', appDigits('${r.total}')),
          if (comesBack) 'hub_q_res_back'.tr,
        ].join(' '),
        primaryLabel: 'hub_q_test_again'.tr,
        onPrimary: widget.onAgain,
        more: [
          Wrap(alignment: WrapAlignment.center, spacing: AppSpace.xs, children: [
            if (widget.onChoose != null)
              AppButton.ghost(key: const ValueKey('quran.result.choose'), label: 'hub_q_test_other'.tr, onPressed: widget.onChoose),
            if (widget.onLeave != null) AppButton.ghost(key: const ValueKey('quran.result.leave'), label: 'hub_q_leave'.tr, onPressed: widget.onLeave),
          ]),
        ],
      ),
      SdSection(
        title: 'hub_q_answers'.tr,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (final (i, q) in _all.indexed)
            // one hidden during the round stays as a line (left out, or without an answer over the server's limit); one
            // hidden here goes away
            if (!_hidden.contains(i) || byKey[q.key]?.skipped == true)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: QuranAnswerTile(
                  key: ValueKey('quran.result.$i'),
                  number: i + 1,
                  question: q,
                  surahName: widget.surahName,
                  result: byKey[q.key],
                  given: _answers[i],
                  onRead: widget.onRead,
                  onHide: canHide && !_hidden.contains(i) ? () => _hide(i) : null,
                ),
              ),
        ]),
      ),
      QuranSourceLine(source: r.attribution ?? widget.draw.attribution),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final Widget body;
    if (r != null) {
      body = _results(context, r);
    } else if (_dead || _live.isEmpty) {
      body = SdHeroList(hero: _hero(), children: [
        AppCard(
          child: AppEmpty(
            key: const ValueKey('quran.test.dead'),
            icon: Icons.refresh_rounded,
            title: 'hub_q_test_over'.tr,
            message: _error,
            actionLabel: 'hub_q_test_new'.tr,
            onAction: widget.onAgain,
            hot: true,
          ),
        ),
      ]);
    } else {
      body = _round(context);
    }
    return PopScope(
      canPop: r != null || _dead || _answers.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await appConfirm(context, message: 'hub_q_leave_ask'.tr, confirmLabel: 'hub_q_leave'.tr) && mounted) nav.pop();
      },
      child: quranFontGate(body),
    );
  }
}
