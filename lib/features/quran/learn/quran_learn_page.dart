// lib/features/quran/learn/quran_learn_page.dart — "Learn": what the team wrote about a surah or a page of the mushaf, and
// its reading rules, each with its source. Kill switch `quran.learn`.
//
//   QuranLearnPage    GET /quran/notes?surah|page; the surah or page is changed in place
//   QuranNotesView    plain values. Look: Stu2Quran `mode=lesson`
//
// A note is drawn as the server sent it; one without a source has no source line (none is made up).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/display/app_fonts.dart';
import 'package:flutter_education_app/design/app_bidi.dart' show AutoDirText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/hubs/reminders_hub.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show quranOff;
import 'package:flutter_education_app/features/quran/quran_routes.dart';
import 'package:flutter_education_app/features/quran/reader/quran_index_page.dart' show quranReadFailure;
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

/// The notes in the app's language; when there are none, the ones in the other language.
List<QuranNote> quranNotesHere(List<QuranNote> all) {
  final mine = [for (final n in all) if (n.lang == AppConfig.lang) n];
  return mine.isEmpty ? all : mine;
}

class QuranLearnPage extends StatefulWidget {
  const QuranLearnPage({super.key, this.surah, this.page, this.api, this.notes});

  final int? surah, page;
  final QuranHubApi? api;
  final RemindersHubApi? notes;

  @override
  State<QuranLearnPage> createState() => _QuranLearnPageState();
}

class _QuranLearnPageState extends State<QuranLearnPage> {
  late final QuranHubApi _api = widget.api ?? QuranHubApi();
  late final RemindersHubApi _notesApi = widget.notes ?? RemindersHubApi();
  QuranPlace? _place;
  QuranSurahIndex? _index;
  List<QuranNote>? _notes;
  Object? _error;
  int _seq = 0;

  bool get _off => quranOff() || quranLearnOff();

  @override
  void initState() {
    super.initState();
    final s = widget.surah, p = widget.page;
    if (p != null) {
      _place = QuranPlace.page(p);
    } else if (s != null) {
      _place = QuranPlace.surah(s);
    }
    if (!_off) _load();
  }

  /// Where the person last read, else the first surah.
  Future<QuranPlace> _lastRead() async {
    final owner = QuranReading.ownerOf(context);
    await QuranReading.restore(owner);
    final at = QuranReading.placeOf(owner);
    if (at == null) return const QuranPlace.surah(1);
    return at.by == QuranReadBy.page ? QuranPlace.page(at.number) : QuranPlace.surah(at.surah ?? 1);
  }

  Future<void> _load([QuranPlace? to]) async {
    final seq = ++_seq;
    setState(() {
      _error = null;
      _notes = null;
    });
    try {
      var p = to ?? _place ?? await _lastRead();
      if (!mounted || seq != _seq) return;
      _place = p;
      if (p.by == QuranReadBy.juz) {
        // notes belong to a surah or a page: a juz opens on its first page
        final first = (await _api.juz(p.number)).ayat.firstOrNull?.page;
        if (!mounted || seq != _seq) return;
        p = _place = QuranPlace.page(first ?? 1);
      }
      final index = _api.surahs()..ignore();
      final l = await (p.by == QuranReadBy.page ? _notesApi.pageNotes(p.number) : _notesApi.surahNotes(p.number));
      final i = await index;
      if (!mounted || seq != _seq) return;
      setState(() {
        _notes = l;
        _index = i;
      });
    } catch (e) {
      if (mounted && seq == _seq) setState(() => _error = e);
    }
  }

  Future<void> _change() async {
    final p = await pickQuranPlace(context);
    if (p != null && mounted) await _load(p);
  }

  @override
  Widget build(BuildContext context) {
    final l = _notes, e = _error;
    final Widget body;
    if (_off) {
      body = AppEmpty(icon: Icons.lightbulb_outline_rounded, title: 'hub_q_learn_off'.tr, message: 'hub_q_unavailable_sub'.tr);
    } else if (e != null) {
      body = quranReadFailure(e, _load);
    } else if (l == null) {
      body = const AppListSkeleton(items: 4);
    } else {
      final place = _place!;
      body = QuranNotesView(
        place: place,
        index: _index,
        notes: quranNotesHere(l),
        onChange: _change,
        onRead: () => openQuranReader(context, place),
      );
    }
    return SdArea(
      area: AppArea.quran,
      child: BasePage(width: AppWidth.reading, appBar: ScreenAppBar(title: 'hub_q_learn'.tr, helpPageId: 'quran.learn'), child: SafeArea(child: body)),
    );
  }
}

class QuranNotesView extends StatelessWidget {
  const QuranNotesView({super.key, required this.place, required this.notes, this.index, this.onChange, this.onRead});

  /// A surah or a page.
  final QuranPlace place;
  final QuranSurahIndex? index;
  final List<QuranNote> notes;
  final VoidCallback? onChange, onRead;

  @override
  Widget build(BuildContext context) {
    final page = place.by == QuranReadBy.page;
    final s = page ? null : index?.surah(place.number);
    final rules = [for (final n in notes) if (n.kind == 'tajweed') n], info = [for (final n in notes) if (n.kind != 'tajweed') n];
    return SdHeroList(
      hero: AppHero(title: quranPlaceTitle(place, index), subtitle: s == null ? 'hub_q_learn_sub'.tr : quranSurahFacts(s), wipe: false),
      children: [
        AppCard(
          child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            AppButton.primary(
                key: const ValueKey('quran.learn.read'),
                label: (page ? 'hub_q_open_page' : 'hub_q_open_surah').tr,
                icon: Icons.menu_book_rounded,
                onPressed: onRead),
            AppButton.secondary(
                key: const ValueKey('quran.learn.change'), label: 'hub_q_learn_change'.tr, icon: Icons.toc_rounded, onPressed: onChange),
          ]),
        ),
        if (notes.isEmpty) ...[
          const SizedBox(height: AppSpace.md),
          AppCard(
            child: AppEmpty(
              key: const ValueKey('quran.learn.empty'),
              icon: Icons.lightbulb_outline_rounded,
              title: 'hub_q_notes_none'.tr,
              message: 'hub_q_notes_none_sub'.tr,
            ),
          ),
        ],
        for (final (title, list, icon, accent) in [
          ('hub_q_notes_info'.tr, info, Icons.lightbulb_outline_rounded, AppAccent.mint),
          ('hub_q_notes_rules'.tr, rules, Icons.record_voice_over_outlined, AppAccent.grape),
        ])
          if (list.isNotEmpty)
            SdSection(
              title: title,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                for (final (i, n) in list.indexed) ...[
                  if (i > 0) AppSpace.gapSm,
                  _NoteCard(key: ValueKey('quran.note.${n.id}'), note: n, icon: icon, accent: accent, index: index, onPage: page),
                ],
              ]),
            ),
      ],
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({super.key, required this.note, required this.icon, required this.accent, this.index, this.onPage = false});

  final QuranNote note;
  final IconData icon;
  final AppAccent accent;
  final QuranSurahIndex? index;

  /// Shown on a page of the mushaf: a surah's note says which surah.
  final bool onPage;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = note, a = n.ayahFrom, b = n.ayahTo ?? n.ayahFrom;
    final where = quranJoin([
      if (onPage && n.scope == 'surah') quranPlaceTitle(QuranPlace.surah(n.refNo), index),
      if (a != null)
        a == b
            ? 'hub_q_ayah_n'.tr.replaceAll('{n}', appDigits('$a'))
            : 'hub_q_ayat_range'.tr.replaceAll('{a}', appDigits('$a')).replaceAll('{b}', appDigits('$b')),
    ]);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (n.title.isNotEmpty || where.isNotEmpty) ...[
          Row(children: [
            AppIconBox(icon: icon, tone: c.kit.accent(accent)),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (n.title.isNotEmpty) Semantics(header: true, child: AutoDirText(n.title, style: AppType.section(context))),
                if (where.isNotEmpty) Text(where, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
          ]),
          AppSpace.gapSm,
        ],
        AutoDirText(n.body, style: AppType.body(context).copyWith(color: c.textDark, height: 1.9, fontFamilyFallback: AppFonts.fallback)),
        if (n.sourceRef.isNotEmpty) ...[
          AppSpace.gapSm,
          Container(
            key: ValueKey('quran.note.${n.id}.source'),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.control)),
            child: Text('hub_q_source'.tr.replaceAll('{s}', n.sourceRef), style: AppType.meta(context).copyWith(color: c.textMedium)),
          ),
        ],
      ]),
    );
  }
}
