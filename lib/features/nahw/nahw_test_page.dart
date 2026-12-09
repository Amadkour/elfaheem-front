// lib/features/nahw/nahw_test_page.dart — the test that opens the next level (hubs B5, kill switch `nahw.tests`). The page
// says what the test is, "Start" draws it (POST …/test/draw), the round and the answers are NahwSession's, and the result
// says passed or not, what opened, and which rules to review. Look: Stu2Nahw 139-143. Needs the network.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'nahw_api.dart' show nahwErrorText;
import 'nahw_learn.dart';
import 'nahw_lesson_page.dart' show nahwFramed;
import 'nahw_path_views.dart';
import 'nahw_session.dart';

/// "20 questions".
String nahwQuestionsText(int n) =>
    countText(n, ar1: 'سؤال واحد', ar2: 'سؤالان', arFew: '{n} أسئلة', arMany: '{n} سؤالًا', en1: '1 question', en: '{n} questions');

/// A grammar page that is switched off.
class NahwOffView extends StatelessWidget {
  const NahwOffView({super.key});

  @override
  Widget build(BuildContext context) => ListView(padding: AppSpace.card, children: [
        AppCard(
          child: AppEmpty(
            icon: Icons.pause_circle_outline_rounded,
            title: 'nh_off_title'.tr,
            message: 'nh_off_msg'.tr,
            actionLabel: 's7q_res_back'.tr,
            onAction: () => Navigator.of(context).maybePop(),
          ),
        ),
      ]);
}

class NahwTestPage extends StatefulWidget {
  const NahwTestPage({super.key, required this.level, this.band, this.api, this.onReview});

  final NahwPathLevel level;

  /// The path's stage.
  final String? band;
  final NahwHubApi? api;

  /// To the review of weak rules (null: switched off).
  final VoidCallback? onReview;

  @override
  State<NahwTestPage> createState() => _NahwTestPageState();
}

class _NahwTestPageState extends State<NahwTestPage> {
  late final NahwHubApi _api = widget.api ?? NahwHubApi();
  NahwHubDraw? _draw;
  bool _busy = false;
  String? _error;

  /// The level's rules before the test ("Learn the rules"), decided once from what the path told.
  late bool _learning = !nahwTestsOff() && nahwLearnWanted(_ruleKeys, _states);

  List<String> get _ruleKeys => [for (final r in widget.level.rules) r.key];

  Map<String, String> get _states => {for (final r in widget.level.rules) r.key: r.mastery.state};

  /// Read or skipped: the test is drawn at once. [start] false: the rules could not be shown, the intro stays.
  void _learned({bool start = true}) {
    if (start) NahwLearnMemory.markSeen(_ruleKeys);
    setState(() => _learning = false);
    if (start) _start();
  }

  Future<void> _start() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _draw = null;
    });
    try {
      final d = await _api.drawTest(widget.level.id, band: widget.band);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _draw = d.questions.isEmpty ? null : d;
        _error = d.questions.isEmpty ? 'nh_test_none'.tr : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = nahwErrorText(e);
      });
    }
  }

  NahwResultCard _card(NahwHubResult r) => nahwTestCard(
        r,
        onAgain: _start,
        onLeave: () => Navigator.of(context).maybePop(),
        onReview: nahwReviewOff() ? null : widget.onReview,
      );

  void _rule(String key) => nahwOpenRule(context, key, band: widget.band, api: _api);

  @override
  Widget build(BuildContext context) {
    final d = _draw;
    final hero = nahwTestHero(widget.level);
    final Widget body;
    if (nahwTestsOff()) {
      body = const NahwOffView();
    } else if (d != null) {
      body = NahwSession(
        key: ValueKey(d.token),
        draw: d,
        submit: (answers) => _api.submitTest(widget.level.id, d.token, answers, band: widget.band),
        hero: hero,
        card: _card,
        onRestart: _start,
        onRule: _rule,
      );
    } else if (_learning) {
      body = NahwLearnStep(
        load: () => _api.levelRules(widget.level.id, band: widget.band),
        kicker: widget.level.title.text,
        states: _states,
        finishLabel: 'nahw_learn_start_test'.tr,
        onFinish: _learned,
        skipLabel: 'nahw_learn_skip_test'.tr,
        onSkip: _learned,
        onUnavailable: () => _learned(start: false),
      );
    } else {
      body = NahwTestIntro(level: widget.level, hero: hero, busy: _busy, error: _error, onStart: _start);
    }
    return SdArea(
      area: AppArea.nahw,
      child: BasePage(width: AppWidth.reading, appBar: AppHeader(title: 'nh_test_title'.tr, actions: const [HelpInfoButton(pageId: 'nahw.test')]), child: SafeArea(child: body)),
    );
  }
}

AppHero nahwTestHero(NahwPathLevel level) =>
    AppHero(title: 'nh_test_title'.tr, kicker: level.title.text, kickerPill: true, wipe: false, subtitle: 'nh_test_sub'.tr);

/// The test's verdict: passed (and what opened) or the pass mark, then the way on.
NahwResultCard nahwTestCard(NahwHubResult r, {VoidCallback? onAgain, VoidCallback? onLeave, VoidCallback? onReview}) {
  final next = r.nextLevel;
  final opened = r.passed && next != null && !next.locked;
  final weak = r.rules.any((m) => m.after.due || m.after.state == 'weak');
  return NahwResultCard(
    score: r.score,
    max: r.maxScore,
    tier: r.passed ? NahwResultTier.high : NahwResultTier.low,
    head: (r.passed ? 'nh_test_passed' : 'nh_test_failed').tr,
    message: opened
        ? 'nh_test_opened'.tr.replaceAll('{l}', next.title.text)
        : r.passed
            ? (next == null ? 'nh_test_last' : 's7q_res_high_msg').tr
            : appDigits('nh_test_need'.tr.replaceAll('{p}', '${r.passPercent}')),
    againLabel: 'nh_test_again'.tr,
    onReplay: r.passed ? null : onAgain,
    onNext: opened ? onLeave : null,
    nextLabel: opened ? 'nh_test_go'.tr.replaceAll('{l}', next.title.text) : null,
    more: [
      if (weak && onReview != null) AppButton.ghost(key: const ValueKey('nahw.test.review'), label: 'nh_rev_weak'.tr, onPressed: onReview),
    ],
    onDone: opened ? null : onLeave,
  );
}

/// Before the test: how many questions, the pass mark, the best so far, and Start (plain values).
class NahwTestIntro extends StatelessWidget {
  const NahwTestIntro({super.key, required this.level, this.hero, this.busy = false, this.error, this.onStart});

  final NahwPathLevel level;
  final Widget? hero;
  final bool busy;
  final String? error;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final x = level.test;
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Row(children: [
            AppIconBox(icon: icon),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(text, style: AppType.bodyStrong(context).copyWith(height: 1.6))),
          ]),
        );
    return nahwFramed(
      hero,
      AppCard(
        padding: AppSpace.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          line(Icons.quiz_outlined, nahwQuestionsText(x.questions)),
          line(Icons.flag_outlined, appDigits('nh_test_pass'.tr.replaceAll('{p}', '${x.passPercent}'))),
          line(Icons.fact_check_outlined, 'nh_test_end'.tr),
          if (x.bestPercent != null) line(Icons.emoji_events_outlined, 'sd_nahw_best'.tr.replaceAll('{n}', appDigits('${x.bestPercent}'))),
          if (error != null) ...[
            Semantics(liveRegion: true, child: Text(error!, style: AppType.body(context).copyWith(color: c.danger))),
            AppSpace.gapSm,
          ],
          AppSpace.gapXs,
          AppButton.hot(
            key: const ValueKey('nahw.test.start'),
            label: (error == null ? 'nh_test_start' : 'nh_retry').tr,
            size: AppButtonSize.lg,
            expand: true,
            busy: busy,
            onPressed: busy ? null : onStart,
          ),
        ]),
      ),
    );
  }
}
