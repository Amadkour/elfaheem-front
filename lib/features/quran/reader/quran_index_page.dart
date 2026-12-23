// lib/features/quran/reader/quran_index_page.dart — the mushaf's contents: by surah (with a search), by page and by juz,
// with "continue reading" where the person stopped (quran_place.dart).
//
//   QuranIndexPage   GET /quran/surahs; opens the reader, or with [pick] answers the place chosen (the reader's
//                    "Contents" button, so switching never piles readers up)
//   QuranIndexView   plain values (test/ui/hubs_quran_layout_test.dart). Look: Stu2Quran `screen=memo` (the hero, the
//                    card riding up over it, the number tiles, the dashed rows).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/courses/student/stu_bits.dart' show StuDashLine;
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'quran_place.dart';

/// The Quran section is switched off for everyone.
Widget quranUnavailable() =>
    AppEmpty(icon: Icons.menu_book_outlined, title: 'hub_q_unavailable'.tr, message: 'hub_q_unavailable_sub'.tr);

/// What a failed read draws: the switched-off page, "you are offline", or the error with a retry.
Widget quranReadFailure(Object error, VoidCallback onRetry) {
  final e = ApiException.from(error);
  if (e.code == 'feature_disabled') return quranUnavailable();
  if (isConnectionFailure(error)) return AppNeedsConnection(onRetry: onRetry);
  return AppErrorState(message: apiErrorText(e), onRetry: onRetry);
}

class QuranIndexPage extends StatefulWidget {
  const QuranIndexPage({super.key, this.api, this.pick = false});

  final QuranHubApi? api;
  final bool pick;

  @override
  State<QuranIndexPage> createState() => _QuranIndexPageState();
}

class _QuranIndexPageState extends State<QuranIndexPage> {
  late final QuranHubApi _api = widget.api ?? QuranHubApi();
  QuranSurahIndex? _index;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (!quranOff()) _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    final kept = widget.pick ? null : QuranReading.restore(QuranReading.ownerOf(context));
    try {
      final r = await _api.surahs();
      await kept;
      if (mounted) setState(() => _index = r);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _open(QuranPlace p) async {
    if (widget.pick) {
      Navigator.of(context).pop(p);
      return;
    }
    await openQuranReader(context, p);
    if (mounted) setState(() {}); // where they stopped moved
  }

  @override
  Widget build(BuildContext context) {
    final i = _index, e = _error;
    return SdArea(
      area: AppArea.quran,
      child: BasePage(
        width: AppWidth.wide,
        appBar: ScreenAppBar(onRefresh: _load, title: 'hub_q_mushaf'.tr, helpPageId: 'quran.reader'),
        child: SafeArea(
          child: quranOff()
              ? quranUnavailable()
              : e != null
                  ? quranReadFailure(e, _load)
                  : i == null
                      ? const AppListSkeleton(items: 8)
                      : QuranIndexView(
                          index: i,
                          stopped: widget.pick ? null : QuranReading.placeOf(QuranReading.ownerOf(context)),
                          onOpen: _open,
                        ),
        ),
      ),
    );
  }
}

/// A surah's name (or what was typed) ready to be compared: no harakat, one alif, no spaces or dashes. Names only: the
/// text of the Quran is never changed.
String _plainName(String s) {
  final out = StringBuffer();
  for (final r in latinDigits(s).toLowerCase().runes) {
    if ((r >= 0x064B && r <= 0x0652) || r == 0x0670 || r == 0x0640) continue; // harakat, dagger alif, tatweel
    out.write(switch (String.fromCharCode(r)) {
      'أ' || 'إ' || 'آ' || 'ٱ' => 'ا',
      'ة' => 'ه',
      'ى' => 'ي',
      ' ' || '-' || "'" || '’' => '',
      final ch => ch,
    });
  }
  return out.toString();
}

/// The surahs whose name holds [query], or the one with that number.
List<QuranSurahInfo> quranFindSurahs(List<QuranSurahInfo> all, String query) {
  final q = _plainName(query).replaceFirst(RegExp('^سوره'), '');
  if (q.isEmpty) return all;
  final n = int.tryParse(q);
  if (n != null) return [for (final s in all) if (s.number == n) s];
  return [for (final s in all) if (_plainName(s.name.ar).contains(q) || _plainName(s.name.en).contains(q)) s];
}

class QuranIndexView extends StatefulWidget {
  const QuranIndexView({super.key, required this.index, required this.onOpen, this.stopped, this.initialTab = QuranReadBy.surah});

  final QuranSurahIndex index;
  final ValueChanged<QuranPlace> onOpen;

  /// Where the person stopped (null: no "continue" card).
  final QuranPlace? stopped;
  final QuranReadBy initialTab;

  @override
  State<QuranIndexView> createState() => _QuranIndexViewState();
}

class _QuranIndexViewState extends State<QuranIndexView> {
  late QuranReadBy _by = widget.initialTab;
  String _q = '';
  final _page = TextEditingController();
  String? _pageError;

  /// The hundred of pages shown (0 = 1–100).
  int _hundred = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _openPage() {
    final n = int.tryParse(latinDigits(_page.text.trim()));
    final last = widget.index.pages;
    if (n == null || n < 1 || n > last) {
      setState(() => _pageError = 'hub_q_page_range'.tr.replaceAll('{a}', appDigits('1')).replaceAll('{b}', appDigits('$last')));
      return;
    }
    setState(() => _pageError = null);
    widget.onOpen(QuranPlace.page(n));
  }

  @override
  Widget build(BuildContext context) {
    final stopped = widget.stopped;
    return SdHeroList(
      width: AppWidth.wide,
      hero: AppHero(title: 'hub_q_mushaf'.tr, subtitle: 'hub_q_mushaf_sub'.tr, wipe: false),
      children: [
        if (stopped != null) ...[
          _ContinueCard(place: stopped, index: widget.index, onTap: () => widget.onOpen(stopped)),
          const SizedBox(height: AppSpace.md),
        ],
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            AppTabs(
              key: const ValueKey('quran.index.tabs'),
              expand: true,
              index: _by.index,
              onChanged: (i) => setState(() => _by = QuranReadBy.values[i]),
              items: [AppTabItem('hub_q_by_surah'.tr), AppTabItem('hub_q_by_page'.tr), AppTabItem('hub_q_by_juz'.tr)],
            ),
            const SizedBox(height: AppSpace.md),
            switch (_by) { QuranReadBy.surah => _surahs(), QuranReadBy.page => _pages(context), QuranReadBy.juz => _juz(context) },
          ]),
        ),
      ],
    );
  }

  Widget _surahs() {
    final list = quranFindSurahs(widget.index.surahs, _q);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppSearchField(
        key: const ValueKey('quran.index.search'),
        hint: 'hub_q_search'.tr,
        debounce: Duration.zero,
        onChanged: (v) => setState(() => _q = v),
      ),
      const SizedBox(height: AppSpace.sm),
      if (list.isEmpty)
        AppEmpty(
          icon: Icons.search_off_rounded,
          title: 'hub_q_search_none'.tr,
          message: 'hub_q_search_none_sub'.tr.replaceAll('{a}', appDigits('1')).replaceAll('{b}', appDigits('${widget.index.surahs.length}')),
        )
      else
        LayoutBuilder(builder: (context, box) {
          final cols = box.maxWidth >= Breakpoints.contentMax ? 3 : (box.maxWidth >= Breakpoints.mobile ? 2 : 1);
          final rows = (list.length / cols).ceil();
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var k = 0; k < cols; k++) ...[
              if (k > 0) const SizedBox(width: AppSpace.lg),
              Expanded(
                // down the column, as a printed index runs
                child: Column(children: [
                  for (var i = k * rows; i < (k + 1) * rows && i < list.length; i++) ...[
                    if (i > k * rows) const StuDashLine(),
                    _SurahRow(surah: list[i], onTap: () => widget.onOpen(QuranPlace.surah(list[i].number))),
                  ],
                ]),
              ),
            ],
          ]);
        }),
    ]);
  }

  Widget _pages(BuildContext context) {
    final last = widget.index.pages;
    final first = _hundred * 100 + 1, end = (first + 99).clamp(1, last);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppWidth.strip),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: AppNumberField(
                key: const ValueKey('quran.index.page.no'),
                controller: _page,
                label: 'hub_q_page_no'.tr,
                min: 1,
                max: last,
                onSubmitted: (_) => _openPage(),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            AppButton.primary(key: const ValueKey('quran.index.page.open'), label: 'hub_q_open'.tr, onPressed: _openPage),
          ]),
        ),
      ),
      if (_pageError != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Semantics(liveRegion: true, child: Text(_pageError!, style: AppType.meta(context).copyWith(color: context.colors.danger))),
        ),
      const SizedBox(height: AppSpace.md),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var h = 0; h * 100 < last; h++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpace.xs),
              child: AppChip(
                key: ValueKey('quran.index.hundred.$h'),
                label: appDigits('${h * 100 + 1}–${((h + 1) * 100).clamp(1, last)}'),
                selected: h == _hundred,
                onTap: () => setState(() => _hundred = h),
              ),
            ),
        ]),
      ),
      const SizedBox(height: AppSpace.md),
      _NumberTiles(
        keyPrefix: 'quran.index.page',
        first: first,
        last: end,
        label: (n) => quranPlaceTitle(QuranPlace.page(n), null),
        onTap: (n) => widget.onOpen(QuranPlace.page(n)),
      ),
    ]);
  }

  Widget _juz(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('hub_q_juz_hint'.tr, style: AppType.meta(context)),
        const SizedBox(height: AppSpace.sm),
        _NumberTiles(
          keyPrefix: 'quran.index.juz',
          first: 1,
          last: widget.index.juz,
          label: (n) => quranPlaceTitle(QuranPlace.juz(n), null),
          onTap: (n) => widget.onOpen(QuranPlace.juz(n)),
        ),
      ]);
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.place, required this.index, required this.onTap});

  final QuranPlace place;
  final QuranSurahIndex index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final where = quranStoppedText(place, index);
    return AppCard(
      key: const ValueKey('quran.index.continue'),
      onTap: onTap,
      child: Semantics(
        button: true,
        label: '${'hub_q_continue'.tr}: $where',
        excludeSemantics: true,
        child: Row(children: [
          const AppIconBox(icon: Icons.bookmark_outline_rounded),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('hub_q_continue'.tr, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
              Text(where, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: c.textLight),
        ]),
      ),
    );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({required this.surah, required this.onTap});

  final QuranSurahInfo surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = surah;
    final tone = AppAreaScope.of(context).tone;
    final page = 'hub_q_page_n'.tr.replaceAll('{n}', appDigits('${s.pageFrom}'));
    return Semantics(
      button: true,
      label: quranJoin([appDigits('${s.number}'), quranSurahTitle(s.name.text), quranSurahFacts(s), page]),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('quran.index.surah.${s.number}'),
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Row(children: [
            Container(
              width: AppDashSize.glyph,
              height: AppDashSize.glyph,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.glyph)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(appDigits('${s.number}'), style: AppType.bodyStrong(context).copyWith(color: appInkOn(context, tone.ink, tone.tint))),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(s.name.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                Text(quranSurahFacts(s), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            Text(page, style: AppType.meta(context).copyWith(color: c.textMedium)),
          ]),
        ),
      ),
    );
  }
}

/// Numbers as the memo page's juz tiles.
class _NumberTiles extends StatelessWidget {
  const _NumberTiles({required this.keyPrefix, required this.first, required this.last, required this.label, required this.onTap});

  final String keyPrefix;
  final int first, last;
  final String Function(int n) label;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth >= Breakpoints.mobile ? 10 : (box.maxWidth / (AppTouch.min + AppSpace.xs)).floor().clamp(4, 6);
      final side = (box.maxWidth - AppSpace.xs * (cols - 1)) / cols;
      return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (var n = first; n <= last; n++)
          Semantics(
            button: true,
            label: label(n),
            excludeSemantics: true,
            child: SizedBox(
              width: side,
              height: side.clamp(AppTouch.min, AppTouch.primary),
              child: Material(
                color: c.cardBg,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
                child: InkWell(
                  key: ValueKey('$keyPrefix.$n'),
                  onTap: () => onTap(n),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(appDigits('$n'), style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]);
    });
  }
}
