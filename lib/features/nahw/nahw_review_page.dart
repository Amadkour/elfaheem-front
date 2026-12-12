// lib/features/nahw/nahw_review_page.dart — the review of weak rules (hubs B5, kill switch `nahw.review`): the rules that
// are due, weakest first, and a short session on them (GET /me/nahw/review), or on one rule ("Practise"). Look: Stu2Quran
// 133. The list asks for the counts alone; questions are drawn only when a session starts. Needs the network.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/help/help_info_button.dart';
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'nahw_api.dart' show nahwErrorText;
import 'nahw_learn.dart';
import 'nahw_path_views.dart';
import 'nahw_session.dart';
import 'nahw_test_page.dart' show NahwOffView;

/// "3 rules to review".
String nahwDueText(int n) => countText(n,
    ar1: 'قاعدة واحدة للمراجعة',
    ar2: 'قاعدتان للمراجعة',
    arFew: '{n} قواعد للمراجعة',
    arMany: '{n} قاعدة للمراجعة',
    en1: '1 rule to review',
    en: '{n} rules to review');

class NahwReviewPage extends StatefulWidget {
  const NahwReviewPage({super.key, this.api});

  final NahwHubApi? api;

  @override
  State<NahwReviewPage> createState() => _NahwReviewPageState();
}

class _NahwReviewPageState extends State<NahwReviewPage> {
  late final NahwHubApi _api = widget.api ?? NahwHubApi();
  NahwReview? _list;
  String? _error;
  NahwHubDraw? _draw;

  /// The rule practised alone; null = the due ones.
  String? _rule;
  bool _busy = false;

  /// A drawn session waiting behind "Learn the rules", and the rules it is about.
  NahwHubDraw? _pending;
  List<String> _learnKeys = const [];

  Map<String, String> get _states => {for (final r in _list?.rules ?? const <NahwRule>[]) r.key: r.mastery.state};

  /// The rules a session asks about: the server's list, else the questions' own.
  static List<String> _keysOf(NahwHubDraw d, String? ruleKey) {
    if (d.ruleKeys.isNotEmpty) return d.ruleKeys;
    final keys = <String>{for (final q in d.questions) if (q.ruleKey != null && q.ruleKey!.isNotEmpty) q.ruleKey!};
    return keys.isEmpty && ruleKey != null ? [ruleKey] : keys.toList();
  }

  /// Each rule on its own request (a review's rules span levels); the ones that load are shown, none = fails.
  Future<List<NahwRule>> _loadRules() async {
    final got = await Future.wait([
      for (final k in _learnKeys) _api.rule(k).then<NahwRule?>((r) => r).catchError((Object _) => null),
    ]);
    final rules = [for (final r in got) ?r];
    if (rules.isEmpty) throw StateError('no rule loaded');
    return rules;
  }

  /// Read or skipped ([seen]), or nothing could be shown: the session starts.
  void _learned({bool seen = true}) {
    if (seen) NahwLearnMemory.markSeen(_learnKeys);
    setState(() {
      _draw = _pending;
      _pending = null;
    });
  }

  @override
  void initState() {
    super.initState();
    if (!nahwReviewOff()) _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final r = await _api.review(questions: false);
      if (mounted) setState(() => _list = r);
    } catch (e) {
      if (mounted) setState(() => _error = nahwErrorText(e));
    }
  }

  Future<void> _start([String? ruleKey]) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _rule = ruleKey;
    });
    try {
      final r = await _api.review(ruleKey: ruleKey);
      if (!mounted) return;
      final d = r.session;
      final states = {..._states, for (final x in r.rules) x.key: x.mastery.state};
      final ready = d == null || d.questions.isEmpty ? null : d;
      final keys = ready == null ? const <String>[] : _keysOf(ready, ruleKey);
      final learn = ready != null && nahwLearnWanted(keys, states);
      setState(() {
        _busy = false;
        _list = r;
        _learnKeys = keys;
        _pending = learn ? ready : null;
        _draw = learn ? null : ready;
      });
      if (_draw == null && _pending == null) showAppNotice((r.rules.isEmpty ? 'nh_rev_empty' : 'nh_rev_none').tr);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showAppNotice(nahwErrorText(e), error: true);
    }
  }

  void _backToList() {
    setState(() {
      _draw = null;
      _pending = null;
      _list = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _draw;
    final Widget body;
    if (nahwReviewOff()) {
      body = const NahwOffView();
    } else if (d != null) {
      body = NahwSession(
        key: ValueKey(d.token),
        test: false,
        draw: d,
        submit: (answers) => _api.submitReview(d.token, answers),
        hero: nahwReviewHero(null),
        card: (r) => nahwReviewCard(r, onMore: () => _start(), onList: _backToList, onLeave: () => Navigator.of(context).maybePop()),
        ruleTitles: {for (final r in _list?.rules ?? const <NahwRule>[]) r.key: r.title.text},
        onRestart: () => _start(_rule),
        onRule: (k) => nahwOpenRule(context, k, api: _api),
      );
    } else if (_pending != null) {
      body = NahwLearnStep(
        key: ValueKey('nahw.learn.${_pending!.token}'),
        load: _loadRules,
        kicker: 'nh_rev_title'.tr,
        states: _states,
        finishLabel: 'nahw_learn_start_review'.tr,
        onFinish: _learned,
        skipLabel: 'nahw_learn_skip_review'.tr,
        onSkip: _learned,
        onUnavailable: () => _learned(seen: false),
      );
    } else {
      body = NahwReviewView(review: _list, error: _error, busy: _busy, busyRule: _rule, onRetry: _load, onStart: _start);
    }
    return SdArea(
      area: AppArea.nahw,
      child: BasePage(width: AppWidth.reading, appBar: AppHeader(title: 'nh_rev_title'.tr, actions: const [HelpInfoButton(pageId: 'nahw.review')]), child: SafeArea(child: body)),
    );
  }
}

AppHero nahwReviewHero(NahwReviewCount? count) =>
    AppHero(title: 'nh_rev_title'.tr, subtitle: count != null && count.due > 0 ? nahwDueText(count.due) : 'nh_rev_sub'.tr, wipe: false);

/// A review's result: what is still due is the way on, else back to the list.
NahwResultCard nahwReviewCard(NahwHubResult r, {VoidCallback? onMore, VoidCallback? onList, VoidCallback? onLeave}) {
  final left = r.review?.due ?? 0;
  return NahwResultCard(
    score: r.score,
    max: r.maxScore,
    message: left > 0 ? 'nh_rev_left'.tr.replaceAll('{n}', nahwDueText(left)) : 'nh_rev_done'.tr,
    onNext: left > 0 ? onMore : onList,
    nextLabel: (left > 0 ? 'nh_rev_more' : 'nh_rev_list').tr,
    onDone: onLeave,
  );
}

/// The due rules (plain values): each with its state, its bar and "Practise"; Start reviews the weakest of them.
class NahwReviewView extends StatelessWidget {
  const NahwReviewView({super.key, required this.review, this.error, this.busy = false, this.busyRule, this.onRetry, this.onStart});

  /// null = loading.
  final NahwReview? review;
  final String? error;
  final bool busy;

  /// The rule whose session is being drawn (null with [busy]: all of them).
  final String? busyRule;
  final VoidCallback? onRetry;
  final void Function([String? ruleKey])? onStart;

  @override
  Widget build(BuildContext context) {
    final r = review;
    final at = r?.count.nextAt;
    final Widget card;
    if (r == null) {
      card = error != null ? AppErrorState(message: error, onRetry: onRetry) : const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero);
    } else if (r.rules.isEmpty) {
      card = AppEmpty(
        icon: Icons.task_alt_rounded,
        title: 'nh_rev_empty'.tr,
        message: at == null ? 'nh_rev_empty_msg'.tr : 'nh_rev_next'.tr.replaceAll('{d}', AppTime.date(at)),
        actionLabel: 's7q_res_back'.tr,
        onAction: () => Navigator.of(context).maybePop(),
      );
    } else {
      card = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, x) in r.rules.indexed) ...[
          if (i > 0) AppSpace.gapSm,
          _RuleRow(rule: x, busy: busy && busyRule == x.key, onTap: busy ? null : () => onStart?.call(x.key)),
        ],
        AppSpace.gapLg,
        AppButton.hot(
          key: const ValueKey('nahw.review.start'),
          label: 'nh_rev_start'.tr,
          icon: Icons.play_arrow_rounded,
          size: AppButtonSize.lg,
          expand: true,
          busy: busy && busyRule == null,
          onPressed: busy ? null : () => onStart?.call(),
        ),
      ]);
    }
    return SdHeroList(hero: nahwReviewHero(r?.count), children: [AppCard(child: card)]);
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.rule, this.busy = false, this.onTap});

  final NahwRule rule;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = rule.mastery;
    return Container(
      key: ValueKey('nahw.review.${rule.key}'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xxs,
          children: [
            Text(rule.title.text, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
            AppStatusBadge(label: nahwStateText(m.state), accent: nahwStateAccent(m.state)),
          ],
        ),
        if (rule.summary.trim().isNotEmpty)
          Text(rule.summary, textDirection: TextDirection.rtl, style: AppType.meta(context).copyWith(color: c.textMedium, height: 1.8, fontFamilyFallback: AppFonts.fallback)),
        Row(children: [
          Expanded(
            child: Semantics(
              label: appDigits('nh_mastery'.tr.replaceAll('{p}', '${m.percent}')),
              child: AppProgressBar(value: m.percent / 100, max: 1),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          AppButton.ghost(
            key: ValueKey('nahw.review.${rule.key}.go'),
            label: 'nh_rev_one'.tr,
            size: AppButtonSize.sm,
            busy: busy,
            onPressed: onTap,
          ),
        ]),
      ]),
    );
  }
}
