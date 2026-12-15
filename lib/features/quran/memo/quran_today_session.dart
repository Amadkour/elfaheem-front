// lib/features/quran/memo/quran_today_session.dart — today's ayat: what each running plan asks for today, then what is due.
//
//   QuranTodayPage      GET /me/quran/today; one plan ([planId]) or every active one
//   QuranTodayView      plain values. Look: Stu2Quran `screen=daily`
//   QuranMemoSession    the new ayat in short passages ([quranPassages]), each in steps (memo_steps.dart): with a reciter
//                       repeat after me, read with me, fill the gaps; then some words hidden, most hidden, from memory
//                       (a tap shows an ayah to check it). Without a reciter the first three are one "read it aloud".
//                       "I memorised it" is POST …/today/learned for that passage, so leaving half way keeps what was
//                       finished
//
// The text is games/paths' MemorizeView, led by parameters: hiding only makes a word's ink transparent.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/games/bases/stage_kit.dart' show quranFontGate;
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/paths/memorize_stage.dart' show MemorizeView;
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart' show LearnPath, PathAyah, PathDetail;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'memo_steps.dart';
import 'plan_list_page.dart' show QuranPlanBar;
import 'plan_text.dart';
import 'session_kit.dart';

class QuranTodayPage extends StatefulWidget {
  const QuranTodayPage({super.key, this.planId, this.api, this.audio});

  final int? planId;
  final QuranHubApi? api;
  final GameAudio? audio;

  @override
  State<QuranTodayPage> createState() => _QuranTodayPageState();
}

class _QuranTodayPageState extends State<QuranTodayPage> {
  late final QuranHubApi _api = widget.api ?? QuranHubApi();
  QuranToday? _today;
  QuranSurahIndex? _index;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (!quranMemoUnavailable()) _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final index = _api.surahs()..ignore();
      final t = await _api.today();
      final i = await index;
      if (!mounted) return;
      setState(() {
        _today = t;
        _index = i;
      });
    } catch (e) {
      if (!mounted) return;
      if (_today == null || ApiException.from(e).code == 'quran_hub_off') {
        setState(() => _error = e);
      } else {
        showAppNotice(quranCallError(e), error: true);
      }
    }
  }

  /// Opens something that may change today's work, then reads it again.
  Future<void> _visit(Future<void> Function() open) async {
    await open();
    if (mounted) await _load();
  }

  void _start(QuranTodayPlan p) => _visit(() async {
        final t = _today!;
        final test = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(
          settings: const RouteSettings(name: '/quran/today/session'),
          builder: (_) => QuranMemoSession(ayat: p.ayat, basmala: t.basmala, source: t.attribution, index: _index, api: _api, audio: widget.audio),
        ));
        if (test == true && mounted) await openQuranTest(context, const QuranTestScope.today());
      });

  @override
  Widget build(BuildContext context) {
    final t = _today, e = _error;
    final Widget body;
    if (quranMemoUnavailable() || e != null) {
      body = QuranMemoFailure(error: quranMemoUnavailable() ? null : e, api: _api, title: 'hub_q_today'.tr, subtitle: 'hub_q_today_sub'.tr, onRetry: _load);
    } else if (t == null) {
      body = const AppListSkeleton(items: 4);
    } else {
      body = QuranTodayView(
        today: t,
        planId: widget.planId,
        surahName: quranNames(_index),
        onStart: _start,
        onReview: () => _visit(() => openQuranTest(context, const QuranTestScope.due())),
        onTest: () => _visit(() => openQuranTest(context, const QuranTestScope.today())),
        onPlans: () => _visit(() => openQuranPlans(context)),
        onRefresh: _load,
      );
    }
    return SdArea(
      area: AppArea.quran,
      child: BasePage(width: AppWidth.content, appBar: ScreenAppBar(title: 'hub_q_today'.tr, helpPageId: 'quran.today'), child: SafeArea(child: body)),
    );
  }
}

class QuranTodayView extends StatelessWidget {
  const QuranTodayView({
    super.key,
    required this.today,
    required this.surahName,
    this.planId,
    this.onStart,
    this.onReview,
    this.onTest,
    this.onPlans,
    this.onRefresh,
  });

  final QuranToday today;
  final String Function(int surah) surahName;

  /// Only this plan's ayat (null, or a plan that is not running: every plan's).
  final int? planId;
  final ValueChanged<QuranTodayPlan>? onStart;
  final VoidCallback? onReview, onTest, onPlans;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final t = today;
    final one = [for (final p in t.plans) if (p.plan.id == planId) p];
    final plans = one.isEmpty ? t.plans : one;
    final left = plans.fold(0, (a, p) => a + p.ayat.length);
    final due = t.dueTotal > 0 && onReview != null ? QuranDueCard(due: t.dueTotal, onStart: onReview!) : null;
    final work = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (plans.isEmpty)
        AppCard(
          child: AppEmpty(
            key: const ValueKey('quran.today.empty'),
            icon: Icons.event_available_rounded,
            title: 'hub_q_today_none'.tr,
            message: 'hub_q_plan_none_sub'.tr,
            actionLabel: 'hub_q_plans'.tr,
            onAction: onPlans,
            hot: true,
          ),
        ),
      for (final (i, p) in plans.indexed) ...[
        if (i > 0) const SizedBox(height: AppSpace.md),
        _PlanToday(key: ValueKey('quran.today.${p.plan.id}'), plan: p, surahName: surahName, onStart: onStart == null ? null : () => onStart!(p)),
      ],
      if (t.learnedToday > 0 && onTest != null) ...[
        const SizedBox(height: AppSpace.md),
        AppButton.secondary(
            key: const ValueKey('quran.today.test'), label: 'hub_q_test_today'.tr, icon: Icons.quiz_outlined, expand: true, onPressed: onTest),
      ],
    ]);
    final list = SdHeroList(
      width: AppWidth.content,
      hero: AppHero(
        title: 'hub_q_today'.tr,
        subtitle: 'hub_q_today_sub'.tr,
        wipe: false,
        statsOnPhone: true,
        stats: [
          AppHeroStat(value: appNumber(left), label: 'hub_q_stat_new'.tr),
          AppHeroStat(value: appNumber(t.learnedToday), label: 'hub_q_stat_done'.tr),
        ],
      ),
      children: [
        if (due == null)
          work
        else if (MediaQuery.sizeOf(context).width >= Breakpoints.contentMax)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: work),
            const SizedBox(width: AppSpace.md),
            Expanded(flex: 2, child: due),
          ])
        else ...[work, const SizedBox(height: AppSpace.md), due],
      ],
    );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// One plan today: the ayat to memorise and Start, or "done for today".
class _PlanToday extends StatelessWidget {
  const _PlanToday({super.key, required this.plan, required this.surahName, this.onStart});

  final QuranTodayPlan plan;
  final String Function(int surah) surahName;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final p = plan, met = p.ayat.isEmpty;
    final tone = met ? k.ok : AppAreaScope.of(context).tone;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: Text(quranPlanTitle(p.plan, surahName), style: AppType.section(context))),
        const SizedBox(height: AppSpace.sm),
        Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            color: met ? k.ok.tint : k.well,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: met ? k.ok.tint : k.line, width: AppBorder.strong),
          ),
          child: Row(children: [
            AppIconBox(icon: met ? Icons.check_rounded : Icons.menu_book_rounded, tone: tone),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(met ? 'hub_q_met'.tr : 'hub_q_new_n'.tr.replaceAll('{a}', quranAyatText(p.ayat.length)),
                    style: AppType.tileTitle(context).copyWith(color: met ? appInkOn(context, k.ok.ink, k.ok.tint) : c.textDark)),
                Text(met ? 'hub_q_met_sub'.tr : quranRefsText(p.ayat, surahName),
                    style: AppType.meta(context).copyWith(color: met ? appInkOn(context, k.ok.ink, k.ok.tint) : c.textMedium)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.md),
        QuranPlanBar(plan: p.plan),
        if (!met) ...[
          const SizedBox(height: AppSpace.md),
          AppButton.hot(
            key: ValueKey('quran.today.start.${p.plan.id}'),
            label: (p.learnedToday > 0 ? 'hub_q_memo_go_on' : 'hub_q_memo_start').tr,
            icon: Icons.play_arrow_rounded,
            size: AppButtonSize.lg,
            expand: true,
            onPressed: onStart,
          ),
        ],
      ]),
    );
  }
}

// ── the session ──────────────────────────────────────────────────────────────

/// The most ayat memorised in one go.
const int kQuranPassageAyat = 5;

/// [ayat] cut where a surah ends, where an ayah is missing, and after [kQuranPassageAyat].
List<List<QuranAyah>> quranPassages(List<QuranAyah> ayat) {
  final out = <List<QuranAyah>>[];
  for (final a in ayat) {
    final last = out.isEmpty ? null : out.last;
    if (last != null && last.length < kQuranPassageAyat && last.last.surah == a.surah && last.last.ayah + 1 == a.ayah) {
      last.add(a);
    } else {
      out.add([a]);
    }
  }
  return out;
}

/// Pops true when the student goes on to a test of it.
class QuranMemoSession extends StatefulWidget {
  const QuranMemoSession({
    super.key,
    required this.ayat,
    required this.api,
    this.basmala = '',
    this.source,
    this.index,
    this.audio,
    this.player,
    this.cues,
  });

  final List<QuranAyah> ayat;
  final QuranHubApi api;
  final String basmala;
  final QuranAttribution? source;
  final QuranSurahIndex? index;
  final GameAudio? audio;

  /// Tests: the player (default: one over [audio]) and the turn sounds.
  final PathPlayer? player;
  final QuranMemoCues? cues;

  @override
  State<QuranMemoSession> createState() => _QuranMemoSessionState();
}

class _QuranMemoSessionState extends State<QuranMemoSession> {
  late final _passages = quranPassages(widget.ayat);
  late final PathPlayer _player = widget.player ?? PathPlayer(audio: widget.audio);
  late final QuranMemoCues _cues = widget.cues ?? QuranMemoCues();
  int _at = 0, _step = 0, _entry = 0;
  final Set<int> _shown = {};
  bool _saving = false;
  List<QuranMemoStep> _steps = const [];
  QuranGapDrill? _drill;

  /// The reciter was waiting at the last change (a new wait is a new turn).
  bool _wasWaiting = false;

  bool get _done => _at >= _passages.length;
  QuranMemoStep get _now => _steps[_step];

  @override
  void initState() {
    super.initState();
    _player.addListener(_onPlayer);
    _open(first: true);
  }

  @override
  void dispose() {
    _entry++;
    _drill
      ?..removeListener(_onDrill)
      ..dispose();
    _player.removeListener(_onPlayer);
    _player.dispose();
    _cues.dispose();
    super.dispose();
  }

  void _onPlayer() {
    if (!mounted) return;
    final w = _player.waiting;
    // "repeat after me": each wait of the reciter is the learner's turn
    if (_steps.isNotEmpty && _now == QuranMemoStep.repeat && _player.playing && w && !_wasWaiting) {
      unawaited(_cues.turn(prompt: true));
    }
    _wasWaiting = w;
    setState(() {});
  }

  void _onDrill() {
    if (mounted) setState(() {});
  }

  void _open({bool first = false}) {
    if (_done) return;
    final p = _passages[_at];
    _player.load(_pathAyat(p), reciter: p.map((a) => a.audio?.reciter).nonNulls.firstOrNull);
    _steps = quranMemoSteps(audio: _player.hasAudio);
    unawaited(_enter(0, first: first));
  }

  static List<PathAyah> _pathAyat(List<QuranAyah> l) =>
      [for (final a in l) PathAyah(surah: a.surah, ayah: a.ayah, text: a.text, checksum: a.checksum, audio: a.audio)];

  /// Opens [step]: the reciter starts by himself in the listening steps.
  Future<void> _enter(int step, {bool first = false}) async {
    final entry = ++_entry;
    _drill
      ?..removeListener(_onDrill)
      ..dispose();
    _drill = null;
    _cues.newStep();
    void apply() {
      _step = step;
      _shown.clear();
      _wasWaiting = false;
    }

    first ? apply() : setState(apply);
    // the stop must be over before the next recitation starts
    await _player.pause();
    if (!mounted || entry != _entry) return;
    final s = _steps[step];
    _player.setEcho(s == QuranMemoStep.repeat);
    switch (s) {
      case QuranMemoStep.repeat:
      case QuranMemoStep.readWith:
        await _player.play(0);
      case QuranMemoStep.gaps:
        final d = _drill = QuranGapDrill(
          count: _passages[_at].length,
          recite: _player.recite,
          canRecite: _player.hasAudioAt,
          ayahMs: _player.ayahMs,
          onTurn: () => unawaited(_cues.turn()),
        )..addListener(_onDrill);
        setState(() {});
        d.start();
      default:
        break;
    }
  }

  void _go(int step) => unawaited(_enter(step));

  void _pauseDrill() {
    _drill?.stop();
    unawaited(_player.pause());
  }

  Future<void> _learned() async {
    if (_saving) return;
    setState(() => _saving = true);
    _entry++;
    _drill?.stop();
    await _player.pause();
    try {
      // sent again after a lost answer it counts once
      await widget.api.learned([for (final a in _passages[_at]) a.ref]);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _at++;
      });
      _open();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppNotice(quranCallError(e), error: true);
    }
  }

  /// What to do now, in a listening step (null in the others).
  Widget? _cue() {
    final p = _player;
    final heard = p.current == _passages[_at].length - 1;
    switch (_now) {
      case QuranMemoStep.repeat:
        final turn = p.playing && p.waiting;
        return QuranMemoCue(
          text: !p.playing
              ? (heard ? 'hub_q_ms_cue_done'.tr : 'hub_q_ms_cue_start'.tr)
              : (turn ? 'hub_q_ms_cue_turn'.tr : 'hub_q_ms_cue_listen'.tr),
          turn: turn,
        );
      case QuranMemoStep.readWith:
        return QuranMemoCue(
            text: p.playing ? 'hub_q_ms_cue_with'.tr : (heard ? 'hub_q_ms_cue_done'.tr : 'hub_q_ms_cue_start'.tr));
      case QuranMemoStep.gaps:
        final d = _drill;
        if (d == null) return null;
        final turn = d.phase == QuranGapPhase.turn;
        return QuranMemoCue(
          text: quranGapCueText(d.phase, oneAyah: d.oneAyah),
          turn: turn,
          turnMs: turn ? d.turnMs : null,
          turnId: d.turnId,
          meta: d.rounds < 2
              ? null
              : 'hub_q_ms_round'.tr.replaceAll('{n}', appDigits('${d.round + 1}')).replaceAll('{t}', appDigits('${d.rounds}')),
          actions: [
            if (turn)
              AppButton.tonal(
                  key: const ValueKey('quran.memo.finished'), label: 'hub_q_ms_finished'.tr, icon: Icons.check_rounded, onPressed: d.finishTurn),
            if (d.running)
              AppButton.ghost(key: const ValueKey('quran.memo.pause'), label: 'hub_q_ms_pause'.tr, icon: Icons.pause_rounded, onPressed: _pauseDrill)
            else
              AppButton.tonal(
                key: const ValueKey('quran.memo.start'),
                label: (d.phase == QuranGapPhase.done ? 'hub_q_ms_again' : 'hub_q_ms_start').tr,
                icon: d.phase == QuranGapPhase.done ? Icons.replay_rounded : Icons.play_arrow_rounded,
                onPressed: d.start,
              ),
          ],
        );
      default:
        return null;
    }
  }

  Widget _passage(BuildContext context) {
    final p = _passages[_at], first = p.first;
    final name = quranSurahTitle(quranNames(widget.index)(first.surah)), source = widget.source;
    final where = quranRefsText(p, quranNames(widget.index));
    final s = _now;
    final last = _step == _steps.length - 1;
    final memory = s == QuranMemoStep.memory;
    final drill = s == QuranMemoStep.gaps ? _drill : null;
    final cue = _cue();
    final c = context.colors;
    return quranFontGate(MemorizeView(
      key: ValueKey((_at, _step)),
      detail: PathDetail(
        path: LearnPath(id: 0, kind: 'quran', titleAr: name, titleEn: name),
        ayat: _pathAyat(p),
        surahNumber: first.surah,
        basmala: first.basmala && widget.basmala.isNotEmpty ? widget.basmala : null,
        attributionText: source == null || source.text.isEmpty ? 'Tanzil.net' : source.text,
        attributionUrl: source == null || source.url.isEmpty ? 'https://tanzil.net' : source.url,
      ),
      player: _player,
      hero: AppHero(
        title: 'hub_q_today'.tr,
        subtitle: where,
        wipe: false,
        kickerPill: true,
        kicker: _passages.length < 2
            ? null
            : 'hub_q_part'.tr.replaceAll('{n}', appDigits('${_at + 1}')).replaceAll('{t}', appDigits('${_passages.length}')),
      ),
      lead: AppCard(
        key: const ValueKey('quran.memo.steps'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('hub_q_step'.tr.replaceAll('{n}', appDigits('${_step + 1}')).replaceAll('{t}', appDigits('${_steps.length}')),
              style: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpace.xs),
          QuranMemoStepper(steps: _steps, index: _step),
          const SizedBox(height: AppSpace.sm),
          Semantics(header: true, liveRegion: true, child: Text(s.title, style: AppType.section(context))),
          const SizedBox(height: AppSpace.xxs),
          Text(s.sub(oneAyah: p.length == 1), style: AppType.body(context).copyWith(color: c.textMedium)),
          if (cue != null) ...[const SizedBox(height: AppSpace.sm), cue],
        ]),
      ),
      hide: s.hide,
      hideOf: drill?.hideAt,
      transport: s != QuranMemoStep.gaps,
      shown: Set.of(_shown),
      onAyah: memory ? (i) => setState(() => _shown.contains(i) ? _shown.remove(i) : _shown.add(i)) : null,
      ayahHint: memory ? 'hub_q_tap_show'.tr : null,
      saving: _saving,
      doneLabel: last ? null : 'hub_q_next'.tr,
      doneIcon: last ? Icons.check_rounded : Icons.arrow_forward_rounded,
      onDone: _saving ? null : (last ? _learned : () => _go(_step + 1)),
      after: [
        if (_step > 0) ...[
          const SizedBox(height: AppSpace.xs),
          Center(
            child: AppButton.ghost(
              key: const ValueKey('quran.memo.back'),
              label: 'hub_q_step_back'.tr,
              onPressed: _saving ? null : () => _go(_step - 1),
            ),
          ),
        ],
      ],
    ));
  }

  @override
  Widget build(BuildContext context) => SdArea(
        area: AppArea.quran,
        child: BasePage(
          width: AppWidth.reading,
          appBar: ScreenAppBar(title: 'hub_q_today'.tr, helpPageId: 'quran.today'),
          child: SafeArea(
            child: _done
                ? SdHeroList(hero: AppHero(title: 'hub_q_today'.tr, subtitle: quranRefsText(widget.ayat, quranNames(widget.index)), wipe: false), children: [
                    QuranDoneCard(
                      title: 'hub_q_memo_done'.tr,
                      message: 'hub_q_memo_done_sub'.tr.replaceAll('{a}', quranAyatText(widget.ayat.length)),
                      primaryLabel: 'hub_q_test_today'.tr,
                      onPrimary: () => Navigator.of(context).pop(true),
                      more: [
                        AppButton.ghost(
                            key: const ValueKey('quran.memo.leave'), label: 'hub_q_back_today'.tr, onPressed: () => Navigator.of(context).maybePop()),
                      ],
                    ),
                  ])
                : _passage(context),
          ),
        ),
      );
}
