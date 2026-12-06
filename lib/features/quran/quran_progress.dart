// lib/features/quran/quran_progress.dart — memorization progress by surah and juz (Learning Hub Phase 6, D-1347).
// GET /api/v1/quran/meta names the surahs and draws the juz map; the summary comes from one of three readers:
//
//   QuranProgressPage.mine      GET /api/v1/me/quran/progress (student; "Log my progress" while `self_log` is on)
//   QuranProgressPage.student   GET /api/v1/quran/students/{id}/progress (that student's teacher; "Record")
//   QuranProgressPage.child     GET /api/v1/parent/children/{id}/quran/progress (a linked child; read only)
//
//   QuranProgressView  plain values (test/ui/quran_layout_test.dart): the hero (one ring + three figures), the 30-juz
//                      map (tap a juz → its surahs), the surah list (in progress / all) and the recent entries.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/guest/guest_state.dart';
import 'package:flutter_education_app/features/parent/parent_consent.dart' show ParentConsentRequired, isConsentRequired;
import 'package:flutter_education_app/features/quran/quran_api.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_record_sheet.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

enum _Source { mine, student, child }

class QuranProgressPage extends StatefulWidget {
  const QuranProgressPage.mine({super.key, this.api})
      : _source = _Source.mine,
        personId = null,
        personName = null;

  const QuranProgressPage.student({super.key, required int studentId, required String name, this.api})
      : _source = _Source.student,
        personId = studentId,
        personName = name;

  const QuranProgressPage.child({super.key, required int childId, required String name, this.api})
      : _source = _Source.child,
        personId = childId,
        personName = name;

  final _Source _source;
  final int? personId;
  final String? personName;
  final QuranApi? api;

  @override
  State<QuranProgressPage> createState() => _QuranProgressPageState();
}

class _QuranProgressPageState extends State<QuranProgressPage> {
  late final QuranApi _api = widget.api ?? QuranApi();
  QuranMeta? _meta;
  QuranProgress? _progress;
  bool _selfLog = false;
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

  Future<QuranProgress> _read() => switch (widget._source) {
        _Source.mine => _api.myProgress(),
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
      if (!mounted) return;
      setState(() {
        _meta = m;
        _progress = p;
        _selfLog = self;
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

  String get _title => switch (widget._source) {
        _Source.mine => t('تقدّمي في الحفظ', 'My memorization'),
        _ => widget.personName?.isNotEmpty == true ? widget.personName! : t('تقدّم الحفظ', 'Memorization'),
      };

  @override
  Widget build(BuildContext context) {
    final canRecord = !GuestState.active &&
        ((widget._source == _Source.mine && _selfLog) || widget._source == _Source.student);
    final m = _meta, p = _progress;
    return SdArea(area: AppArea.quran, child: BasePage(
      width: AppWidth.reading,
      appBar: AppHeader(title: _title),
      child: SafeArea(
        child: _consent
            ? ParentConsentRequired(studentId: widget.personId!, childName: widget.personName, onGranted: _load)
            : m == null || p == null
            ? (_loading ? const AppListSkeleton(items: 5) : AppErrorState(message: _error, onRetry: _load))
            : QuranProgressView(
                meta: m,
                progress: p,
                mine: widget._source == _Source.mine,
                title: _title,
                onRecord: canRecord ? _record : null,
                onRefresh: _load,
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
      {super.key, required this.meta, required this.progress, this.mine = true, this.onRecord, this.onRefresh, this.title});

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
  bool _all = false;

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
    final surahs = _all
            ? m.surahs
            : [for (final s in m.surahs) if ((p.surahs[s.number]?.memorized ?? 0) > 0) s];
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
        child: Text(t('اختر جزء تشوف سوره', 'Pick a juz to see its surahs'), style: AppType.meta(context)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, box) {
          final cols = MediaQuery.sizeOf(context).width >= Breakpoints.mobile ? 10 : 6;
          final side = (box.maxWidth - AppSpace.xs * (cols - 1)) / cols;
          return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (var j = 1; j <= 30; j++)
              SizedBox(
                width: side,
                height: side.clamp(AppTouch.min, AppTouch.primary * 2),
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
          if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: k.line),
          _JuzSurahRow(surah: juzSurahs[i], progress: p.surahs[juzSurahs[i].number], mine: widget.mine),
        ],
      ]),
    );
    final cards = <Widget>[
      juzCard,
      AppCard(
        title: t('السور', 'Surahs'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            AppChoiceChip(
              key: const ValueKey('quran.surahs.progress'),
              label: t('قيد الحفظ', 'In progress'),
              selected: !_all,
              onTap: () => setState(() => _all = false),
            ),
            AppChoiceChip(
              key: const ValueKey('quran.surahs.all'),
              label: t('كل السور', 'All surahs'),
              selected: _all,
              onTap: () => setState(() => _all = true),
            ),
          ]),
          const SizedBox(height: AppSpace.sm),
          if (surahs.isEmpty)
            AppEmpty(
              icon: Icons.menu_book_rounded,
              title: widget.mine ? t('لم تبدأ الحفظ بعد', 'You have not started yet') : t('لا حفظ مسجّل بعد', 'Nothing memorized yet'),
              message: t('ما يُسجَّل من حفظ يظهر هنا سورةً سورة.', 'Recorded memorization shows here, surah by surah.'),
              actionLabel: _all ? null : t('اعرض كل السور', 'Show every surah'),
              onAction: _all ? null : () => setState(() => _all = true),
            )
          else
            for (var i = 0; i < surahs.length; i++) ...[
              if (i > 0) Divider(height: AppBorder.hairline, color: c.divider),
              _SurahRow(surah: surahs[i], progress: p.surahs[surahs[i].number]),
            ],
        ]),
      ),
      AppCard(
        title: t('آخر ما سُجّل', 'Recent entries'),
        child: p.recent.isEmpty
            ? Text(t('لا تسجيلات بعد.', 'No entries yet.'), style: AppType.body(context).copyWith(color: c.textMedium))
            : Column(children: [
                for (var i = 0; i < p.recent.length; i++) ...[
                  if (i > 0) Divider(height: AppBorder.hairline, color: c.divider),
                  QuranEntryRow(entry: p.recent[i], meta: m),
                ],
              ]),
      ),
    ];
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
      actions: [
        if (widget.onRecord != null)
          AppButton.hot(
            key: const ValueKey('quran.record'),
            label: widget.mine ? t('سجّل ما حفظت', 'Log what I memorized') : t('سجّل تسميعاً', 'Record a recitation'),
            icon: Icons.add_rounded,
            onPressed: widget.onRecord,
          ),
      ],
    );
    final wideCols = MediaQuery.sizeOf(context).width >= Breakpoints.contentMax;
    final ordered = wideCols ? [Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 3, child: cards[0]), const SizedBox(width: AppSpace.md), Expanded(flex: 2, child: cards[2])]), cards[1]] : cards;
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
  const _JuzSurahRow({required this.surah, this.progress, required this.mine});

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
            ? (mine ? t('بدأت فيها', 'Begun') : t('بدأ فيها', 'Begun'), k.accent(AppAccent.sun))
            : (mine ? t('ما بدأت', 'Not begun') : t('ما بدأ', 'Not begun'), KitTone(c.textMedium, c.inputBg, c.textMedium));
    return Semantics(
      label: '${surah.name}: $mem / $total',
      child: ExcludeSemantics(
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
    final r = BorderRadius.circular(AppRadius.card);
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

class _SurahRow extends StatelessWidget {
  const _SurahRow({required this.surah, this.progress});

  final QuranSurah surah;
  final QuranSurahProgress? progress;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mem = progress?.memorized ?? 0;
    final total = progress?.total ?? surah.ayahs;
    final done = total > 0 && mem >= total;
    return Semantics(
      label: '${surah.name}: $mem / $total',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
          child: Row(children: [
            Container(
              width: AppTouch.min * 0.75,
              height: AppTouch.min * 0.75,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: done ? c.primaryFill : c.inputBg, shape: BoxShape.circle),
              child: Text(appNumber(surah.number), style: AppType.label(context).copyWith(color: done ? c.onHero : c.textDark)),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Expanded(
                    child: Text(surah.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text('${appNumber(mem)} / ${appNumber(total)}', style: AppType.meta(context).copyWith(color: c.textMedium)),
                ]),
                const SizedBox(height: AppSpace.xxs),
                AppProgressBar(value: mem.toDouble(), max: total <= 0 ? 1 : total.toDouble(), height: AppSpace.xxs, color: c.primary),
              ]),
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
    final range = '${t('الآيات', 'Ayahs')} ${appNumber(e.fromAyah)}–${appNumber(e.toAyah)}';
    final day = quranDate(e.recordedAt);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Text(meta.surahName(e.surah), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(color: c.textDark)),
          ),
          if (day.isNotEmpty) Text(day, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(range, style: AppType.meta(context).copyWith(color: c.textMedium)),
          AppStatusBadge(label: quranGoalLabel(e.kind), tone: AppTone.brand, dense: true),
          if (e.grade != null) AppStatusBadge(label: quranGradeLabel(e.grade!), tone: e.grade! >= 4 ? AppTone.success : AppTone.neutral, dense: true),
          if (pending) AppStatusBadge(label: t('بانتظار الاتصال', 'Waiting to send'), tone: AppTone.warning, icon: Icons.cloud_upload_rounded, dense: true),
        ]),
        if ((e.note ?? '').isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(e.note!, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
        ],
      ]),
    );
  }
}
