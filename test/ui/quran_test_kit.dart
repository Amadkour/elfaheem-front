// What the strong Quran tests share (quran_reader_text_test.dart, quran_reader_behaviour_test.dart,
// quran_reader_page_test.dart, quran_parsers_test.dart, quran_memo_flows_test.dart): the fixture (Tanzil, verbatim),
// a host that holds the reader's state like the page does, and the small pump / tap helpers.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/reader/quran_meanings.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/features/quran/reader/quran_reader_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final Map<String, dynamic> quranFx = jsonDecode(File('test/fixtures/hubs/quran_reader.json').readAsStringSync()) as Map<String, dynamic>;
final quranFxIndex = QuranSurahIndex.fromJson(quranFx['surahs']);

/// Every passage of the fixture: its key and the place it is.
const Map<String, QuranPlace> quranFxPlaces = {
  'surah_1': QuranPlace.surah(1),
  'surah_32': QuranPlace.surah(32),
  'surah_67': QuranPlace.surah(67),
  'surah_112': QuranPlace.surah(112),
  'page_604': QuranPlace.page(604),
};

QuranPassage quranFxPassage(String key) => QuranPassage.fromJson(quranFx[key]);

/// The ayat of [key] exactly as the file holds them (never through a model).
List<String> quranFxRawTexts(String key) => [for (final a in (quranFx[key] as Map)['ayat'] as List) (a as Map)['text'] as String];

void loadQuranStrings() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;

const quranFxReciters = [
  GameReciter(key: 'a', nameAr: 'محمود خليل الحصري (المصحف المعلم)', nameEn: 'Mahmoud Khalil Al-Husary (Teaching Mushaf)'),
  GameReciter(key: 'b', nameAr: 'محمد صديق المنشاوي', nameEn: 'Mohamed Siddiq Al-Minshawi'),
];

/// Stand-in meanings (the real ones are the server's): long enough to wrap and to be cut. [only] = the ayat that
/// have one (null = all).
QuranMeanings quranFxMeanings(QuranPassage p, {Set<int>? only}) => QuranMeanings(
      items: {
        for (final (i, a) in p.ayat.indexed)
          if (only == null || only.contains(i))
            a.ref: QuranMeaning(surah: a.surah, ayah: a.ayah, brief: 'meaning ${a.ref} ' * 30, words: a.ayah.isOdd ? 'word one: its meaning\nword two: its meaning' : null),
      },
      brief: const QuranSource(name: 'The short work', publisher: 'Its publisher', via: 'QuranEnc.com'),
    );

QuranTafsir quranFxTafsir(QuranAyah a, {bool short = false}) => QuranTafsir(
      surah: a.surah,
      ayah: a.ayah,
      full: short ? 'explanation ${a.ref}' : 'explanation ${a.ref} ' * 80,
      words: 'word one: its meaning',
      sources: const [QuranSource(name: 'The full work', publisher: 'Its publisher', via: 'QuranEnc.com')],
    );

/// What the host was asked to do, in order.
class ReaderLog {
  final go = <QuranPlace>[];
  final played = <int>[];
  final stopped = <String>[];
  final tafsir = <int>[];
  int tafsirClosed = 0;
}

/// The reader with its state held as the page holds it.
class QuranReaderHost extends StatefulWidget {
  const QuranReaderHost(
    this.place,
    this.fxKey, {
    super.key,
    this.log,
    this.audio = true,
    this.focus = false,
    this.paper,
    this.sizeStep,
    this.meanings = false,
    this.meaningsOnly,
    this.at,
    this.tafsirAt,
    this.tafsirFails = false,
    this.shortTafsir = false,
    this.last = false,
    this.player,
  });

  final QuranPlace place;
  final String fxKey;
  final ReaderLog? log;
  final bool audio, focus, meanings, tafsirFails, shortTafsir;

  /// The ayat (indexes) that have a meaning; null = all of them.
  final Set<int>? meaningsOnly;
  final QuranPaper? paper;
  final int? sizeStep;

  /// [at] = the ayah stepped to, [tafsirAt] = the explanation open from the start.
  final int? at, tafsirAt;

  /// Nothing comes after this passage (the last surah of the mushaf).
  final bool last;

  /// The test's own player (it is not disposed here).
  final PathPlayer? player;

  @override
  State<QuranReaderHost> createState() => QuranReaderHostState();
}

class QuranReaderHostState extends State<QuranReaderHost> {
  late final QuranPassage passage = quranFxPassage(widget.fxKey);
  late final PathPlayer player = widget.player ?? PathPlayer();
  late int? step = widget.sizeStep;
  late bool focus = widget.focus;
  late QuranPaper? paper = widget.paper;
  late int? tafsirAt = widget.tafsirAt;

  @override
  void initState() {
    super.initState();
    if (widget.player == null) player.load([for (final a in passage.ayat) quranPathAyah(a)]);
    final at = widget.at ?? widget.tafsirAt;
    for (var i = 0; at != null && i <= at; i++) {
      player.step(1);
    }
  }

  @override
  void dispose() {
    if (widget.player == null) player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final at = tafsirAt;
    return QuranReaderView(
      place: widget.place,
      passage: passage,
      index: quranFxIndex,
      player: player,
      sizeStep: step,
      onSize: (s) => setState(() => step = s),
      paper: paper,
      onPaper: (x) => setState(() => paper = x),
      focus: focus,
      onFocus: (x) => setState(() => focus = x),
      meanings: widget.meanings ? quranFxMeanings(passage, only: widget.meaningsOnly) : const QuranMeanings(),
      tafsirAt: at,
      tafsir: at == null || widget.tafsirFails ? null : quranFxTafsir(passage.ayat[at], short: widget.shortTafsir),
      tafsirError: at != null && widget.tafsirFails ? Exception('x') : null,
      tafsirResume: true,
      onTafsir: (i) {
        log?.tafsir.add(i);
        setState(() => tafsirAt = i);
      },
      onTafsirClose: () {
        log?.tafsirClosed++;
        setState(() => tafsirAt = null);
      },
      reciters: widget.audio ? quranFxReciters : const [],
      reciter: 'a',
      onReciter: (_) {},
      onPlay: (i) => log?.played.add(i),
      onStopped: (a) => log?.stopped.add(a.ref),
      previous: widget.place.neighbour(-1),
      next: widget.last ? null : widget.place.neighbour(1),
      onGo: (p) => log?.go.add(p),
    );
  }
}

Future<void> quranFrames(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> quranPump(WidgetTester t, Widget w, {Size size = const Size(390, 844), bool scaffold = true, double scale = 1}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.reset);
  await t.pumpWidget(layoutHost(w, scale: scale, scaffold: scaffold));
  await quranFrames(t);
}

/// Takes the page down and lets a notice's timer end.
Future<void> quranClose(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 10));
}

Finder qk(String key) => find.byKey(ValueKey(key));

Future<void> quranTap(WidgetTester t, String key) async {
  final f = qk(key);
  await t.ensureVisible(f);
  await quranFrames(t, 4); // a list that still scrolls takes no taps
  await t.tap(f);
  await quranFrames(t);
}

/// The Quran text on the screen: what every [AyahText] was given, in order.
List<String> quranShownTexts(WidgetTester t) => [for (final x in t.widgetList<AyahText>(find.byType(AyahText))) x.ayah.text];

/// Everything painted as text (spans joined), to look an ayah up in.
List<String> quranPainted(WidgetTester t) => [for (final r in t.widgetList<RichText>(find.byType(RichText))) r.text.toPlainText()];
