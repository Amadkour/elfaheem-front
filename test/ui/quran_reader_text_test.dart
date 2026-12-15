// The Quran text is read-only: whatever the reader does (a text size, a page colour, focus, the meanings put away
// and brought back, the next surah), what reaches the screen is the server's text character for character: every
// haraka, every small mark, nothing trimmed, nothing normalised. The text is test/fixtures/hubs/quran_reader.json.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_education_app/features/quran/reader/quran_reader_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_test_kit.dart';

/// A window tall enough for every row of the longest fixture passage at the smallest sizes.
const _tall = Size(390, 30000);

/// By "surah:ayah", straight from the file.
Map<String, String> _raw(String key) => {
      for (final a in (quranFx[key] as Map)['ayat'] as List) '${(a as Map)['surah']}:${a['ayah']}': a['text'] as String,
    };

/// Every ayah on the screen is the file's, and it is painted whole.
void _expectVerbatim(WidgetTester t, String key, {bool all = false, String? why}) {
  final raw = _raw(key);
  final shown = t.widgetList<AyahText>(find.byType(AyahText)).toList();
  expect(shown, isNotEmpty, reason: '$key ${why ?? ''}: no ayah on the screen');
  final painted = quranPainted(t);
  for (final x in shown) {
    final ref = '${x.ayah.surah}:${x.ayah.ayah}';
    expect(raw.containsKey(ref), isTrue, reason: '$key ${why ?? ''}: $ref is not of this passage');
    expect(x.ayah.text, raw[ref], reason: '$key ${why ?? ''}: $ref was changed');
    expect(x.ayah.text.runes.toList(), raw[ref]!.runes.toList(), reason: '$key ${why ?? ''}: $ref code points');
    expect(x.hide, 0, reason: '$key ${why ?? ''}: $ref has hidden words in the reader');
    expect(painted.where((p) => p.contains(raw[ref]!)), isNotEmpty, reason: '$key ${why ?? ''}: $ref is not painted whole');
  }
  if (all) expect([for (final x in shown) '${x.ayah.surah}:${x.ayah.ayah}'], raw.keys.toList(), reason: '$key ${why ?? ''}: every ayah, in order');
}

void main() {
  setUpAll(loadQuranStrings);
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
    QuranReading.clear();
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(QuranReading.clear);

  group('the fixture is a real test of it', () {
    test('it carries harakat, the wasla, small high marks and pause signs', () {
      final all = [for (final k in quranFxPlaces.keys) ...quranFxRawTexts(k)].join(' ');
      bool has(int from, [int? to]) => all.runes.any((r) => r >= from && r <= (to ?? from));
      expect(has(0x064B, 0x0652), isTrue, reason: 'harakat');
      expect(has(0x0671), isTrue, reason: 'alef wasla');
      expect(has(0x0670), isTrue, reason: 'the dagger alef');
      expect(has(0x06D6, 0x06ED), isTrue, reason: 'the small Quranic marks');
    });

    test('the model keeps every ayah as sent: text, words, order, basmala', () {
      for (final key in quranFxPlaces.keys) {
        final p = quranFxPassage(key);
        final src = (quranFx[key] as Map)['ayat'] as List;
        expect(p.ayat, hasLength(src.length), reason: key);
        for (final (i, a) in p.ayat.indexed) {
          final m = src[i] as Map;
          expect(a.text, m['text'], reason: '$key ${a.ref}');
          expect(a.words, m['words'], reason: '$key ${a.ref}');
          expect(a.words.join(' '), a.text, reason: '$key ${a.ref}: the words are the text');
          expect((a.surah, a.ayah), (m['surah'], m['ayah']), reason: key);
          expect(a.basmala, m['basmala'] == true, reason: '$key ${a.ref}');
        }
        expect(p.basmala, ((quranFx[key] as Map)['basmala'] ?? '') as String, reason: key);
      }
    });

    test('a text is never trimmed or normalised on its way in', () {
      // leading / trailing spaces, a decomposed and a composed form, a zero-width joiner, a tatweel
      const odd = ' آلـلَّه‍ ۞ ';
      final a = QuranAyah.fromJson(jsonDecode(jsonEncode({'surah': 2, 'ayah': 1, 'text': odd, 'words': [odd]})) as Map<String, dynamic>);
      expect(a.text, odd);
      expect(a.text.runes.toList(), odd.runes.toList());
      expect(quranPathAyah(a).text, odd);
      expect(AyahText.spans(odd, hide: 0, faded: const TextStyle()).map((s) => s.toPlainText()).join(), odd);
    });

    test('hiding words (the memorise page) never changes the letters that stay', () {
      for (final key in quranFxPlaces.keys) {
        for (final text in quranFxRawTexts(key)) {
          for (var hide = 0; hide <= kHideAll; hide++) {
            // a hidden word is faded, never replaced: joined again the spans are the ayah
            final joined = AyahText.spans(text, hide: hide, faded: const TextStyle()).map((s) => s.toPlainText()).join();
            expect(joined, text, reason: '$key hide $hide');
          }
        }
      }
    });
  });

  group('the reader draws it as sent', () {
    for (final e in quranFxPlaces.entries) {
      testWidgets('${e.key}: every ayah, in order, in both languages', (t) async {
        for (final lang in ['ar', 'en']) {
          AppConfig.lang = lang;
          await quranPump(t, QuranReaderHost(e.value, e.key, key: UniqueKey(), sizeStep: 0), size: _tall);
          _expectVerbatim(t, e.key, all: true, why: lang);
        }
        final p = quranFxPassage(e.key);
        final basmalas = t.widgetList<BasmalaHeader>(find.byType(BasmalaHeader)).toList();
        // al-Fatiha's basmala is its first ayah
        expect(basmalas, hasLength(p.ayat.where((a) => a.basmala).length), reason: e.key);
        expect(basmalas.every((b) => b.text == p.basmala), isTrue, reason: '${e.key}: the basmala is the answer\'s');
        await quranClose(t);
      });

      testWidgets('${e.key}: every text size', (t) async {
        for (var step = 0; step < QuranTextSize.steps.length; step++) {
          await quranPump(t, QuranReaderHost(e.value, e.key, key: UniqueKey(), sizeStep: step), size: _tall);
          _expectVerbatim(t, e.key, why: 'size ${QuranTextSize.steps[step]}');
          expect(t.widget<AyahText>(find.byType(AyahText).first).size, QuranTextSize.steps[step]);
        }
        await quranClose(t);
      });

      testWidgets('${e.key}: every page colour, in the page and in focus, a phone and a wide window', (t) async {
        for (final paper in [null, ...QuranPaper.values]) {
          for (final focus in [false, true]) {
            for (final size in [_tall, const Size(1400, 900)]) {
              await quranPump(t, QuranReaderHost(e.value, e.key, key: UniqueKey(), paper: paper, focus: focus, meanings: true, at: 0), size: size);
              _expectVerbatim(t, e.key, why: '$paper focus $focus $size');
            }
          }
        }
        expect(t.takeException(), isNull);
        await quranClose(t);
      });
    }

    testWidgets('the size buttons, the colours, the meanings put away and back, an open explanation: the same text', (t) async {
      await quranPump(t, const QuranReaderHost(QuranPlace.surah(112), 'surah_112', meanings: true, at: 1), size: const Size(390, 6000));
      final before = quranShownTexts(t);
      expect(before, quranFxRawTexts('surah_112'));
      void same(String why) {
        expect(quranShownTexts(t), before, reason: why);
        _expectVerbatim(t, 'surah_112', all: true, why: why);
      }

      for (var i = 0; i < QuranTextSize.steps.length + 2; i++) {
        await t.tap(qk('quran.read.size.more'), warnIfMissed: false);
        await quranFrames(t, 2);
        same('bigger $i');
      }
      for (var i = 0; i < QuranTextSize.steps.length + 2; i++) {
        await t.tap(qk('quran.read.size.less'), warnIfMissed: false);
        await quranFrames(t, 2);
        same('smaller $i');
      }
      for (final p in QuranPaper.values) {
        await quranTap(t, 'quran.read.paper.${p.name}');
        same('paper ${p.name}');
      }
      await quranTap(t, 'quran.read.meaning.hide');
      same('meanings put away');
      await quranTap(t, 'quran.read.meaning.show');
      same('meanings back');
      await quranTap(t, 'quran.read.meaning');
      expect(qk('quran.read.tafsir'), findsOneWidget);
      same('the explanation is open');
      await quranTap(t, 'quran.read.tafsir.done');
      same('the explanation is closed');
      await quranTap(t, 'quran.read.ayah.next');
      await quranTap(t, 'quran.read.ayah.prev');
      same('stepping');
      await quranClose(t);
    });

    testWidgets('the next surah: the new text is its own, nothing of the one before stays', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(const QuranPlace.surah(112), 'surah_112', log: log), size: const Size(390, 6000));
      await quranTap(t, 'quran.read.audio.next');
      expect(log.go, [const QuranPlace(QuranReadBy.surah, 113)], reason: 'the next surah from its beginning');
      // the page answers with the passage that was asked for (here: another one of the fixture)
      await quranPump(t, QuranReaderHost(const QuranPlace.surah(1), 'surah_1', key: UniqueKey()), size: const Size(390, 6000));
      _expectVerbatim(t, 'surah_1', all: true, why: 'after next');
      final old = quranFxRawTexts('surah_112').toSet();
      expect(quranShownTexts(t).where(old.contains), isEmpty);
      await quranClose(t);
    });

    testWidgets('the meanings and the explanation are never drawn in the Quran\'s own text widget', (t) async {
      await quranPump(t, const QuranReaderHost(QuranPlace.surah(112), 'surah_112', meanings: true, tafsirAt: 1), size: const Size(390, 6000));
      expect(qk('quran.read.tafsir'), findsOneWidget);
      expect(find.descendant(of: qk('quran.read.tafsir'), matching: find.byType(AyahText)), findsNothing);
      await quranTap(t, 'quran.read.tafsir.done');
      expect(find.descendant(of: qk('quran.read.meaning'), matching: find.byType(AyahText)), findsNothing);
      // and no ayah row carries a meaning's words inside its text
      for (final x in quranShownTexts(t)) {
        expect(x.contains('meaning'), isFalse);
      }
      await quranClose(t);
    });
  });
}
