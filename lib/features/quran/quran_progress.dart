// lib/features/quran/quran_progress.dart — memorization progress by surah and juz (Learning Hub Phase 6, D-1347).
// GET /api/v1/quran/meta names the surahs and draws the juz map; the summary comes from one of three readers:
//
//   QuranProgressPage.mine      GET /api/v1/me/quran/progress (student; "Log my progress" while `self_log` is on)
//   QuranProgressPage.student   GET /api/v1/quran/students/{id}/progress (that student's teacher; "Record")
//   QuranProgressPage.child     GET /api/v1/parent/children/{id}/quran/progress (a linked child; read only)
//
//   QuranProgressView  plain values (test/ui/quran_layout_test.dart): the hero (one ring + three figures), the 30-juz
//                      map (tap a juz → its surahs) and the recent entries. The student's own page also has the plans and
//                      how well the memorised ayat stay ([QuranProgressView.own], never on a teacher's or parent's page),
//                      and a surah opens in the reader.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/student/stu_bits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/parent/pa_child_tabs.dart';
import 'package:flutter_education_app/features/parent/parent_consent.dart' show isConsentRequired;
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranHubApi, QuranHubProgress, quranMemorizeOff;
import 'package:flutter_education_app/features/quran/memo/plan_list_page.dart' show QuranPlanBar;
import 'package:flutter_education_app/features/quran/memo/plan_text.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_record_sheet.dart';
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart' show QuranPlace;
import 'package:flutter_education_app/utils/widget/base_page.dart';

enum _Source { mine, student, child }

class QuranProgressPage extends StatefulWidget {
  const QuranProgressPage.mine({super.key, this.api, this.hub})
      : _source = _Source.mine,
        personId = null,
        personName = null;

  const QuranProgressPage.student({super.key, required int studentId, required String name, this.api})
      : _source = _Source.student,
        hub = null,
        personId = studentId,
        personName = name;

  const QuranProgressPage.child({super.key, required int childId, required String name, this.api})
      : _source = _Source.child,
        hub = null,
        personId = childId,
        personName = name;

  final _Source _source;
  final int? personId;
  final String? personName;
  final QuranApi? api;

  /// The student's own progress.
  final QuranHubApi? hub;

  @override
  State<QuranProgressPage> createState() => _QuranProgressPageState();
}

class _QuranProgressPageState extends State<QuranProgressPage> {
  late final QuranApi _api = widget.api ?? QuranApi();
  QuranMeta? _meta;
  QuranProgress? _progress;
  QuranHubProgress? _own;
  bool _selfLog = false;
  List<QuranEntry> _waiting = const [];
  bool _loading = true;
  String? _error;

  /// A parent's 403 `consent_required`: a minor whose parent has not consented yet (D-1371).
  bool _consent = false;

  @override
  void initState() {
    super.initState();
    QuranBus.wireSync();
    QuranBus.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    QuranBus.revision.removeListener(_load);
    super.dispose();
  }

  late final QuranHubApi _hub = widget.hub ?? QuranHubApi();

  Future<QuranProgress> _readMine() async => (_own = await _hub.progress()).base;

  Future<QuranProgress> _read() => switch (widget._source) {
        _Source.mine => _readMine(),
        _Source.student => _api.studentProgress(widget.personId!),
        _Source.child => _api.childProgress(widget.personId!),
      };

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _consent = false;
    });
    try {
      if (widget._source == _Source.mine) {
        // a log that waited for the network goes first, so the summary counts it
        await QuranOutbox.flush(_api);
      }
      final meta = _api.meta();
      final progress = _read();
      final settings = widget._source == _Source.mine ? _api.settings().then<bool>((s) => s.selfLog).catchError((_) => false) : Future.value(false);
      final m = await meta, p = await progress, self = await settings;
      final waiting = widget._source == _Source.mine ? [for (final e in await QuranOutbox.pending()) QuranEntry.fromJson(e)] : const <QuranEntry>[];
      if (!mounted) return;
      setState(() {
        _meta = m;
        _progress = p;
        _selfLog = self;
        _waiting = waiting;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _consent = widget._source == _Source.child && isConsentRequired(e);
        _error = quranErrorText(e);
      });
    }
  }

  Future<void> _record() async {
    final m = _meta;
    if (m == null) return;
    final saved = await showQuranRecordSheet(
      context,
      meta: m,
      api: _api,
      student: widget._source == _Source.student ? (id: widget.personId!, name: widget.personName ?? '', imageUrl: null) : null,
      selfLog: widget._source == _Source.mine,
    );
    if (saved && mounted) _load();
  }

  Future<void> _visit(Future<void> Function(BuildContext) open) async {
    await open(context);
    if (mounted) _load();
  }

  String get _title => switch (widget._source) {
        _Source.mine => t('تقدّمي في الحفظ', 'My memorization'),
        _ => widget.personName?.isNotEmpty == true ? widget.personName! : t('تقدّم الحفظ', 'Memorization'),
      };

  @override
  Widget build(BuildContext context) {
    final canRecord = !GuestState.active &&
        ((widget._source == _Source.mine && _selfLog) || widget._source == _Source.student);
    final m = _meta, p = _progress;
    if (widget._source == _Source.child) {
      final id = widget.personId!, name = widget.personName ?? '';
      return PaChildTabPage(
        childId: id,
        childName: name,
        tab: t('الحفظ', 'Memorization'),
        title: paQuranTitle(p),
        subtitle: paQuranSubtitle(m, p),
        stats: paQuranStats(p),
        consent: _consent,
        onGranted: _load,
        onRefresh: _load,
        onSwitch: (id, name) => QuranProgressPage.child(childId: id, name: name, api: widget.api),
        body: m == null || p == null
            ? (_loading ? const AppListSkeleton(items: 5, padding: EdgeInsets.zero) : AppCard(child: AppErrorState(message: _error, onRetry: _load)))
            : ParentQuranView(meta: m, progress: p),
      );
    }
    return SdArea(area: AppArea.quran, child: BasePage(
      width: AppWidth.reading,
      appBar: AppHeader(onRefresh: _load, title: _title),
      child: SafeArea(
        child: m == null || p == null
            ? (_loading ? const AppListSkeleton(items: 5) : AppErrorState(message: _error, onRetry: _load))
            : QuranProgressView(
                meta: m,
                progress: p,
                mine: widget._source == _Source.mine,
                title: _title,
                onRecord: canRecord ? _record : null,
                waiting: _waiting,
                onRefresh: _load,
                own: _own,
                onPlans: _own == null || quranMemorizeOff() ? null : () => _visit(openQuranPlans),
                onReview: _own != null && quranReviewReady ? () => _visit(openQuranReview) : null,
                onSurah: widget._source == _Source.mine ? (n) => openQuranReader(context, QuranPlace.surah(n)) : null,
              ),
      ),
    ));
  }
}

/// An ISO instant (no offset = UTC) as the platform's date.
String quranDate(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final zoned = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(iso);
  final d = DateTime.tryParse(zoned ? iso : '${iso}Z');
  return d == null ? '' : AppTime.date(d.toUtc());
}

class QuranProgressView extends StatefulWidget {
  const QuranProgressView(
      {super.key,
      required this.meta,
      required this.progress,
      this.mine = true,
      this.onRecord,
      this.onRefresh,
      this.title,
      this.waiting = const [],
      this.own,
      this.onPlans,
      this.onReview,
      this.onSurah});

  /// The student's own cards and plans (null on a teacher's page).
  final QuranHubProgress? own;

  /// Opens the plans (null: no plans card) / today's review (null: no button) / a surah in the reader.
  final VoidCallback? onPlans, onReview;
  final ValueChanged<int>? onSurah;

  /// The entries still on the device (no connection yet): the note on the hero and the first rows of the list.
  final List<QuranEntry> waiting;

  /// The hero's title ("My memorization", or the student's name); null: the own page's words.
  final String? title;

  final QuranMeta meta;
  final QuranProgress progress;

  /// The student's own page (the texts say "you").
  final bool mine;
  final VoidCallback? onRecord;
  final Future<void> Function()? onRefresh;

  @override
  State<QuranProgressView> createState() => _QuranProgressViewState();
}

class _QuranProgressViewState extends State<QuranProgressView> {
  /// The juz whose surahs show under the grid (Stu2Quran screen=memo): the last one begun and not finished, else
  /// the first begun, else the first.
  late int _juz = _startJuz();

  int _startJuz() {
    final p = widget.progress.juz;
    for (var j = 30; j >= 1; j--) {
      final v = p[j] ?? 0;
      if (v > 0 && v < 100) return j;
    }
    for (var j = 1; j <= 30; j++) {
      if ((p[j] ?? 0) > 0) return j;
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final m = widget.meta, p = widget.progress;
    final juzSurahs = m.surahsInJuz(_juz);
    final juzPct = p.juz[_juz] ?? 0;
    Widget legend(Color fill, String label, {Color? edge}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: AppIconSize.sm,
            height: AppIconSize.sm,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AppRadius.chip),
              border: edge == null ? null : Border.all(color: edge, width: AppBorder.hairline),
            ),
          ),
          const SizedBox(width: AppSpace.xxs),
          Text(label, style: AppType.meta(context)),
        ]);
    final juzCard = AppCard(
      title: t('الأجزاء', 'Juz'),
      action: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Text(t('اختر جزءًا لترى سوره', 'Pick a juz to see its surahs'), style: AppType.meta(context)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, box) {
          final cols = MediaQuery.sizeOf(context).width >= Breakpoints.mobile ? 10 : 6;
          final side = (box.maxWidth - AppSpace.xs * (cols - 1)) / cols;
          return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (var j = 1; j <= 30; j++)
              SizedBox(
                width: side,
                height: side.clamp(AppTouch.min, AppTouch.primary),
                child: _JuzTile(juz: j, percent: p.juz[j] ?? 0, selected: j == _juz, onTap: () => setState(() => _juz = j)),
              ),
          ]);
        }),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, children: [
          legend(k.ok.color, t('كامل', 'Complete')),
          legend(k.ok.tint, t('بدأت فيه', 'Begun')),
          legend(c.cardBg, t('ما بدأت', 'Not begun'), edge: k.line),
        ]),
        const SizedBox(height: AppSpace.lg),
        Row(children: [
          Expanded(
            child: Text(appDigits('${t('سور الجزء', 'Surahs of juz')} $_juz'),
                key: ValueKey('quran.juz_sheet.$_juz'), style: AppType.section(context)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            decoration: BoxDecoration(color: k.ok.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
            child: Text(appPercent(juzPct, decimals: juzPct == juzPct.roundToDouble() ? 0 : 1),
                style: AppType.meta(context).copyWith(color: k.ok.ink, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: AppSpace.xs),
        for (var i = 0; i < juzSurahs.length; i++) ...[
          if (i > 0) const StuDashLine(),
          _JuzSurahRow(
            surah: juzSurahs[i],
            progress: p.surahs[juzSurahs[i].number],
            mine: widget.mine,
            onTap: widget.onSurah == null ? null : () => widget.onSurah!(juzSurahs[i].number),
          ),
        ],
      ]),
    );
    final cards = <Widget>[
      juzCard,
      AppCard(
        title: t('آخر ما سُجّل', 'Recent entries'),
        child: p.recent.isEmpty && widget.waiting.isEmpty
            ? Text(t('لا تسجيلات بعد.', 'No entries yet.'), style: AppType.body(context).copyWith(color: c.textMedium))
            : Column(children: [
                for (final w in widget.waiting) ...[QuranEntryRow(entry: w, meta: m, pending: true), AppSpace.gapXs],
                for (var i = 0; i < p.recent.length; i++) ...[
                  if (i > 0) AppSpace.gapXs,
                  QuranEntryRow(entry: p.recent[i], meta: m),
                ],
              ]),
      ),
    ];
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final record = widget.onRecord == null
        ? null
        : AppButton.hot(
            key: const ValueKey('quran.record'),
            label: widget.mine ? t('سجّل ما حفظت', 'Log what I memorized') : t('سجّل تسميعاً', 'Record a recitation'),
            icon: Icons.add_rounded,
            onPressed: widget.onRecord,
          );
    final hero = AppHero(
      title: widget.title ?? t('تقدّمي في الحفظ', 'My memorization'),
      wipe: false,
      leading: Semantics(
        label: '${p.percent.toStringAsFixed(1)}% ${t('من القرآن', 'of the Quran')}',
        child: ExcludeSemantics(child: _HeroRing(percent: p.percent)),
      ),
      stats: [
        AppHeroStat(value: appNumber(p.memorizedTotal), label: t('آية', 'Ayahs')),
        AppHeroStat(value: appNumber(p.juzDone), label: t('جزء كامل', 'Whole juz')),
        AppHeroStat(value: appNumber(p.surahsDone), label: t('سورة كاملة', 'Whole surahs')),
        AppHeroStat(value: appNumber(p.recent.length), label: t('آخر التسجيلات', 'Recent entries')),
      ],
      subtitle: appDigits(t('${p.memorizedTotal} من ${p.totalAyahs} آية، ${p.juzDone} من 30 جزء كامل',
          '${p.memorizedTotal} of ${p.totalAyahs} ayahs, ${p.juzDone} of 30 juz complete')),
      // beside the title on a wide page, under it on a phone
      headAction: wide ? record : null,
      actions: [if (!wide && record != null) record],
      bottom: widget.waiting.isEmpty ? null : _WaitingNote(count: widget.waiting.length),
    );
    final own = widget.own;
    final ordered = [
      StuTwoColumns(main: [
        cards[0],
      ], side: [
        if (own != null && widget.onPlans != null) _PlansCard(own: own, meta: m, onOpen: widget.onPlans!),
        if (own != null && own.cardsTotal > 0) _StrengthCard(own: own, onReview: widget.onReview),
        cards[1],
      ]),
    ];
    final list = ListView(padding: const EdgeInsets.only(bottom: AppSpace.xl), children: [
      AppHeroOverlap(
        hero: hero,
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < ordered.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.md), ordered[i]],
          ]),
        ),
      ),
    ]);
    return widget.onRefresh == null ? list : AppRefresh(onRefresh: widget.onRefresh!, child: list);
  }
}

/// The running plans (at most three) and the way to all of them; without one, the way to start.
class _PlansCard extends StatelessWidget {
  const _PlansCard({required this.own, required this.meta, required this.onOpen});

  final QuranHubProgress own;
  final QuranMeta meta;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final running = [for (final p in own.plans) if (p.state == 'active' || p.state == 'paused') p].take(3).toList();
    return AppCard(
      key: const ValueKey('quran.progress.plans'),
      title: 'hub_q_plans'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (running.isEmpty) Text('hub_q_plan_none_sub'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
        for (final (i, p) in running.indexed) ...[
          if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: AppSpace.sm), child: StuDashLine()),
          Text(quranPlanTitle(p, meta.surahName), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
          const SizedBox(height: AppSpace.xxs),
          QuranPlanBar(plan: p),
        ],
        const SizedBox(height: AppSpace.md),
        AppButton.secondary(label: (running.isEmpty ? 'hub_q_plan_start' : 'hub_q_plan_all').tr, expand: true, onPressed: onOpen),
      ]),
    );
  }
}

/// How well the memorised ayat stay: what is due, what is weak, and how many sit at each review distance.
class _StrengthCard extends StatelessWidget {
  const _StrengthCard({required this.own, this.onReview});

  final QuranHubProgress own;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    Widget figure(int n, String label, KitTone tone) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(appNumber(n), style: AppType.section(context).copyWith(color: appInkOn(context, tone.ink, tone.tint))),
              Text(label, style: AppType.meta(context).copyWith(color: appInkOn(context, tone.ink, tone.tint))),
            ]),
          ),
        );
    return AppCard(
      key: const ValueKey('quran.progress.strength'),
      title: 'hub_q_strength'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('hub_q_strength_sub'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.sm),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            figure(own.cardsDue, 'hub_q_due_now'.tr, k.hotTone),
            const SizedBox(width: AppSpace.sm),
            figure(own.cardsWeak, 'hub_q_weak'.tr, k.accent(AppAccent.sun)),
          ]),
        ),
        const SizedBox(height: AppSpace.sm),
        for (var b = 1; b <= 5; b++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
            child: MergeSemantics(
              child: Row(children: [
                Expanded(
                  flex: 2,
                  child: Text('hub_q_box_$b'.tr.replaceAll('{n}', appDigits(b == 2 ? '3' : '2')),
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark)),
                ),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  flex: 3,
                  child: ExcludeSemantics(
                    child: AppProgressBar(value: (own.byBox[b] ?? 0).toDouble(), max: own.cardsTotal.toDouble(), height: AppSpace.xs, color: k.ok.color),
                  ),
                ),
                const SizedBox(width: AppSpace.xs),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: AppSpace.lg),
                  child: Text(appNumber(own.byBox[b] ?? 0), textAlign: TextAlign.end, style: AppType.label(context).copyWith(color: c.textDark)),
                ),
              ]),
            ),
          ),
        if (onReview != null && own.cardsDue > 0) ...[
          const SizedBox(height: AppSpace.sm),
          AppButton.primary(key: const ValueKey('quran.progress.review'), label: 'hub_q_review_now'.tr, expand: true, onPressed: onReview),
        ],
      ]),
    );
  }
}

/// "Two entries wait for the network" on the hero.
class _WaitingNote extends StatelessWidget {
  const _WaitingNote({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final sun = context.colors.kit.accent(AppAccent.sun);
    return Container(
      key: const ValueKey('quran.waiting'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      decoration: BoxDecoration(color: sun.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(children: [
        Icon(Icons.wifi_off_rounded, size: AppIconSize.sm, color: sun.ink),
        AppSpace.gapXs,
        Expanded(
          child: Text(
              countText(count,
                  ar1: 'تسجيل واحد بانتظار الاتصال. نرسله فور عودته.',
                  ar2: 'تسجيلان بانتظار الاتصال. نرسلهما فور عودته.',
                  arFew: '${appNumber(count)} تسجيلات بانتظار الاتصال. نرسلها فور عودته.',
                  arMany: '${appNumber(count)} تسجيلاً بانتظار الاتصال. نرسلها فور عودته.',
                  en1: '1 entry waits for the network. We send it as soon as it is back.',
                  en: '${appNumber(count)} entries wait for the network. We send them as soon as it is back.'),
              style: AppType.label(context).copyWith(color: sun.ink, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// The share of the Quran memorized as a ring on the hero.
class _HeroRing extends StatelessWidget {
  const _HeroRing({required this.percent});

  final double percent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const size = AppTouch.primary + AppSpace.lg;
    return SizedBox.square(
      dimension: size,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox.square(
          dimension: size,
          child: CircularProgressIndicator(
            value: (percent / 100).clamp(0.0, 1.0),
            strokeWidth: AppSpace.xs,
            strokeCap: StrokeCap.round,
            color: c.kit.ok.color,
            backgroundColor: c.heroGlass,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(appPercent(percent, decimals: 1),
                style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
          ),
        ),
      ]),
    );
  }
}

/// A surah of the picked juz: its name, "22 ayahs", the bar and the state as a pill.
class _JuzSurahRow extends StatelessWidget {
  const _JuzSurahRow({required this.surah, this.progress, required this.mine, this.onTap});

  /// Opens the surah in the reader.
  final VoidCallback? onTap;

  final QuranSurah surah;
  final QuranSurahProgress? progress;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final mem = progress?.memorized ?? 0;
    final total = progress?.total ?? surah.ayahs;
    final done = total > 0 && mem >= total;
    final (label, tone) = done
        ? (t('كاملة', 'Complete'), k.ok)
        : mem > 0
            ? (appPercent(mem * 100 / total, decimals: 0), k.accent(AppAccent.sun))
            : (mine ? t('ما بدأت', 'Not begun') : t('ما بدأ', 'Not begun'), KitTone(c.textMedium, k.track, c.textMedium));
    return Semantics(
      button: onTap != null,
      label: '${surah.name}: $mem / $total',
      hint: onTap == null ? null : 'hub_q_open_surah'.tr,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          key: ValueKey('quran.surah.${surah.number}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Row(children: [
            Expanded(
              flex: 3,
              child: Text(surah.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            ),
            Expanded(
              flex: 2,
              child: Text(appDigits(t('$total آية', '$total ayahs')),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ),
            Expanded(
              flex: 3,
              child: AppProgressBar(value: mem.toDouble(), max: total <= 0 ? 1 : total.toDouble(), height: AppSpace.xs, color: k.ok.color),
            ),
            const SizedBox(width: AppSpace.sm),
            Flexible(
              flex: 3,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                  decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text(label,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ]),
        ),
        ),
      ),
    );
  }
}

class _JuzTile extends StatelessWidget {
  const _JuzTile({required this.juz, required this.percent, required this.selected, required this.onTap});

  final int juz;
  final double percent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit;
    final done = percent >= 100;
    final f = (percent / 100).clamp(0.0, 1.0);
    final r = BorderRadius.circular(AppRadius.control);
    // Stu2Quran memo: a whole juz is filled in the ok tone, a begun one fills from the bottom in its tint, the picked
    // one wears a heavy edge
    return Semantics(
      button: true,
      selected: selected,
      label: '${t('الجزء', 'Juz')} $juz، ${percent.toStringAsFixed(0)}%',
      child: Material(
        color: done ? k.ok.color : c.cardBg,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: r,
          side: BorderSide(
              color: selected ? k.ok.ink : (done ? k.ok.color : k.line),
              width: selected ? AppBorder.focus + AppBorder.hairline : AppBorder.hairline),
        ),
        child: InkWell(
          key: ValueKey('quran.juz.$juz'),
          onTap: onTap,
          child: Stack(fit: StackFit.expand, children: [
            if (!done && f > 0)
              Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(heightFactor: f.clamp(0.08, 1.0), widthFactor: 1, child: ColoredBox(color: k.ok.tint)),
              ),
            Center(
              child: ExcludeSemantics(
                child: Text(appDigits('$juz'), style: AppType.bodyStrong(context).copyWith(color: done ? c.onHero : c.textDark)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One entry: the surah, the ayah range, the kind, the grade and the day.
class QuranEntryRow extends StatelessWidget {
  const QuranEntryRow({super.key, required this.entry, required this.meta, this.pending = false});

  final QuranEntry entry;
  final QuranMeta meta;

  /// Waiting for the network (the outbox).
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = entry;
    final k = c.kit;
    final raw = e.recordedAt ?? '';
    final at = DateTime.tryParse(raw.isEmpty || RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(raw) ? raw : '${raw}Z');
    final whole = e.fromAyah == 1 && e.toAyah == (meta.surah(e.surah)?.ayahs ?? -1);
    final title =
        '${quranGoalLabel(e.kind)}: ${meta.surahName(e.surah)} ${whole ? t('كاملة', '(whole)') : '${appNumber(e.fromAyah)}–${appNumber(e.toAyah)}'}';
    final sub = pending
        ? t('نرسله فور عودة الاتصال', 'Sent as soon as the network is back')
        : [if (at != null) stuAgo(at), if ((e.note ?? '').isNotEmpty) e.note!].join('، ');
    final tone = pending ? k.accent(AppAccent.sun) : (e.kind == 'revision' ? k.warmTone : k.accent(AppAccent.mint));
    // Stu2Quran memo: a toned box, what was logged, when, and the grade at the end
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(children: [
        AppIconBox(
            icon: pending ? Icons.wifi_off_rounded : (e.kind == 'revision' ? Icons.mic_none_rounded : Icons.add_rounded), tone: tone),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            if (sub.isNotEmpty) Text(sub, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ]),
        ),
        if (pending || e.grade != null) ...[
          const SizedBox(width: AppSpace.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppTile.wideTrailing),
            child: AppStatusBadge(
                label: pending ? t('بانتظار الاتصال', 'Waiting') : quranGradeLabel(e.grade!),
                tone: pending ? AppTone.warning : (e.grade! >= 4 ? AppTone.success : AppTone.neutral),
                dense: true),
          ),
        ],
      ]),
    );
  }
}
