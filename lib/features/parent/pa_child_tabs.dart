// lib/features/parent/pa_child_tabs.dart — a linked child's Games, Quran and Grammar as a parent sees them (Pa2Kids
// `screen=games | quran | nahw | locked`). Read only. The pages that load the data stay with their features
// (games_progress.dart, quran_progress.dart, nahw_tab.dart); here are the frame they share and the plain-value bodies.
//
//   PaChildTabPage          the bar (messages, bell), the child switcher, the hero with the child's avatar, the body
//   ParentGamesSummaryView  time played and games finished for 7 / 30 days, day by day when the server sends the days
//   ParentQuranView         the juz map, the last recitations, the surahs being memorized
//   ParentNahwView          one card per level: ring · state · its lessons
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/games/content/games_v4_api.dart' show V4ParentGames;
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'pa_kit.dart';
import 'parent_consent.dart' show ParentConsentRequired;

/// The frame of one child tab. [consent]: the server asks for the parent's consent first (403 `consent_required`): the
/// hero says so and the body is the consent card; [onGranted] reloads the tab.
class PaChildTabPage extends StatelessWidget {
  const PaChildTabPage({
    super.key,
    required this.childId,
    required this.childName,
    required this.tab,
    required this.title,
    required this.body,
    required this.onGranted,
    this.onSwitch,
    this.subtitle,
    this.stats = const [],
    this.bottom,
    this.onRefresh,
    this.consent = false,
  });

  final int childId;
  final String childName;

  /// The tab's name: the bar's title and the hero's first line ("Games, Reem").
  final String tab;
  final String title;
  final String? subtitle;
  final List<Widget> stats;
  final Widget? bottom;
  final Widget body;
  final bool consent;
  final VoidCallback onGranted;
  final Future<void> Function()? onRefresh;

  /// The same tab of another child (the switcher); null = no switcher.
  final Widget Function(int id, String name)? onSwitch;

  @override
  Widget build(BuildContext context) {
    final first = childName.trim().split(' ').first;
    final other = onSwitch;
    return paRole(Builder(builder: (context) {
      final wide = paWide(context);
      return BasePage(
        appBar: ScreenAppBar(onRefresh: onRefresh, title: tab, actions: paBarTools(context)),
        child: Column(children: [
          if (other != null)
            PaSwitcherBand(
              showAll: false,
              selectedId: childId,
              onSelect: (id) {
                if (id == null || id == childId) return;
                final kids = PaKids.maybeOf(context, listen: false);
                final name = kids?.kids.where((k) => k.id == id).firstOrNull?.name ?? '';
                kids?.select(id);
                final next = paCarry(context, other(id, name));
                Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => next));
              },
            ),
          Expanded(
            child: PaHeroPage(
              onRefresh: onRefresh,
              hero: PaHero(
                kicker: childName.isEmpty ? tab : '$tab${paT('، ', ', ')}$childName',
                plainKicker: true,
                title: consent ? paT('بيانات $first تنتظر موافقتك', "$first's data waits for your consent") : title,
                subtitle: consent ? paT('تطلع هنا بعد موافقتك لأنك ولي الأمر.', 'It shows here once you agree as the parent.') : subtitle,
                leading: PaKidAvatar(id: childId, name: childName, size: AppHero.leadingSize(wide)),
                stats: consent ? const [] : stats,
                bottom: consent ? null : bottom,
              ),
              body: consent ? ParentConsentRequired(studentId: childId, childName: childName, onGranted: onGranted) : body,
            ),
          ),
        ]),
      );
    }));
  }
}

// ── games ──────────────────────────────────────────────────────────────────

/// "3 hours 20 minutes" for a sentence.
String _longTime(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  final hours = countText(h, ar1: 'ساعة', ar2: 'ساعتين', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours');
  final mins = countText(m, ar1: 'دقيقة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');
  if (h == 0) return mins;
  if (m == 0) return hours;
  return paT('$hours و$mins', '$hours $mins');
}

/// "3 h 20 min".
String paShortTime(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  final hh = '${appNumber(h)} ${paT('س', 'h')}', mm = '${appNumber(m)} ${paT('د', 'min')}';
  if (h == 0) return mm;
  return m == 0 ? hh : '$hh $mm';
}

/// The hero's sentence for the picked range.
String paGamesTitle(V4ParentGames? s, {required bool month}) {
  if (s == null) return paT('وقت اللعب', 'Time played');
  final min = month ? s.minutes30d : s.minutes7d;
  if (min <= 0) return appDigits(month ? paT('ما فيه لعب في آخر 30 يوم', 'No play in the last 30 days') : paT('ما فيه لعب في آخر 7 أيام', 'No play in the last 7 days'));
  final head = month ? paT('وقت اللعب هالشهر: ', 'Time played this month: ') : paT('وقت اللعب هالأسبوع: ', 'Time played this week: ');
  return '$head${_longTime(min)}';
}

/// The 7 / 30 days switch on the hero.
class PaGamesRange extends StatelessWidget {
  const PaGamesRange({super.key, required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const double _max = 340;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: paWide(context) ? _max : double.infinity),
          child: AppTabs(
            key: const ValueKey('games.summary.range'),
            items: [AppTabItem(appDigits(paT('آخر 7 أيام', 'Last 7 days'))), AppTabItem(appDigits(paT('آخر 30 يوم', 'Last 30 days')))],
            index: index,
            onChanged: onChanged,
            expand: true,
          ),
        ),
      );
}

/// The light summary with plain values: time played and games finished, then the days.
class ParentGamesSummaryView extends StatelessWidget {
  const ParentGamesSummaryView({super.key, this.summary, this.loading = false, this.error, this.onRetry, this.month = false});

  final V4ParentGames? summary;
  final bool loading, month;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final kit = context.colors.kit;
    if (s == null) {
      if (loading) return const AppListSkeleton(items: 2, padding: EdgeInsets.zero);
      if (error != null) return AppCard(child: AppErrorState(message: error, onRetry: onRetry));
      return AppCard(
        child: AppEmpty(
          key: const ValueKey('games.summary.empty'),
          icon: Icons.emoji_events_rounded,
          title: paT('ما فيه ألعاب للحين', 'No games played yet'),
          message: paT('تطلع هنا مدة اللعب والألعاب اللي خلصت.', 'Time played and games finished show here.'),
        ),
      );
    }
    final min = month ? s.minutes30d : s.minutes7d;
    final done = month ? s.finished30d : s.finished7d;
    final prev = month ? s.prevMinutes30d : s.prevMinutes7d;
    final diff = prev == null ? 0 : min - prev;
    final days = month ? s.days30d : s.days7d;
    return PaStack(children: [
      PaGrid(columns: paWide(context) ? 2 : 1, children: [
        _BigFigure(
          key: const ValueKey('games.summary.time'),
          icon: Icons.schedule_rounded,
          tone: kit.primaryTone,
          label: paT('وقت اللعب', 'Time played'),
          value: paShortTime(min),
          tag: diff == 0
              ? null
              : AppStatusBadge(
                  icon: diff > 0 ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
                  label: '${paShortTime(diff.abs())} ${month ? paT('عن الشهر اللي قبله', 'on last month') : paT('عن الأسبوع اللي قبله', 'on last week')}',
                  tone: diff > 0 ? AppTone.success : AppTone.neutral,
                ),
        ),
        _BigFigure(
          key: const ValueKey('games.summary.finished'),
          icon: Icons.emoji_events_outlined,
          tone: kit.accent(AppAccent.sun),
          label: paT('ألعاب خلصت', 'Games finished'),
          value: appNumber(done),
          tag: s.bySubject.isEmpty || month
              ? null
              : AppStatusBadge(label: s.bySubject.take(2).map((e) => '${appNumber(e.count)} ${e.name}').join(paT('، ', ', ')), tone: AppTone.info),
        ),
      ]),
      AppCard(
        title: days.isEmpty ? null : paT('اللعب يوم بيوم', 'Play, day by day'),
        action: days.isEmpty ? null : Flexible(flex: 0, child: Text(paT('بالدقائق', 'in minutes'), style: AppType.meta(context))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (days.isNotEmpty) ...[_DayBars(days: days), const SizedBox(height: AppSpace.md)],
          PaNote(
            icon: Icons.shield_outlined,
            text: paT('هذا ملخص خفيف: وقت اللعب وعدد الألعاب اللي خلصت بس، بدون أسماء الألعاب ولا الشارات.',
                'A light summary: time played and the number of games finished, without the games or the badges.'),
          ),
        ]),
      ),
    ]);
  }
}

/// `.kd-big`: an icon box, the label, one large figure, a tag.
class _BigFigure extends StatelessWidget {
  const _BigFigure({super.key, required this.icon, required this.tone, required this.label, required this.value, this.tag});

  final IconData icon;
  final KitTone tone;
  final String label, value;
  final Widget? tag;

  static const double _figure = 30, _figureWide = 40;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          paIconBox(icon, tone: tone),
          const SizedBox(height: AppSpace.xs),
          Text(label, style: AppType.meta(context)),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.statFigure(context, wide: true)
                  .copyWith(fontSize: paWide(context) ? _figureWide : _figure, fontWeight: FontWeight.w700, height: 1.25)),
          if (tag != null) ...[const SizedBox(height: AppSpace.xxs), tag!],
        ]),
      );
}

/// `.kd-chart`: one bar a day with its figure above and the day under it. More than seven days: they scroll.
class _DayBars extends StatelessWidget {
  const _DayBars({required this.days});

  final List<({DateTime day, int minutes})> days;

  static const double _height = 200, _heightPhone = 170, _bar = 46, _minDay = 40;

  @override
  Widget build(BuildContext context) {
    final wide = paWide(context);
    final height = MediaQuery.textScalerOf(context).scale(wide ? _height : _heightPhone);
    final set = AppAreaScope.of(context);
    final c = context.colors;
    final top = days.fold<int>(1, (m, d) => d.minutes > m ? d.minutes : m);
    final week = days.length <= 7;
    Widget col(({DateTime day, int minutes}) d) => Semantics(
          label: '${AppTime.date(d.day, pattern: 'EEEE d MMM')}: ${paShortTime(d.minutes)}',
          child: ExcludeSemantics(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final label = AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700);
                  final room = box.maxHeight - MediaQuery.textScalerOf(context).scale(AppSpace.lg);
                  return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(appNumber(d.minutes), maxLines: 1, style: label),
                    Container(
                      height: (room * d.minutes / top).clamp(AppSpace.xxs, room < AppSpace.xxs ? AppSpace.xxs : room),
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: _bar),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [set.b, set.a]),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.chip), bottom: Radius.circular(AppSpace.xxs)),
                      ),
                    ),
                  ]);
                }),
              ),
              const SizedBox(height: AppSpace.xxs),
              Text(AppTime.date(d.day, pattern: week ? 'EEEE' : 'd/M'),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontSize: AppType.overline(context).fontSize)),
            ]),
          ),
        );
    final gap = wide ? AppSpace.sm : AppSpace.xxs;
    if (!week) {
      return AppHScroll(
        child: SizedBox(
          height: height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final d in days) SizedBox(width: _minDay, child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs), child: col(d))),
          ]),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, d) in days.indexed) ...[if (i > 0) SizedBox(width: gap), Expanded(child: col(d))],
      ]),
    );
  }
}

// ── Quran ──────────────────────────────────────────────────────────────────

String paQuranTitle(QuranProgress? p) {
  if (p == null) return paT('الحفظ', 'Memorization');
  if (p.juzDone > 0) {
    return countText(p.juzDone,
        ar1: 'جزء كامل محفوظ',
        ar2: 'جزأين كاملة محفوظة',
        arFew: '{n} أجزاء كاملة محفوظة',
        arMany: '{n} جزء كامل محفوظ',
        en1: 'One whole juz memorized',
        en: '{n} whole juz memorized');
  }
  if (p.memorizedTotal == 0) return paT('ما فيه حفظ مسجّل للحين', 'Nothing memorized yet');
  return countText(p.memorizedTotal,
      ar1: 'آية وحدة محفوظة', ar2: 'آيتين محفوظة', arFew: '{n} آيات محفوظة', arMany: '{n} آية محفوظة', en1: 'One ayah memorized', en: '{n} ayahs memorized');
}

String? paQuranSubtitle(QuranMeta? m, QuranProgress? p) {
  final e = p?.recent.firstOrNull;
  if (m == null || e == null) return null;
  final range = '${appNumber(e.fromAyah)}–${appNumber(e.toAyah)}';
  final grade = e.grade == null ? '' : paT('، بتقدير ${quranGradeLabel(e.grade!)}', ', graded ${quranGradeLabel(e.grade!)}');
  return paT('آخر تسميع: سورة ${m.surahName(e.surah)}، الآيات $range$grade.', 'Last recitation: ${m.surahName(e.surah)}, ayahs $range$grade.');
}

List<Widget> paQuranStats(QuranProgress? p) => p == null
    ? const []
    : [
        AppHeroStat(value: appPercent(p.percent, decimals: p.percent > 0 && p.percent < 10 ? 1 : 0), label: paT('من المصحف', 'Of the Quran')),
        AppHeroStat(value: appNumber(p.memorizedTotal), label: paT('آية محفوظة', 'Ayahs memorized')),
        AppHeroStat(value: appNumber(p.surahsDone), label: paT('سورة كاملة', 'Whole surahs')),
        if (p.recitationDays case final int d)
          AppHeroStat(value: appNumber(d), label: paT('يوم تسميع', 'Recitation days'))
        else
          AppHeroStat(value: appNumber(p.juzDone), label: paT('جزء كامل', 'Whole juz')),
      ];

DateTime? _utc(String? iso) {
  if (iso == null || iso.isEmpty) return null;
  final zoned = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(iso);
  return DateTime.tryParse(zoned ? iso : '${iso}Z')?.toUtc();
}

class ParentQuranView extends StatefulWidget {
  const ParentQuranView({super.key, required this.meta, required this.progress});

  final QuranMeta meta;
  final QuranProgress progress;

  @override
  State<ParentQuranView> createState() => _ParentQuranViewState();
}

class _ParentQuranViewState extends State<ParentQuranView> {
  static const double _juzGap = AppSpace.xxs + AppBorder.focus;
  late int _juz = _start();
  bool _all = false;

  static const double _tabs = 220;

  /// The map opens on the last juz with any memorized ayah.
  int _start() {
    for (var j = 30; j >= 1; j--) {
      if ((widget.progress.juz[j] ?? 0) > 0) return j;
    }
    return 30;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final m = widget.meta, p = widget.progress;
    final wide = paWide(context);
    final begun = Color.lerp(kit.ok.color, c.cardBg, .55)!;

    Widget legend(Color fill, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: AppSpace.xs + AppBorder.focus,
            height: AppSpace.xs + AppBorder.focus,
            decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppBorder.line)),
          ),
          const SizedBox(width: AppSpace.xxs),
          Text(label, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
        ]);

    final pct = p.juz[_juz] ?? 0;
    final inJuz = m.surahsInJuz(_juz);
    final state = pct >= 100
        ? paT('محفوظ كامل', 'Fully memorized')
        : pct > 0
            ? paT('محفوظ منه ${appPercent(pct.round())}', '${appPercent(pct.round())} memorized')
            : paT('ما بدأ للحين', 'Not begun yet');
    final map = AppCard(
      title: paT('خريطة الأجزاء', 'The juz map'),
      action: Flexible(
        flex: 2,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, alignment: WrapAlignment.end, children: [
            legend(kit.ok.color, paT('محفوظ', 'Memorized')),
            legend(begun, paT('قيد الحفظ', 'In progress')),
            legend(kit.track, paT('ما بدأ', 'Not begun')),
          ]),
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // rows of square cells, not a LayoutBuilder: the card sits in an equal-height row
        for (var row = 0, cols = wide ? 10 : 6; row * cols < 30; row++)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : _juzGap),
            child: Row(children: [
              for (var j = row * cols + 1; j <= (row + 1) * cols; j++) ...[
                if (j > row * cols + 1) const SizedBox(width: _juzGap),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _JuzCell(juz: j, percent: p.juz[j] ?? 0, begun: begun, selected: j == _juz, onTap: () => setState(() => _juz = j)),
                  ),
                ),
              ],
            ]),
          ),
        const SizedBox(height: AppSpace.sm),
        Container(
          key: ValueKey('pa.quran.juz.$_juz'),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(color: kit.well, borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${paT('الجزء', 'Juz')} ${appNumber(_juz)}', style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
            Text(
              [
                state,
                if (inJuz.isNotEmpty)
                  inJuz.length == 1 ? inJuz.first.name : paT('من ${inJuz.first.name} إلى ${inJuz.last.name}', '${inJuz.first.name} to ${inJuz.last.name}'),
              ].join(paT('، ', ', ')),
              style: AppType.meta(context),
            ),
          ]),
        ),
      ]),
    );

    final recent = AppCard(
      title: paT('آخر التسميع', 'Last recitations'),
      child: p.recent.isEmpty
          ? Text(paT('ما فيه تسميع مسجّل للحين.', 'No recitation yet.'), style: AppType.body(context).copyWith(color: c.textMedium))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final e in p.recent.take(4)) _Recitation(entry: e, meta: m)]),
    );

    final rows = <(QuranSurah, QuranSurahProgress)>[];
    for (final s in m.surahs) {
      final q = p.surahs[s.number];
      if (q == null || q.memorized <= 0 || (!_all && q.memorized >= q.total)) continue;
      rows.add((s, q));
    }
    final surahs = AppCard(
      title: paT('السور', 'Surahs'),
      action: Flexible(
        flex: 2,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _tabs),
            child: AppTabs(
              expand: true,
              items: [AppTabItem(paT('قيد الحفظ', 'In progress')), AppTabItem(paT('الكل', 'All'))],
              index: _all ? 1 : 0,
              onChanged: (i) => setState(() => _all = i == 1),
            ),
          ),
        ),
      ),
      child: rows.isEmpty
          ? Text(paT('ما فيه سور تنحفظ الحين.', 'No surah in progress now.'), style: AppType.body(context).copyWith(color: c.textMedium))
          : PaGrid(stretch: false, columns: wide ? 3 : 1, gap: AppSpace.xs, children: [for (final (s, q) in rows) _SurahTile(surah: s, progress: q)]),
    );

    return PaStack(children: [
      PaColumns(start: [map], end: [recent], startFlex: 2, endFlex: 1),
      surahs,
    ]);
  }
}

/// `.kd-juz button`: a whole juz filled, a begun one in the soft tone, the rest on the track; the picked one ringed.
class _JuzCell extends StatelessWidget {
  const _JuzCell({required this.juz, required this.percent, required this.begun, required this.selected, required this.onTap});

  final int juz;
  final double percent;
  final Color begun;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final done = percent >= 100, part = percent > 0 && !done;
    final fill = done ? kit.ok.color : (part ? begun : kit.track);
    return Semantics(
      button: true,
      selected: selected,
      label: '${paT('الجزء', 'Juz')} ${appNumber(juz)}، ${appPercent(percent.round())}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(AppRadius.chip),
            boxShadow: selected
                ? [
                    BoxShadow(color: AppAreaScope.of(context).a, spreadRadius: AppBorder.focus * 2),
                    BoxShadow(color: c.cardBg, spreadRadius: AppBorder.focus),
                    BoxShadow(color: fill),
                  ]
                : null,
          ),
          child: Text(appNumber(juz),
              style: AppType.label(context)
                  .copyWith(fontWeight: FontWeight.w700, color: done ? appInkOnFill(context, fill) : (part ? appInkOn(context, kit.ok.ink, fill) : c.textMedium))),
        ),
      ),
    );
  }
}

/// `.kd-rec`: the grade as a pill, the surah and its ayahs, when and what kind.
class _Recitation extends StatelessWidget {
  const _Recitation({required this.entry, required this.meta});

  final QuranEntry entry;
  final QuranMeta meta;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final e = entry;
    final g = e.grade;
    final total = meta.surahs.where((s) => s.number == e.surah).firstOrNull?.ayahs ?? 0;
    final whole = e.fromAyah == 1 && e.toAyah == total;
    final at = _utc(e.recordedAt);
    final name = meta.surahName(e.surah);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(children: [
        PaScorePill(
          label: g == null ? '—' : quranGradeLabel(g),
          tone: g == null ? KitTone(c.textMedium, kit.well, c.textMedium) : (g >= 4 ? kit.ok : (g == 3 ? kit.accent(AppAccent.sun) : kit.live)),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(whole ? paT('$name كاملة', '$name, whole') : '$name ${appNumber(e.fromAyah)}–${appNumber(e.toAyah)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
            Text([if (at != null) AppTime.date(at, pattern: 'EEEE d MMM'), quranGoalLabel(e.kind)].join(paT('، ', ', ')),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
      ]),
    );
  }
}

/// `.kd-sura`: the number, the name, "20 of 40 ayahs", the bar.
class _SurahTile extends StatelessWidget {
  const _SurahTile({required this.surah, required this.progress});

  final QuranSurah surah;
  final QuranSurahProgress progress;

  static const double _box = 34;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final q = progress;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs + AppBorder.focus),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Row(children: [
        Container(
          width: _box,
          height: _box,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: set.tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
          child: Text(appNumber(surah.number), style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: AppSpace.xs + AppBorder.focus),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(surah.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
              ),
              Text(countText(q.total,
                  ar1: '${appNumber(q.memorized)} من آية وحدة', arFew: '${appNumber(q.memorized)} من {n} آيات', arMany: '${appNumber(q.memorized)} من {n} آية',
                  en1: '${q.memorized} of 1 ayah', en: '${q.memorized} of {n} ayahs'), style: AppType.meta(context)),
            ]),
            const SizedBox(height: AppSpace.xxs),
            AppProgressBar(
                value: q.memorized.toDouble(), max: q.total <= 0 ? 1 : q.total.toDouble(), height: AppSpace.xs, color: q.fraction >= 1 ? c.kit.ok.color : set.a),
          ]),
        ),
      ]),
    );
  }
}

// ── grammar ────────────────────────────────────────────────────────────────

({int done, int total, int? avg, int open, NahwLevel? at, NahwLessonRef? last}) _nahwSum(List<NahwLevel> levels) {
  var done = 0, total = 0, open = 0;
  final scores = <int>[];
  NahwLevel? at;
  NahwLessonRef? last;
  for (final l in levels) {
    done += l.completed;
    total += l.total;
    if (l.lessons.any((x) => x.progress != null)) {
      open++;
      at = l;
    }
    for (final x in l.lessons) {
      final p = x.progress;
      if (p == null) continue;
      if (p.maxScore > 0) scores.add(p.percent);
      if (p.completed) last = x;
    }
  }
  final avg = scores.isEmpty ? null : (scores.reduce((a, b) => a + b) / scores.length).round();
  return (done: done, total: total, avg: avg, open: open, at: at, last: last);
}

String paNahwTitle(List<NahwLevel>? levels) {
  final at = levels == null ? null : _nahwSum(levels).at;
  return at == null ? paT('النحو', 'Arabic grammar') : paT('النحو: ${at.title}', 'Grammar: ${at.title}');
}

/// The lessons of the whole course after "of": "٥ دروس", "١٢ درس".
String _lessons(int n) =>
    countText(n, ar1: 'درس واحد', ar2: 'درسين', arFew: '{n} دروس', arMany: '{n} درس', en1: '1 lesson', en: '{n} lessons');

String? paNahwSubtitle(List<NahwLevel>? levels) {
  if (levels == null) return null;
  final s = _nahwSum(levels);
  if (s.total == 0) return null;
  if (s.done == 0) return paT('ما خلّص أي درس للحين من أصل ${_lessons(s.total)}.', 'No lesson finished yet of ${s.total}.');
  final last = s.last == null ? '' : paT('، وآخر درس «${s.last!.title}»', ', the last one “${s.last!.title}”');
  return paT('خلّص ${appNumber(s.done)} من أصل ${_lessons(s.total)}$last.', '${s.done} of ${s.total} lessons finished$last.');
}

List<Widget> paNahwStats(List<NahwLevel>? levels) {
  if (levels == null || levels.isEmpty) return const [];
  final s = _nahwSum(levels);
  return [
    AppHeroStat(value: appPercent(s.total == 0 ? 0 : (s.done * 100 / s.total).round()), label: paT('الإنجاز', 'Progress')),
    AppHeroStat(value: appNumber(s.done), label: paT('دروس مكتملة', 'Lessons finished')),
    AppHeroStat(value: s.avg == null ? '—' : appPercent(s.avg!), label: paT('متوسط التمارين', 'Exercises average')),
    AppHeroStat(value: appNumber(s.open), label: paT('مستويات بدأت', 'Levels begun')),
  ];
}

class ParentNahwView extends StatelessWidget {
  const ParentNahwView({super.key, required this.levels, this.error, this.onRetry});

  /// Null = loading (or [error]).
  final List<NahwLevel>? levels;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final all = levels;
    if (all == null) {
      return error == null ? const AppListSkeleton(items: 3, padding: EdgeInsets.zero) : AppCard(child: AppErrorState(message: error, onRetry: onRetry));
    }
    if (all.isEmpty) {
      return AppCard(child: AppEmpty(icon: Icons.short_text_rounded, title: paT('ما فيه دروس متاحة للحين', 'No lessons yet')));
    }
    return PaStack(children: [for (final (i, l) in all.indexed) _LevelCard(level: l, n: i + 1)]);
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.level, required this.n});

  final NahwLevel level;
  final int n;

  @override
  Widget build(BuildContext context) {
    final l = level;
    final kit = context.colors.kit;
    final done = l.total > 0 && l.completed >= l.total;
    final begun = !done && l.lessons.any((x) => x.progress != null);
    final pct = appPercent((l.fraction * 100).round());
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          AppProgressRing(
            value: l.fraction,
            size: AppDashSize.disc,
            stroke: AppSpace.xs - AppBorder.focus,
            tone: done ? kit.ok : null,
            label: pct,
            semanticLabel: pct,
            labelStyle: AppType.label(context).copyWith(color: context.colors.textDark, fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${paT('المستوى', 'Level')} ${appNumber(n)}', style: AppType.meta(context)),
              Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          AppStatusBadge(
            label: done ? paT('مكتمل', 'Finished') : begun ? paT('يتعلّمه الحين', 'Learning') : paT('ما بدأ', 'Not begun'),
            tone: done ? AppTone.success : begun ? AppTone.warning : AppTone.neutral,
          ),
        ]),
        if (l.lessons.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          PaGrid(columns: paWide(context) ? 2 : 1, gap: AppSpace.xs, children: [for (final x in l.lessons) _LessonRow(lesson: x)]),
        ],
      ]),
    );
  }
}

/// `.kd-les`: the state as a small disc, the lesson, "finished" or its best score.
class _LessonRow extends StatelessWidget {
  const _LessonRow({required this.lesson});

  final NahwLessonRef lesson;

  static const double _disc = AppSpace.lg;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final p = lesson.progress;
    final done = p?.completed == true;
    final sun = kit.accent(AppAccent.sun);
    final fill = done ? kit.ok.color : (p != null ? sun.tint : kit.track);
    final ink = done ? appInkOnFill(context, kit.ok.color) : (p != null ? sun.ink : c.textMedium);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs + AppBorder.focus),
      decoration: BoxDecoration(
        color: kit.well,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: kit.line, width: AppBorder.strong),
      ),
      child: Row(children: [
        Container(
          width: _disc,
          height: _disc,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
          child: Icon(done ? Icons.check_rounded : (p != null ? Icons.schedule_rounded : Icons.remove_rounded), size: AppIconSize.xs, color: ink),
        ),
        const SizedBox(width: AppSpace.xs + AppBorder.focus),
        Expanded(child: Text(lesson.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w600))),
        if (p != null) ...[
          const SizedBox(width: AppSpace.xs),
          Text(done ? paT('مكتمل', 'Finished') : appPercent(p.percent), style: AppType.meta(context)),
        ],
      ]),
    );
  }
}
