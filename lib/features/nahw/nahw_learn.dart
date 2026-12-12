// lib/features/nahw/nahw_learn.dart — "Learn the rules": the step that opens by itself before a level test and before a
// review session, and the rule's own page a wrong answer of a result opens ("Review this rule").
//
//   NahwLearnMemory   the rules already read in this app run, and the text size chosen
//   nahwLearnWanted   show the step or not, from what the caller already knows (no request): nothing to show when every
//                     rule is mastered or every rule was read in this run
//   NahwLearnStep     loads the rules, one rule per page (the lesson's own NahwReadingView: the explanation, the examples
//                     word by word, the common mistakes), "Rule 2 of 5", Previous / Next, ONE primary button on the last
//                     page and a quiet Skip on every page. A mastered rule is folded behind "Read it again". A load that
//                     fails, or rules with nothing to read, call `onUnavailable` and draw nothing: the test is never
//                     blocked
//   NahwLearnView     the same pages as plain values (the layout harness pumps it)
//   NahwRulePage      one rule on its own page (GET /nahw/rules/{key}), opened from a result
//
// The text is the admins' reviewed content exactly as stored: nothing here writes grammar.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'nahw_api.dart' show nahwErrorText;
import 'nahw_lesson_page.dart' show NahwReadingView, nahwFramed;
import 'nahw_models.dart';
import 'nahw_session.dart' show nahwStateAccent, nahwStateText;

/// What this app run remembers: the rules read (or skipped) in the step, and the reading size.
class NahwLearnMemory {
  NahwLearnMemory._();

  static final Set<String> _seen = {};

  /// An index into [kNahwLearnSizes].
  static int sizeStep = 0;

  static bool seenAll(Iterable<String> keys) => keys.isNotEmpty && keys.every(_seen.contains);

  static void markSeen(Iterable<String> keys) => _seen.addAll(keys);

  @visibleForTesting
  static void reset() {
    _seen.clear();
    sizeStep = 0;
  }
}

/// The reading sizes, as factors of the person's own text size.
const List<double> kNahwLearnSizes = [1, 1.15, 1.3];

/// Show the step for [keys]? [states]: a rule's key → its mastery state, as the path or the review already told it.
bool nahwLearnWanted(List<String> keys, Map<String, String> states) =>
    keys.isNotEmpty && !keys.every((k) => states[k] == 'mastered') && !NahwLearnMemory.seenAll(keys);

/// The rule as a lesson to read: its lessons' texts one after the other (the summary when none has one), its
/// examples and its common mistakes, exactly as the server sent them.
NahwLesson nahwRuleReading(NahwRule r) {
  final body = [for (final l in r.lessons) if (l.bodyAr.trim().isNotEmpty) l.bodyAr.trim()].join('\n');
  return NahwLesson(
    id: r.lessons.firstOrNull?.id ?? 0,
    levelId: r.lessons.firstOrNull?.levelId ?? 0,
    titleAr: r.title.ar,
    titleEn: r.title.en,
    bodyAr: body.isEmpty ? r.summary : body,
    extras: r.extras,
  );
}

/// Has something to read.
bool nahwRuleReadable(NahwRule r) => nahwRuleReading(r).bodyAr.trim().isNotEmpty || !r.extras.isEmpty;

bool _mastered(NahwRule r, Map<String, String> states) => r.mastery.state == 'mastered' || states[r.key] == 'mastered';

class NahwLearnStep extends StatefulWidget {
  const NahwLearnStep({
    super.key,
    required this.load,
    required this.finishLabel,
    required this.onFinish,
    this.onSkip,
    this.skipLabel,
    this.onUnavailable,
    this.kicker,
    this.states = const {},
    this.auto = true,
  });

  final Future<List<NahwRule>> Function() load;

  /// The last page's one primary button ("Start the test").
  final String finishLabel;
  final VoidCallback onFinish;

  /// The quiet link on every page (null: none).
  final VoidCallback? onSkip;
  final String? skipLabel;

  /// Nothing to show (the load failed, nothing to read, every rule mastered): the caller goes on. Null = the error
  /// is shown with a retry (a page the student asked for).
  final VoidCallback? onUnavailable;

  /// The hero's pill (the level's name).
  final String? kicker;
  final Map<String, String> states;

  /// The step opened by itself: every rule mastered = nothing shown.
  final bool auto;

  @override
  State<NahwLearnStep> createState() => _NahwLearnStepState();
}

class _NahwLearnStepState extends State<NahwLearnStep> {
  List<NahwRule>? _rules;
  String? _error;
  int _at = 0;
  final Set<String> _open = {};
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _away() {
    if (_gone) return;
    _gone = true;
    widget.onUnavailable?.call();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final all = await widget.load();
      if (!mounted) return;
      final rules = [for (final r in all) if (nahwRuleReadable(r)) r];
      if (widget.onUnavailable != null && (rules.isEmpty || (widget.auto && rules.every((r) => _mastered(r, widget.states))))) {
        _away();
        return;
      }
      setState(() => _rules = rules);
    } catch (e) {
      if (!mounted) return;
      if (widget.onUnavailable != null) {
        _away();
        return;
      }
      setState(() => _error = nahwErrorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rules = _rules;
    if (rules == null || rules.isEmpty) {
      final hero = AppHero(title: 'nahw_learn_title'.tr, kicker: widget.kicker, kickerPill: widget.kicker != null, wipe: false);
      return nahwFramed(
        hero,
        AppCard(
          padding: AppSpace.card,
          child: _error != null
              ? AppErrorState(message: _error, onRetry: _load)
              : rules != null
                  ? AppEmpty(icon: Icons.menu_book_outlined, title: 'nahw_learn_none'.tr)
                  : const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero),
        ),
      );
    }
    final at = _at.clamp(0, rules.length - 1);
    return NahwLearnView(
      key: ValueKey('nahw.learn.$at'),
      rules: rules,
      index: at,
      states: widget.states,
      kicker: widget.kicker,
      finishLabel: widget.finishLabel,
      skipLabel: widget.skipLabel,
      sizeStep: NahwLearnMemory.sizeStep,
      open: _open.contains(rules[at].key),
      onOpen: () => setState(() => _open.add(rules[at].key)),
      onSize: (s) => setState(() => NahwLearnMemory.sizeStep = s),
      onBack: at > 0 ? () => setState(() => _at = at - 1) : null,
      onNext: at + 1 < rules.length ? () => setState(() => _at = at + 1) : widget.onFinish,
      onSkip: widget.onSkip,
    );
  }
}

/// One page of the step (plain values): the rule [index] of [rules].
class NahwLearnView extends StatelessWidget {
  const NahwLearnView({
    super.key,
    required this.rules,
    required this.index,
    required this.finishLabel,
    required this.onNext,
    this.states = const {},
    this.kicker,
    this.skipLabel,
    this.sizeStep = 0,
    this.open = false,
    this.onOpen,
    this.onSize,
    this.onBack,
    this.onSkip,
  });

  final List<NahwRule> rules;
  final int index;
  final Map<String, String> states;
  final String? kicker;
  final String finishLabel;
  final String? skipLabel;
  final int sizeStep;

  /// A mastered rule unfolded.
  final bool open;
  final VoidCallback? onOpen;
  final ValueChanged<int>? onSize;
  final VoidCallback? onBack, onSkip;

  /// To the next rule, or (the last page) the way on.
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = rules[index];
    final last = index + 1 >= rules.length;
    final mastered = _mastered(r, states);
    final state = mastered ? 'mastered' : (states[r.key] ?? r.mastery.state);
    final reading = nahwRuleReading(r);
    final step = sizeStep.clamp(0, kNahwLearnSizes.length - 1);
    final hero = AppHero(
      title: r.title.text,
      kicker: kicker ?? 'nahw_learn_title'.tr,
      kickerPill: true,
      subtitle: r.summary.trim().isEmpty || reading.bodyAr == r.summary ? null : r.summary,
      wipe: false,
    );
    final count = appDigits('nahw_learn_count'.tr.replaceAll('{n}', '${index + 1}').replaceAll('{t}', '${rules.length}'));
    final top = AppCard(
      key: const ValueKey('nahw.learn.top'),
      padding: AppSpace.card,
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Semantics(liveRegion: true, child: Text(count, style: AppType.label(context).copyWith(color: c.textDark))),
              if (state != 'new') AppStatusBadge(label: nahwStateText(state), accent: nahwStateAccent(state)),
            ]),
            AppSpace.gapXs,
            AppProgressBar(value: (index + 1) / rules.length, max: 1),
          ]),
        ),
        const SizedBox(width: AppSpace.sm),
        AppIconButton(
          key: const ValueKey('nahw.learn.size.less'),
          icon: Icons.text_decrease_rounded,
          tooltip: 'hub_q_size_less'.tr,
          onPressed: step > 0 && onSize != null ? () => onSize!(step - 1) : null,
        ),
        AppIconButton(
          key: const ValueKey('nahw.learn.size.more'),
          icon: Icons.text_increase_rounded,
          tooltip: 'hub_q_size_more'.tr,
          onPressed: step < kNahwLearnSizes.length - 1 && onSize != null ? () => onSize!(step + 1) : null,
        ),
      ]),
    );
    final nextLabel = last ? finishLabel : 'nahw_learn_next'.tr;
    final nextIcon = last ? Icons.play_arrow_rounded : Icons.chevron_right_rounded;
    final back = onBack, skip = onSkip;
    final footer = back == null && skip == null
        ? null
        : Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            children: [
              if (back != null)
                AppButton.ghost(key: const ValueKey('nahw.learn.prev'), label: 'nahw_learn_prev'.tr, icon: Icons.chevron_left_rounded, onPressed: back)
              else
                const SizedBox.shrink(),
              if (skip != null) AppButton.link(key: const ValueKey('nahw.learn.skip'), label: skipLabel ?? 'nahw_learn_skip_test'.tr, onPressed: skip),
            ],
          );
    final Widget page;
    if (mastered && !open) {
      page = nahwFramed(
        hero,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          top,
          AppSpace.gapMd,
          AppCard(
            key: const ValueKey('nahw.learn.folded'),
            padding: AppSpace.card,
            child: AppEmpty(
              icon: Icons.task_alt_rounded,
              title: 'nahw_learn_mastered_title'.tr,
              message: 'nahw_learn_mastered_msg'.tr,
              actionLabel: 'nahw_learn_read_again'.tr,
              onAction: onOpen,
            ),
          ),
          AppSpace.gapLg,
          AppButton.hot(
            key: const ValueKey('nahw.start'),
            label: nextLabel,
            trailingIcon: nextIcon,
            size: AppButtonSize.lg,
            expand: true,
            onPressed: onNext,
          ),
          if (footer != null) ...[AppSpace.gapSm, footer],
        ]),
      );
    } else {
      page = NahwReadingView(
        lesson: reading,
        hero: hero,
        top: top,
        startLabel: nextLabel,
        startIcon: nextIcon,
        onStart: onNext,
        footer: footer,
      );
    }
    final mq = MediaQuery.of(context);
    return KeyedSubtree(
      key: const ValueKey('nahw.learn'),
      child: MediaQuery(
        data: mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(1) * kNahwLearnSizes[step])),
        child: page,
      ),
    );
  }
}

/// One rule on its own page (a result's "Review this rule"): the same view, its one button goes back.
class NahwRulePage extends StatelessWidget {
  const NahwRulePage({super.key, required this.ruleKey, this.band, this.api});

  final String ruleKey;
  final String? band;
  final NahwHubApi? api;

  @override
  Widget build(BuildContext context) {
    final hub = api ?? NahwHubApi();
    return SdArea(
      area: AppArea.nahw,
      child: BasePage(
        width: AppWidth.reading,
        appBar: AppHeader(title: 'nahw_learn_rule_title'.tr),
        child: SafeArea(
          child: Builder(
            builder: (context) => NahwLearnStep(
              load: () async => [await hub.rule(ruleKey, band: band)],
              finishLabel: 'nahw_learn_back'.tr,
              onFinish: () => Navigator.of(context).maybePop(),
              auto: false,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens [NahwRulePage].
void nahwOpenRule(BuildContext context, String ruleKey, {String? band, NahwHubApi? api}) => Navigator.of(context).push(
    MaterialPageRoute<void>(settings: RouteSettings(name: '/nahw/rules/$ruleKey'), builder: (_) => NahwRulePage(ruleKey: ruleKey, band: band, api: api)));
