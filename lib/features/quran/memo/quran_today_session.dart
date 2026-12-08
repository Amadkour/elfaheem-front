// lib/features/quran/memo/quran_today_session.dart — today's ayat: what each running plan asks for today, then what is due.
//
//   QuranTodayPage      GET /me/quran/today; one plan ([planId]) or every active one
//   QuranTodayView      plain values. Look: Stu2Quran `screen=daily`
//   QuranMemoSession    the new ayat in short passages ([quranPassages]), each in four steps: listen and read, some words
//                       hidden, most hidden, then from memory (a tap shows an ayah to check it). "I memorised it" is
//                       POST …/today/learned for that passage, so leaving half way keeps what was finished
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
import 'package:flutter_education_app/features/games/paths/path_kit.dart' show kHideAll;
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/games/paths/paths_api.dart' show LearnPath, PathAyah, PathDetail;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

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
      child: BasePage(width: AppWidth.content, appBar: ScreenAppBar(title: 'hub_q_today'.tr), child: SafeArea(child: body)),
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
          AppHeroStat(value: appNumber(t.dueTotal), label: 'hub_q_stat_due'.tr),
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

/// The four steps: how many words each one hides.
const List<int> kQuranMemoSteps = [0, 1, 2, kHideAll];

/// Pops true when the student goes on to a test of it.
class QuranMemoSession extends StatefulWidget {
  const QuranMemoSession({super.key, required this.ayat, required this.api, this.basmala = '', this.source, this.index, this.audio});

  final List<QuranAyah> ayat;
  final QuranHubApi api;
  final String basmala;
  final QuranAttribution? source;
  final QuranSurahIndex? index;
  final GameAudio? audio;

  @override
  State<QuranMemoSession> createState() => _QuranMemoSessionState();
}

class _QuranMemoSessionState extends State<QuranMemoSession> {
  late final _passages = quranPassages(widget.ayat);
  late final PathPlayer _player = PathPlayer(audio: widget.audio);
  int _at = 0, _step = 0;
  final Set<int> _shown = {};
  bool _saving = false;

  bool get _done => _at >= _passages.length;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _open() {
    if (_done) return;
    final p = _passages[_at];
    _player.load(_pathAyat(p), reciter: p.map((a) => a.audio?.reciter).nonNulls.firstOrNull);
  }

  static List<PathAyah> _pathAyat(List<QuranAyah> l) =>
      [for (final a in l) PathAyah(surah: a.surah, ayah: a.ayah, text: a.text, checksum: a.checksum, audio: a.audio)];

  void _go(int step) {
    unawaited(_player.pause());
    setState(() {
      _step = step;
      _shown.clear();
    });
  }

  Future<void> _learned() async {
    if (_saving) return;
    setState(() => _saving = true);
    await _player.pause();
    try {
      // sent again after a lost answer it counts once
      await widget.api.learned([for (final a in _passages[_at]) a.ref]);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _at++;
        _step = 0;
        _shown.clear();
      });
      _open();
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppNotice(quranCallError(e), error: true);
    }
  }

  Widget _passage(BuildContext context) {
    final p = _passages[_at], first = p.first;
    final name = quranSurahTitle(quranNames(widget.index)(first.surah)), source = widget.source;
    final where = quranRefsText(p, quranNames(widget.index));
    final last = _step == kQuranMemoSteps.length - 1;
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
          Text('hub_q_step'.tr.replaceAll('{n}', appDigits('${_step + 1}')).replaceAll('{t}', appDigits('${kQuranMemoSteps.length}')),
              style: AppType.meta(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpace.xs),
          QuranSegments(index: _step, total: kQuranMemoSteps.length),
          const SizedBox(height: AppSpace.sm),
          Semantics(header: true, liveRegion: true, child: Text('hub_q_step_$_step'.tr, style: AppType.section(context))),
          const SizedBox(height: AppSpace.xxs),
          Text('hub_q_step_${_step}_sub'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
        ]),
      ),
      hide: kQuranMemoSteps[_step],
      shown: Set.of(_shown),
      onAyah: last ? (i) => setState(() => _shown.contains(i) ? _shown.remove(i) : _shown.add(i)) : null,
      ayahHint: last ? 'hub_q_tap_show'.tr : null,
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
          appBar: ScreenAppBar(title: 'hub_q_today'.tr),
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
