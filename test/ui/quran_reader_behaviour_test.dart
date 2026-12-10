// What the Quran reader must do (QuranReaderView with its state held like the page holds it): focus, the controls,
// the meaning beside the ayah being recited, putting the meanings away and bringing them back, the audio bar (the
// next surah, the repeat / speed / passes / read-with-the-reciter pills), the text size's ends, every new state on a
// 320 phone and a wide window in both languages at text 1.3, and what a screen reader is told.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_buttons.dart' show AppIconButton;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/paths/path_kit.dart';
import 'package:flutter_education_app/features/games/paths/path_player.dart';
import 'package:flutter_education_app/features/quran/reader/quran_meanings.dart';
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'layout_harness.dart';
import 'quran_test_kit.dart';

const _phone = Size(390, 2400), _wide = Size(1400, 900);
const _ikhlas = QuranPlace.surah(112);

Finder _in(String parent, String child) => find.descendant(of: qk(parent), matching: qk(child));

PathCyclePill _pill(WidgetTester t, String key) => t.widget<PathCyclePill>(qk(key));

/// On a small phone the row may not be built yet: scroll to it.
Future<void> _reach(WidgetTester t, String key) async {
  if (qk(key).evaluate().isNotEmpty) return;
  final list = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;
  await t.scrollUntilVisible(qk(key), 120, scrollable: list, maxScrolls: 120, duration: const Duration(milliseconds: 20));
  await quranFrames(t, 4);
}

Future<void> _mouseTo(WidgetTester t, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at);
  await quranFrames(t, 3);
}

void main() {
  setUpAll(loadQuranStrings);
  setUp(() async {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    QuranReading.clear();
    SharedPreferences.setMockInitialValues({});
    await GameAudio.instance.reset();
  });
  tearDown(() async {
    QuranReading.clear();
    await GameAudio.instance.reset();
  });

  group('focus', () {
    testWidgets('in: the tools, the title and the audio bar are gone; a tap brings the controls, the next tap takes them away', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112'), size: _phone);
      expect(qk('quran.read.focus'), findsNothing);
      expect(qk('quran.read.audio'), findsOneWidget, reason: 'the page has its audio bar');
      await quranTap(t, 'quran.read.focus.on');
      expect(qk('quran.read.focus'), findsOneWidget);
      for (final gone in ['quran.read.reciter', 'quran.read.size.more', 'quran.read.focus.on', 'quran.read.audio', 'quran.read.focus.exit', 'quran.read.next']) {
        expect(qk(gone), findsNothing, reason: gone);
      }
      await quranTap(t, 'quran.read.ayah.0');
      for (final here in ['quran.read.audio', 'quran.read.focus.exit', 'quran.read.focus.size.more', 'quran.read.focus.size.less', 'quran.read.paper.dark']) {
        expect(qk(here), findsOneWidget, reason: here);
      }
      await quranTap(t, 'quran.read.ayah.2');
      expect(qk('quran.read.audio'), findsNothing);
      expect(qk('quran.read.focus.exit'), findsNothing);
      await quranClose(t);
    });

    testWidgets('a tap on an ayah plays it in the page, and never in focus (there it is for the controls)', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', log: log), size: _phone);
      await quranTap(t, 'quran.read.ayah.2');
      expect(log.played, [2]);
      await quranTap(t, 'quran.read.focus.on');
      await quranTap(t, 'quran.read.ayah.1');
      await quranTap(t, 'quran.read.ayah.3');
      expect(log.played, [2], reason: 'focus: a tap is not a play');
      await quranClose(t);
    });

    testWidgets('out by the X; coming back the controls are hidden again', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112', focus: true), size: _phone);
      await quranTap(t, 'quran.read.ayah.0');
      expect(t.widget<AppIconButton>(qk('quran.read.focus.exit')).icon, Icons.close_rounded);
      await quranTap(t, 'quran.read.focus.exit');
      expect(qk('quran.read.focus'), findsNothing);
      expect(qk('quran.read.focus.on'), findsOneWidget);
      await quranTap(t, 'quran.read.focus.on');
      expect(qk('quran.read.focus.exit'), findsNothing, reason: 'the controls of the last visit do not come back by themselves');
      await quranClose(t);
    });

    testWidgets('the mouse near the top brings the X alone; away from the top it goes; a tap still brings everything', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112', focus: true), size: _wide);
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(700, 500));
      addTearDown(mouse.removePointer);
      expect(qk('quran.read.focus.exit'), findsNothing);
      await _mouseTo(t, mouse, Offset(700, QuranMeaningDims.nearTop - 1));
      expect(qk('quran.read.focus.exit'), findsOneWidget);
      expect(qk('quran.read.focus.size.more'), findsNothing);
      expect(qk('quran.read.audio'), findsNothing);
      await _mouseTo(t, mouse, Offset(700, QuranMeaningDims.nearTop + 40));
      expect(qk('quran.read.focus.exit'), findsNothing);
      // near the top again, and the X works
      await _mouseTo(t, mouse, const Offset(700, 10));
      await t.tap(qk('quran.read.focus.exit'));
      await quranFrames(t);
      expect(qk('quran.read.focus'), findsNothing);
      await quranClose(t);
    });

    testWidgets('the text size stops at both ends, in the page and in focus', (t) async {
      final last = QuranTextSize.steps.length - 1;
      double size() => t.widget<AyahText>(find.byType(AyahText).first).size;
      bool on(String key) => t.widget<AppIconButton>(qk(key)).onPressed != null;

      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112', sizeStep: 0), size: _phone);
      expect(size(), QuranTextSize.steps.first);
      expect(on('quran.read.size.less'), isFalse);
      expect(on('quran.read.size.more'), isTrue);
      for (var i = 0; i < last; i++) {
        await quranTap(t, 'quran.read.size.more');
        expect(size(), QuranTextSize.steps[i + 1], reason: 'one step at a time');
      }
      expect(on('quran.read.size.more'), isFalse);
      expect(on('quran.read.size.less'), isTrue);

      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', key: UniqueKey(), sizeStep: last, focus: true), size: _wide);
      await quranTap(t, 'quran.read.ayah.0');
      expect(size(), QuranTextSize.steps.last);
      expect(on('quran.read.focus.size.more'), isFalse);
      await quranTap(t, 'quran.read.focus.size.less');
      expect(size(), QuranTextSize.steps[last - 1]);
      expect(t.takeException(), isNull);
      await quranClose(t);
    });

    testWidgets('without a size of their own a phone and a wide window start on their own steps', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112'), size: _phone);
      expect(t.widget<AyahText>(find.byType(AyahText).first).size, QuranTextSize.steps[QuranTextSize.phone]);
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', key: UniqueKey()), size: _wide);
      expect(t.widget<AyahText>(find.byType(AyahText).first).size, QuranTextSize.steps[QuranTextSize.wide]);
      await quranClose(t);
    });
  });

  group('the meaning', () {
    testWidgets('only the ayah being recited wears one, and it follows the reciter ayah by ayah', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112', meanings: true), size: _phone);
      expect(qk('quran.read.meaning'), findsNothing, reason: 'nothing is being recited yet');
      for (var i = 0; i < 4; i++) {
        await quranTap(t, 'quran.read.ayah.next');
        expect(qk('quran.read.meaning'), findsOneWidget, reason: 'ayah ${i + 1}');
        expect(find.textContaining('meaning 112:${i + 1} '), findsOneWidget, reason: 'the meaning is the recited ayah\'s');
        if (i > 0) expect(find.textContaining('meaning 112:$i '), findsNothing, reason: 'the one before is gone');
        // under its own ayah, above the next one
        final card = t.getTopLeft(qk('quran.read.meaning')).dy;
        expect(card, greaterThan(t.getTopLeft(qk('quran.read.ayah.$i')).dy));
        if (i < 3) expect(card, lessThan(t.getTopLeft(qk('quran.read.ayah.${i + 1}')).dy));
      }
      await quranClose(t);
    });

    testWidgets('wide focus: the card stands beside the recited ayah and moves with it', (t) async {
      await quranPump(t, const QuranReaderHost(QuranPlace.surah(67), 'surah_67', meanings: true, focus: true, at: 0, sizeStep: 2), size: _wide);
      // beside its ayah: it starts at the ayah's own block (a surah's first ayah has its name plate and basmala in
      // it) and reaches down past the ayah's first line; near the foot of the window it is held inside it instead
      void beside(int i) {
        final card = t.getRect(qk('quran.read.meaning')), row = t.getRect(qk('quran.read.ayah.$i'));
        final held = card.bottom > 900 - 3 * AppSpace.md;
        final near = card.top <= row.top + 80 && card.top >= row.top - 140 && card.bottom > row.top;
        expect(near || held, isTrue, reason: 'ayah ${i + 1}: card $card, row $row');
      }

      expect(_in('quran.read.beside', 'quran.read.meaning'), findsOneWidget);
      beside(0);
      final host = t.state<QuranReaderHostState>(find.byType(QuranReaderHost));
      for (final i in [1, 2, 3]) {
        await host.player.step(1);
        await quranFrames(t, 20); // the list scrolls to the ayah and the card glides to it
        expect(find.textContaining('meaning 67:${i + 1} '), findsOneWidget);
        beside(i);
      }
      // the card never leaves the window
      final box = t.getRect(qk('quran.read.meaning'));
      expect(box.top >= 0 && box.bottom <= 900, isTrue, reason: '$box');
      expect(t.takeException(), isNull);
      await quranClose(t);
    });

    testWidgets('an ayah that has no meaning draws no card, and no way back to one', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112', meanings: true, meaningsOnly: {0, 2}, at: 1), size: _phone);
      expect(qk('quran.read.meaning'), findsNothing);
      QuranReading.meaningOff = true;
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', key: UniqueKey(), meanings: true, meaningsOnly: const {0, 2}, at: 1), size: _phone);
      expect(qk('quran.read.meaning.show'), findsNothing, reason: 'nothing to show for this ayah');
      await quranTap(t, 'quran.read.ayah.next');
      expect(_in('quran.read.ayah.2', 'quran.read.meaning.show'), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('no meanings at all (switched off, or not loaded): no card, no buttons, in any state', (t) async {
      for (final off in [false, true]) {
        QuranReading.meaningOff = off;
        for (final focus in [false, true]) {
          await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', key: UniqueKey(), focus: focus, at: 1), size: focus ? _wide : _phone);
          for (final k in ['quran.read.meaning', 'quran.read.meaning.hide', 'quran.read.meaning.show', 'quran.read.beside', 'quran.read.tafsir']) {
            expect(qk(k), findsNothing, reason: '$k off=$off focus=$focus');
          }
        }
      }
      await quranClose(t);
    });

    testWidgets('a tap opens the explanation of THAT ayah; Continue closes it', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', meanings: true, at: 2, log: log), size: _phone);
      await quranTap(t, 'quran.read.meaning');
      expect(log.tafsir, [2]);
      expect(qk('quran.read.tafsir'), findsOneWidget);
      expect(find.textContaining('explanation 112:3 '), findsOneWidget);
      expect(find.textContaining('The full work'), findsOneWidget, reason: 'the source is named');
      expect(find.text('hub_q_tafsir_continue'.tr), findsOneWidget);
      await quranTap(t, 'quran.read.tafsir.done');
      expect(log.tafsirClosed, 1);
      expect(qk('quran.read.tafsir'), findsNothing);
      expect(qk('quran.read.meaning'), findsOneWidget, reason: 'the short meaning is back');
      await quranClose(t);
    });

    testWidgets('the explanation failed: it says so and can be asked for again', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', meanings: true, tafsirAt: 1, tafsirFails: true, log: log), size: _phone);
      expect(find.text('hub_q_mean_failed'.tr), findsOneWidget);
      await quranTap(t, 'quran.read.tafsir.retry');
      expect(log.tafsir, [1], reason: 'the same ayah is asked for again');
      expect(qk('quran.read.tafsir.done'), findsOneWidget, reason: 'and there is still a way out');
      await quranClose(t);
    });
  });

  group('putting the meanings away', () {
    for (final wide in [false, true]) {
      final where = wide ? 'wide focus' : 'a phone';
      testWidgets('$where: the X on the card hides it; the way back is one small button in the recited ayah\'s box', (t) async {
        await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', meanings: true, at: 1, focus: wide), size: wide ? _wide : _phone);
        expect(_in('quran.read.meaning', 'quran.read.meaning.hide'), findsOneWidget, reason: 'the button is on the box itself');
        expect(qk('quran.read.meaning.show'), findsNothing, reason: 'nothing is hidden yet');
        final before = t.getSize(qk('quran.read.ayah.1')).width;

        await quranTap(t, 'quran.read.meaning.hide');
        expect(QuranReading.meaningOff, isTrue);
        expect(qk('quran.read.meaning'), findsNothing);
        expect(qk('quran.read.beside'), findsNothing);
        expect(qk('quran.read.tafsir'), findsNothing);
        if (wide) expect(t.getSize(qk('quran.read.ayah.1')).width, greaterThan(before), reason: 'the text takes the panel\'s room');
        expect(qk('quran.read.meaning.show'), findsOneWidget, reason: 'exactly one');
        expect(_in('quran.read.ayah.1', 'quran.read.meaning.show'), findsOneWidget, reason: 'in the recited ayah\'s box');

        // the reciter moves on: the button moves with him
        final host = t.state<QuranReaderHostState>(find.byType(QuranReaderHost));
        await host.player.step(1);
        await quranFrames(t, 10);
        expect(qk('quran.read.meaning.show'), findsOneWidget);
        expect(_in('quran.read.ayah.2', 'quran.read.meaning.show'), findsOneWidget);
        expect(_in('quran.read.ayah.1', 'quran.read.meaning.show'), findsNothing);

        await quranTap(t, 'quran.read.meaning.show');
        expect(QuranReading.meaningOff, isFalse);
        expect(qk('quran.read.meaning.show'), findsNothing);
        expect(qk('quran.read.meaning'), findsOneWidget);
        expect(find.textContaining('meaning 112:3 '), findsOneWidget, reason: 'the meaning of the ayah recited NOW');
        expect(t.takeException(), isNull);
        await quranClose(t);
      });

      testWidgets('$where: the X on the open explanation closes it and hides the meanings too', (t) async {
        final log = ReaderLog();
        await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', meanings: true, tafsirAt: 1, focus: wide, log: log), size: wide ? _wide : _phone);
        expect(_in('quran.read.tafsir', 'quran.read.meaning.hide'), findsOneWidget);
        await t.tap(_in('quran.read.tafsir', 'quran.read.meaning.hide'));
        await quranFrames(t);
        expect(log.tafsirClosed, 1, reason: 'the page is told, so the reciter it held goes on');
        expect(QuranReading.meaningOff, isTrue);
        for (final k in ['quran.read.tafsir', 'quran.read.meaning', 'quran.read.beside']) {
          expect(qk(k), findsNothing, reason: k);
        }
        expect(_in('quran.read.ayah.1', 'quran.read.meaning.show'), findsOneWidget);
        await quranTap(t, 'quran.read.meaning.show');
        expect(qk('quran.read.meaning'), findsOneWidget);
        expect(qk('quran.read.tafsir'), findsNothing, reason: 'back to the short meaning, not to the explanation');
        await quranClose(t);
      });
    }

    testWidgets('hidden and nothing recited: no button anywhere; the tap on the show button is not a play', (t) async {
      final log = ReaderLog();
      QuranReading.meaningOff = true;
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', meanings: true, log: log), size: _phone);
      expect(qk('quran.read.meaning.show'), findsNothing);
      await quranTap(t, 'quran.read.ayah.next');
      expect(qk('quran.read.meaning.show'), findsOneWidget);
      await quranTap(t, 'quran.read.meaning.show');
      expect(log.played, isEmpty, reason: 'the small button is its own target, not the ayah\'s');
      expect(qk('quran.read.meaning'), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('the choice stays for the next surah, in the page and in focus', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112', meanings: true, at: 0), size: _phone);
      await quranTap(t, 'quran.read.meaning.hide');
      // the next passage is a new view
      await quranPump(t, QuranReaderHost(const QuranPlace.surah(67), 'surah_67', key: UniqueKey(), meanings: true, at: 0), size: _phone);
      expect(qk('quran.read.meaning'), findsNothing);
      expect(_in('quran.read.ayah.0', 'quran.read.meaning.show'), findsOneWidget);
      await quranPump(t, QuranReaderHost(const QuranPlace.surah(67), 'surah_67', key: UniqueKey(), meanings: true, at: 0, focus: true), size: _wide);
      expect(qk('quran.read.beside'), findsNothing);
      expect(_in('quran.read.ayah.0', 'quran.read.meaning.show'), findsOneWidget);
      await quranClose(t);
    });
  });

  group('the audio bar', () {
    testWidgets('the next surah stands beside the surah\'s repeat count, says where it goes, and goes there', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', log: log), size: _phone);
      final next = qk('quran.read.audio.next'), passes = qk('quran.read.passes');
      expect(_in('quran.read.audio', 'quran.read.audio.next'), findsOneWidget);
      expect((t.getCenter(next).dy - t.getCenter(passes).dy).abs(), lessThan(AppTouch.min / 2), reason: 'on the passes pill\'s row');
      final tip = t.widget<AppIconButton>(next).tooltip;
      expect(tip, quranPlaceTitle(const QuranPlace.surah(113), quranFxIndex), reason: 'it names the surah it opens');
      await quranTap(t, 'quran.read.audio.next');
      expect(log.go, [const QuranPlace(QuranReadBy.surah, 113)]);
      expect(log.played, isEmpty);
      await quranClose(t);
    });

    testWidgets('a page and a juz: the next page / juz', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(const QuranPlace.page(603), 'page_604', log: log), size: _phone);
      await quranTap(t, 'quran.read.audio.next');
      expect(log.go, [const QuranPlace(QuranReadBy.page, 604)]);
      await quranPump(t, QuranReaderHost(const QuranPlace.juz(29), 'page_604', key: UniqueKey(), log: log), size: _phone);
      await quranTap(t, 'quran.read.audio.next');
      expect(log.go.last, const QuranPlace(QuranReadBy.juz, 30));
      await quranClose(t);
    });

    testWidgets('nothing comes after the end of the mushaf: no next button', (t) async {
      for (final (place, key) in [(const QuranPlace.surah(114), 'surah_112'), (const QuranPlace.page(604), 'page_604'), (const QuranPlace.juz(30), 'page_604')]) {
        await quranPump(t, QuranReaderHost(place, key, key: UniqueKey()), size: _phone);
        expect(qk('quran.read.audio'), findsOneWidget);
        expect(qk('quran.read.audio.next'), findsNothing, reason: '${place.by} ${place.number}');
      }
      await quranClose(t);
    });

    testWidgets('focus: the next surah is there with the controls', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', focus: true, log: log), size: _wide);
      expect(qk('quran.read.audio.next'), findsNothing);
      await quranTap(t, 'quran.read.ayah.0');
      await quranTap(t, 'quran.read.audio.next');
      expect(log.go, [const QuranPlace(QuranReadBy.surah, 113)]);
      await quranClose(t);
    });

    testWidgets('no reciter: no audio bar and no next button there, in the page and in focus; the end of the page still leads on', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112', audio: false), size: _phone);
      expect(qk('quran.read.audio'), findsNothing);
      expect(qk('quran.read.audio.next'), findsNothing);
      expect(qk('quran.read.reciter'), findsNothing);
      expect(qk('quran.read.next'), findsOneWidget);
      await quranTap(t, 'quran.read.focus.on');
      await quranTap(t, 'quran.read.ayah.0');
      expect(qk('quran.read.audio'), findsNothing);
      expect(qk('quran.read.focus.exit'), findsOneWidget);
      await quranClose(t);
    });

    testWidgets('play starts at the recited ayah (the first when none is); the ayah before / after stop at the ends', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', log: log), size: _phone);
      final player = t.state<QuranReaderHostState>(find.byType(QuranReaderHost)).player;
      await quranTap(t, 'quran.read.play');
      expect(log.played, [0]);
      await quranTap(t, 'quran.read.ayah.prev');
      expect(player.current, 3, reason: 'from nothing, "before" is the last ayah');
      await quranTap(t, 'quran.read.ayah.next');
      expect(player.current, 3, reason: 'it does not wrap round');
      for (var i = 0; i < 6; i++) {
        await quranTap(t, 'quran.read.ayah.prev');
      }
      expect(player.current, 0);
      await quranTap(t, 'quran.read.ayah.next');
      await quranTap(t, 'quran.read.play');
      expect(log.played, [0, 1]);
      expect(log.stopped.last, '112:2', reason: 'where the person is follows the reciter');
      await quranClose(t);
    });

    testWidgets('repeat goes round 1, 3, 5, forever', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112'), size: _phone);
      final player = t.state<QuranReaderHostState>(find.byType(QuranReaderHost)).player;
      expect(_pill(t, 'quran.read.repeat').value, '1×');
      expect(_pill(t, 'quran.read.repeat').active, isFalse);
      final seen = <(int, String)>[];
      for (var i = 0; i < PathPlayer.repeats.length; i++) {
        await quranTap(t, 'quran.read.repeat');
        seen.add((player.repeat, _pill(t, 'quran.read.repeat').value));
      }
      expect(seen, [(3, '3×'), (5, '5×'), (PathPlayer.loopForever, '∞'), (1, '1×')]);
      expect(_pill(t, 'quran.read.repeat').active, isFalse, reason: 'back at rest');
      await quranClose(t);
    });

    testWidgets('speed goes round every speed and comes back to 1', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112'), size: _phone);
      final player = t.state<QuranReaderHostState>(find.byType(QuranReaderHost)).player;
      expect(player.speed, 1.0);
      final seen = <double>[];
      for (var i = 0; i < GameAudio.recitationSpeeds.length; i++) {
        await t.tap(qk('quran.read.speed'));
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await quranFrames(t, 3);
        seen.add(player.speed);
        expect(_pill(t, 'quran.read.speed').active, player.speed != 1);
      }
      expect(seen.toSet(), GameAudio.recitationSpeeds.toSet(), reason: 'every speed is reachable');
      expect(seen.last, 1.0);
      expect(_pill(t, 'quran.read.speed').value, '1×');
      await quranClose(t);
    });

    testWidgets('the surah\'s passes go round 1, 2, 3, 5; read with the reciter goes on and off', (t) async {
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112'), size: _phone);
      final player = t.state<QuranReaderHostState>(find.byType(QuranReaderHost)).player;
      final seen = <int>[];
      for (var i = 0; i < PathPlayer.passChoices.length; i++) {
        await quranTap(t, 'quran.read.passes');
        seen.add(player.passes);
        expect(_pill(t, 'quran.read.passes').value, '${player.passes}×');
      }
      expect(seen, [2, 3, 5, 1]);
      expect(_pill(t, 'quran.read.passes').label, 'hub_q_passes_surah'.tr);

      expect(player.echo, isFalse);
      expect(_pill(t, 'quran.read.echo').value, 'hub_q_off'.tr);
      await quranTap(t, 'quran.read.echo');
      expect(player.echo, isTrue);
      expect(_pill(t, 'quran.read.echo').value, 'hub_q_on'.tr);
      expect(_pill(t, 'quran.read.echo').active, isTrue);
      await quranTap(t, 'quran.read.echo');
      expect(player.echo, isFalse);
      await quranClose(t);
    });

    testWidgets('the passes pill names what is open: the surah, the page, the juz', (t) async {
      for (final (place, key, label) in [
        (const QuranPlace.page(604), 'page_604', 'hub_q_passes_page'),
        (const QuranPlace.juz(30), 'page_604', 'hub_q_passes_juz'),
      ]) {
        await quranPump(t, QuranReaderHost(place, key, key: UniqueKey()), size: _phone);
        expect(_pill(t, 'quran.read.passes').label, label.tr);
      }
      await quranClose(t);
    });
  });

  group('where the person is', () {
    testWidgets('opened on an ayah the window starts there; the rows before it can still be reached', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(const QuranPlace.surah(32, ayah: 20), 'surah_32', log: log));
      expect(qk('quran.read.ayah.19'), findsOneWidget);
      expect(t.getTopLeft(qk('quran.read.ayah.19')).dy, lessThan(80));
      await t.drag(find.byType(CustomScrollView), const Offset(0, 30000));
      await quranFrames(t, 15);
      expect(qk('quran.read.ayah.0'), findsOneWidget);
      expect(log.stopped.last, '32:1');
      await quranClose(t);
    });

    testWidgets('a far step rebuilds the list round the recited ayah, and reports it', (t) async {
      final log = ReaderLog();
      await quranPump(t, QuranReaderHost(const QuranPlace.surah(67), 'surah_67', log: log));
      final player = t.state<QuranReaderHostState>(find.byType(QuranReaderHost)).player;
      expect(qk('quran.read.ayah.29'), findsNothing, reason: 'the list is lazy');
      await player.step(-1); // from nothing: the last ayah
      await quranFrames(t, 15);
      expect(qk('quran.read.ayah.29'), findsOneWidget);
      expect(log.stopped, contains('67:30'));
      final row = t.getRect(qk('quran.read.ayah.29'));
      expect(row.top >= 0 && row.top < 844, isTrue, reason: 'in the window: $row');
      expect(t.takeException(), isNull);
      await quranClose(t);
    });
  });

  group('every new state fits a 320 phone and a wide window, ar / en, text 1.3', () {
    testWidgets('the meanings put away with the show button, in the page and in focus', (t) async {
      QuranReading.meaningOff = true;
      for (final focus in [false, true]) {
        await expectNoLayoutErrors(t, () => QuranReaderHost(_ikhlas, 'surah_112', meanings: true, at: 1, focus: focus), act: (t) async {
          await _reach(t, 'quran.read.meaning.show');
          expect(qk('quran.read.meaning.show'), findsOneWidget);
        });
      }
    });

    testWidgets('the card with its X; the explanation with its X; a failed and a short explanation', (t) async {
      for (final focus in [false, true]) {
        await expectNoLayoutErrors(t, () => QuranReaderHost(_ikhlas, 'surah_112', meanings: true, at: 3, focus: focus), act: (t) async {
          await _reach(t, 'quran.read.meaning.hide');
          expect(qk('quran.read.meaning.hide'), findsOneWidget);
        });
        await expectNoLayoutErrors(t, () => QuranReaderHost(_ikhlas, 'surah_112', meanings: true, tafsirAt: 3, focus: focus), act: (t) async {
          expect(_in('quran.read.tafsir', 'quran.read.meaning.hide'), findsOneWidget);
        });
        await expectNoLayoutErrors(t, () => QuranReaderHost(_ikhlas, 'surah_112', meanings: true, tafsirAt: 0, tafsirFails: true, focus: focus));
        await expectNoLayoutErrors(t, () => QuranReaderHost(_ikhlas, 'surah_112', meanings: true, tafsirAt: 0, shortTafsir: true, focus: focus));
      }
    });

    testWidgets('the audio bar with the next button; focus with every control out; the biggest text', (t) async {
      await expectNoLayoutErrors(t, () => const QuranReaderHost(_ikhlas, 'surah_112'), act: (t) async {
        expect(qk('quran.read.audio.next'), findsOneWidget);
        final bar = t.getRect(qk('quran.read.audio')), next = t.getRect(qk('quran.read.audio.next'));
        expect(next.left >= bar.left && next.right <= bar.right, isTrue, reason: 'inside the bar: $next in $bar');
      });
      await expectNoLayoutErrors(t, () => QuranReaderHost(const QuranPlace.surah(67), 'surah_67', meanings: true, at: 0, focus: true, paper: QuranPaper.dark), act: (t) async {
        await _reach(t, 'quran.read.ayah.0');
        await t.ensureVisible(qk('quran.read.ayah.0'));
        await quranFrames(t, 4);
        await t.tap(qk('quran.read.ayah.0'));
        await quranFrames(t, 4);
        expect(qk('quran.read.audio.next'), findsOneWidget);
        expect(qk('quran.read.focus.exit'), findsOneWidget);
      });
      final last = QuranTextSize.steps.length - 1;
      for (final focus in [false, true]) {
        await expectNoLayoutErrors(t, () => QuranReaderHost(const QuranPlace.surah(67), 'surah_67', meanings: true, at: 0, focus: focus, sizeStep: last));
      }
      await expectNoLayoutErrors(t, () => const QuranReaderHost(QuranPlace.page(604), 'page_604', audio: false, sizeStep: 0));
    });
  });

  group('what a screen reader and a finger get', () {
    testWidgets('the new buttons are 48 at least and say what they do, in both languages', (t) async {
      for (final lang in ['en', 'ar']) {
        AppConfig.lang = lang;
        QuranReading.meaningOff = false;
        await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', key: UniqueKey(), meanings: true, at: 1), size: _phone);
        void check(String key, String label) {
          final box = t.getSize(qk(key));
          expect(box.width >= AppTouch.min && box.height >= AppTouch.min, isTrue, reason: '$lang $key is $box');
          final tip = t.widget<AppIconButton>(qk(key)).tooltip;
          expect(tip, label, reason: '$lang $key');
          expect(tip.trim(), isNotEmpty);
          expect(tip.startsWith('hub_q_'), isFalse, reason: '$lang $key has no text');
          expect(find.bySemanticsLabel(label), findsWidgets, reason: '$lang $key is not in the semantics tree');
        }

        check('quran.read.meaning.hide', 'hub_q_meaning_hide'.tr);
        check('quran.read.audio.next', quranPlaceTitle(const QuranPlace.surah(113), quranFxIndex));
        await quranTap(t, 'quran.read.meaning.hide');
        check('quran.read.meaning.show', 'hub_q_meaning_show'.tr);
        // and the ayah it stands in is still read as the ayah alone
        final ayah = '${'hub_q_ayah_n'.tr.replaceAll('{n}', '2')}. ${quranFxRawTexts('surah_112')[1]}';
        expect(find.bySemanticsLabel(ayah), findsOneWidget, reason: '$lang: the ayah\'s own label');
      }
      await quranClose(t);
    });

    testWidgets('the tap-target and label guidelines hold with the meanings shown, hidden, and in focus with the controls', (t) async {
      final handle = t.ensureSemantics();
      for (final hidden in [false, true]) {
        QuranReading.meaningOff = hidden;
        await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', key: UniqueKey(), meanings: true, at: 1), size: _phone);
        await expectLater(t, meetsGuideline(androidTapTargetGuideline), reason: 'hidden=$hidden');
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline), reason: 'hidden=$hidden');
      }
      QuranReading.meaningOff = false;
      await quranPump(t, QuranReaderHost(_ikhlas, 'surah_112', key: UniqueKey(), meanings: true, at: 1, focus: true), size: _wide);
      await quranTap(t, 'quran.read.ayah.0');
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
      await quranClose(t);
    });

    testWidgets('an ayah is one node: its number and its text as sent; the recited one is the selected one', (t) async {
      final handle = t.ensureSemantics();
      await quranPump(t, const QuranReaderHost(_ikhlas, 'surah_112', meanings: true, at: 2), size: _phone);
      final texts = quranFxRawTexts('surah_112');
      for (var i = 0; i < 4; i++) {
        final label = '${'hub_q_ayah_n'.tr.replaceAll('{n}', '${i + 1}')}. ${texts[i]}';
        final node = find.bySemanticsLabel(label);
        expect(node, findsOneWidget, reason: 'ayah ${i + 1}');
        expect(t.getSemantics(node), containsSemantics(isButton: true, isSelected: i == 2), reason: 'ayah ${i + 1}');
      }
      handle.dispose();
      await quranClose(t);
    });
  });
}
