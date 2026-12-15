// Hubs U8: a whole round on the keyboard alone for every game of the mixes that is not an action game (those have their own
// keyboard rounds), the mark that shows where it is, and the two sound switches of the device.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/features/games/admin/games_admin_page.dart' show gameEditorEngines;
import 'package:flutter_education_app/features/games/bases/stage_keys.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/engines/game_engine.dart';
import 'package:flutter_education_app/features/games/learner/games_settings_sheet.dart';
import 'package:flutter_education_app/features/games/shell/game_result.dart';
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/games/templates/challenge_quiz/challenge_quiz.dart';
import 'package:flutter_education_app/features/games/templates/constellation/constellation.dart';
import 'package:flutter_education_app/features/games/templates/drag_place/drag_place.dart';
import 'package:flutter_education_app/features/games/templates/fractions_farm/fractions_farm.dart';
import 'package:flutter_education_app/features/games/templates/irab_hunter/irab_hunter.dart';
import 'package:flutter_education_app/features/games/templates/robot_coding/robot_coding.dart';
import 'package:flutter_education_app/features/games/templates/science_lab/science_lab.dart';
import 'package:flutter_education_app/features/games/templates/verse_builder/verse_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/layout_harness.dart';
import 'v4_audio_test.dart' show FakeSfx, FakeVoice;
import 'v4_constellation_test.dart' as sky;
import 'v4_drag_place_test.dart' as place;
import 'v4_fractions_farm_test.dart' as farm;
import 'v4_irab_hunter_test.dart' as irab;
import 'v4_robot_coding_test.dart' as robot;
import 'v4_science_lab_test.dart' as lab;
import 'v4_stage_test.dart' show mcq, phone, selectAll, seq, spin, tf;

const _left = LogicalKeyboardKey.arrowLeft, _right = LogicalKeyboardKey.arrowRight, _down = LogicalKeyboardKey.arrowDown, _up = LogicalKeyboardKey.arrowUp;
const _enter = LogicalKeyboardKey.enter, _space = LogicalKeyboardKey.space;
const _k1 = LogicalKeyboardKey.digit1, _k2 = LogicalKeyboardKey.digit2, _k3 = LogicalKeyboardKey.digit3, _k4 = LogicalKeyboardKey.digit4;

GameSession round(List<GameItem> items, {String key = 'x'}) => GameSession(items: items, templateKey: key)..start();

/// The thing the ring is drawn round, or null.
Finder ring() => find.byWidgetPredicate((w) => w is CustomPaint && w.foregroundPainter is StageRingPainter);

bool marked(WidgetTester t, Key key) =>
    find.descendant(of: find.byKey(key), matching: ring()).evaluate().isNotEmpty || find.ancestor(of: find.byKey(key), matching: ring()).evaluate().isNotEmpty;

Future<void> keys(WidgetTester t, List<LogicalKeyboardKey> list) async {
  for (final k in list) {
    await t.sendKeyEvent(k);
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<void> open(WidgetTester t, Widget game) async {
  phone(t);
  await t.pumpWidget(layoutHost(game, scale: 1, scaffold: false));
  await spin(t, 700);
}

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
    SharedPreferences.setMockInitialValues({});
    GameFeedback.instance.reset();
  });

  group('question stage', () {
    testWidgets('numbers, arrows, Enter, Space and Check finish a round', (t) async {
      final s = round([mcq(0), tf(1), selectAll(2), mcq(3)]);
      await open(t, ChallengeQuizGame(session: s, silent: true));
      expect(ring(), findsNothing, reason: 'nothing is marked before a key');
      // Enter on an untouched question answers nothing
      await keys(t, [_enter]);
      expect(s.trace, isEmpty);
      await keys(t, [_down]);
      expect(marked(t, const ValueKey('opt-0')), isTrue);
      await keys(t, [_down]);
      expect(marked(t, const ValueKey('opt-1')), isTrue);
      expect(ring(), findsOneWidget);
      await keys(t, [_enter]);
      expect(s.trace.single['a'], 1);
      await spin(t, 2000);
      expect(ring(), findsNothing, reason: 'a new question starts unmarked');
      await keys(t, [_k1]); // True
      await spin(t, 2000);
      // select all: 1 and 3 by number, Enter = Check
      await keys(t, [_k1, _k3, _enter]);
      expect(s.trace.last['a'], [0, 2]);
      await spin(t, 2400);
      await keys(t, [_k2]);
      await spin(t, 2000);
      expect(s.finished, isTrue);
      expect(s.score, s.maxScore);
    });

    testWidgets('select all on the arrows: Space picks, the Check button is reached and pressed', (t) async {
      final s = round([selectAll(0)]);
      await open(t, ChallengeQuizGame(session: s, silent: true));
      await keys(t, [_down, _space, _down, _down, _space, _down, _down]);
      expect(marked(t, const ValueKey('check')), isTrue);
      await keys(t, [_space]);
      expect(s.trace.single['a'], [0, 2]);
      await spin(t, 2400);
      expect(s.finished, isTrue);
    });

    testWidgets('Arabic true / false: the arrows follow the screen; a held key does not press again; Esc pauses', (t) async {
      AppConfig.lang = 'ar';
      final s = round([tf(0), mcq(1)]);
      await open(t, ChallengeQuizGame(session: s, silent: true));
      double x(int k) => t.getCenter(find.byKey(ValueKey('opt-$k'))).dx;
      expect(x(1) > x(0), isTrue, reason: 'True stands on the right in Arabic');
      await keys(t, [_left]);
      expect(marked(t, const ValueKey('opt-1')), isTrue, reason: 'the first one: the right one');
      await keys(t, [_left]);
      expect(marked(t, const ValueKey('opt-0')), isTrue);
      await keys(t, [_right]);
      expect(marked(t, const ValueKey('opt-1')), isTrue);
      await t.sendKeyDownEvent(_enter);
      await spin(t, 2000);
      await t.sendKeyRepeatEvent(_enter);
      await t.sendKeyUpEvent(_enter);
      expect(s.trace.length, 1);
      await keys(t, [LogicalKeyboardKey.escape]);
      await spin(t, 600);
      expect(s.paused, isTrue);
      await keys(t, [_k2]);
      expect(s.trace.length, 1, reason: 'the pause sheet is over the round');
      await t.tap(find.byKey(const ValueKey('games.pause.resume')));
      await spin(t, 600);
      await keys(t, [_k2]);
      expect(s.trace.length, 2, reason: 'the keys come back after the sheet');
      await spin(t, 2000);
      expect(s.finished, isTrue);
    });
  });

  group('drag board', () {
    testWidgets('Verse Builder in Arabic: ← is the next word to the left, each word goes to its place', (t) async {
      final s = round([seq(0, const ['قال', 'الولد', 'نعم'], show: const [0, 1, 2]), seq(1, const ['قال', 'الولد'], show: const [1, 0])]);
      await open(t, VerseBuilderGame(session: s, silent: true, advanceMs: 100));
      await keys(t, [_down]);
      expect(marked(t, const ValueKey('tray-0')), isTrue);
      await keys(t, [_left]);
      expect(marked(t, const ValueKey('tray-1')), isTrue);
      await keys(t, [_right, _enter]);
      expect(s.trace.single['a'], [0, 0]);
      expect(marked(t, const ValueKey('tray-1')), isTrue, reason: 'the mark goes on to the next piece');
      await keys(t, [_enter, _enter]);
      await spin(t, 900);
      await keys(t, [_k2, _k1]);
      await spin(t, 900);
      expect(s.finished, isTrue);
      expect(s.score, s.maxScore);
    });

    testWidgets('Drag-to-Place: pick, the mark jumps to the places, drop, and back', (t) async {
      final s = round([place.pair(0)], key: 'drag_place');
      await open(t, DragPlaceGame(session: s, silent: true, advanceMs: 100));
      // the tray shows Tunis, Cairo, Amman; the places Egypt, Jordan, Tunisia
      await keys(t, [_k1]);
      expect(marked(t, const ValueKey('slot-0')), isTrue);
      await keys(t, [_down, _down]);
      expect(marked(t, const ValueKey('slot-2')), isTrue);
      await keys(t, [_enter]);
      expect(s.trace.single['a'], [2, 2]);
      expect(marked(t, const ValueKey('tray-0')), isTrue);
      await keys(t, [_enter, _k1]); // Cairo, then the first open place
      await keys(t, [_k3, _k1]); // Amman, and the first place still open
      await spin(t, 900);
      expect(s.finished, isTrue);
      expect(s.score, s.maxScore);
    });

    testWidgets('a second piece can be dragged into a bucket that already holds a right one', (t) async {
      final s = round([place.body(0, board: false)], key: 'drag_place');
      await open(t, DragPlaceGame(session: s, silent: true, advanceMs: 100));
      for (final id in [1, 2]) {
        final g = await t.startGesture(t.getCenter(find.byKey(ValueKey('tray-$id'))));
        await t.pump(const Duration(milliseconds: 250));
        await g.moveTo(t.getCenter(find.byKey(const ValueKey('slot-1'))));
        await t.pump(const Duration(milliseconds: 50));
        await g.up();
        await spin(t, 500);
      }
      expect([for (final e in s.trace) e['a']], [[1, 1], [2, 1]]);
    });

    testWidgets("I'rab Hunter: the word, its basket and its case by key", (t) async {
      final s = irab.irabSession([irab.irabItem(0)]);
      await open(t, IrabHunterGame(session: s, silent: true, advanceMs: 100));
      // the tray: 3 (noun, jar) · 1 (noun, raf) · 0 (verb) · 2 (particle)
      await keys(t, [_k3]);
      expect(marked(t, const ValueKey('pick-0')), isTrue, reason: 'the basket row takes the mark');
      await keys(t, [_k2]); // verb
      await keys(t, [_k4, _k3]); // particle
      await keys(t, [_k2, _k1]); // noun, then its case
      await spin(t, 300);
      final cases = find.byKey(const ValueKey('case-panel'));
      expect(cases, findsOneWidget);
      await keys(t, [_k1]);
      await keys(t, [_k1, _k1]);
      await spin(t, 300);
      for (final k in [_k1, _k2, _k3, _k4]) {
        if (cases.evaluate().isEmpty) break;
        await keys(t, [k]);
        await spin(t, 900);
      }
      await spin(t, 900);
      expect(s.finished, isTrue);
    });
  });

  testWidgets('Science Lab: pick, pour, Mix; then a question', (t) async {
    final s = lab.session([lab.combine(0), lab.mcq(1)]);
    await open(t, ScienceLabGame(session: s, silent: true));
    // the shelf: salt, soda, oil, vinegar
    await keys(t, [_k2]);
    expect(marked(t, const ValueKey('lab-flask')), isTrue);
    await keys(t, [_enter, _k4, _k1]);
    for (var i = 0; i < 6 && !marked(t, const ValueKey('lab-mix')); i++) {
      await keys(t, [i.isEven ? _up : _right]);
    }
    expect(marked(t, const ValueKey('lab-mix')), isTrue);
    await keys(t, [_enter]);
    expect(s.trace.length, 1);
    await spin(t, 6000);
    await keys(t, [_k2]);
    await spin(t, 4000);
    expect(s.finished, isTrue);
    expect(s.score, s.maxScore);
  });

  testWidgets('Fractions Farm: the parts by number and by arrow, the steppers, Enter checks', (t) async {
    final s = farm.farmSession([farm.shapeItem(0, shape: 'bar', num: 3, d: 4), farm.opItem(1)]);
    await open(t, FractionsFarmGame(session: s, silent: true));
    await keys(t, [_k1, _k2, _right]);
    expect(ring(), findsOneWidget);
    await keys(t, [_right, _right, _space]);
    for (var i = 0; i < 4 && !marked(t, const ValueKey('ff-check')); i++) {
      await keys(t, [_down]);
    }
    await keys(t, [_enter]);
    expect(s.trace.length, 1);
    expect(s.score, greaterThan(0));
    await spin(t, 4000);
    await keys(t, [_down]);
    expect(ring(), findsOneWidget, reason: 'the steppers are reached');
    await keys(t, [_enter]);
    for (var i = 0; i < 6 && !marked(t, const ValueKey('ff-check')); i++) {
      await keys(t, [_down]);
    }
    await keys(t, [_enter]);
    await spin(t, 6000);
    expect(s.finished, isTrue);
  });

  testWidgets('Robot Coding: the blocks by number, Enter runs, Enter goes on', (t) async {
    final s = round([robot.item(0)], key: 'robot_coding');
    await open(t, RobotCodingView(session: s, silent: true, advanceMs: 0));
    await keys(t, [_k1, _k1, _k3, _k1, _k1, _enter]);
    await spin(t, 4000);
    expect(s.trace.single['a'], ['F', 'F', 'R', 'F', 'F']);
    await keys(t, [_enter]);
    await spin(t, 300);
    expect(s.finished, isTrue);
    expect(s.score, 2);
  });

  group('constellation', () {
    /// Walks to [star] on the arrows and presses it.
    Future<void> reach(WidgetTester t, ConstellationViewState v, int star) async {
      for (var i = 0; i < 24 && v.game.focused != star; i++) {
        final at = v.game.focused;
        if (at == null) {
          await keys(t, [_down]);
          continue;
        }
        final d = v.game.starCenter(star) - v.game.starCenter(at);
        final flat = d.dx.abs() > d.dy.abs();
        await keys(t, [flat ? (d.dx > 0 ? _right : _left) : (d.dy > 0 ? _down : _up)]);
        if (v.game.focused == at) await keys(t, [flat ? (d.dy > 0 ? _down : _up) : (d.dx > 0 ? _right : _left)]);
      }
      expect(v.game.focused, star);
      await keys(t, [_enter]);
    }

    testWidgets('an order set and a pair set, to the end', (t) async {
      final s = round([sky.order(0), sky.pairItem(1)], key: 'constellation');
      await sky.pumpView(t, s);
      final v = t.state<ConstellationViewState>(find.byType(ConstellationView));
      for (final ref in [0, 1, 2]) {
        await reach(t, v, v.round!.stars.indexWhere((x) => x.ref == ref));
      }
      expect(s.score, greaterThan(0));
      expect(v.game.revealing, isTrue);
      await spin(t, 1400);
      await keys(t, [_space]); // skips the drawing
      await spin(t, 1500);
      expect(v.itemIndex, 1);
      for (var p = 0; p < 3; p++) {
        final a = v.round!.stars.indexWhere((x) => x.ref == p);
        final b = v.round!.partnerOf(a);
        await reach(t, v, a);
        expect(v.round!.stars[v.game.focused!].side, isNot(v.round!.stars[a].side), reason: 'the mark jumps to the other side');
        await reach(t, v, b);
      }
      await spin(t, 4000);
      expect(s.finished, isTrue);
      expect(s.score, s.maxScore);
    });
  });

  group('sound switches', () {
    late List<FakeVoice> voices;
    late FakeSfx sfx;
    final audio = GameAudio.instance, fb = GameFeedback.instance;

    setUp(() async {
      await audio.reset();
      fb.reset();
      sfx = FakeSfx();
      voices = [];
      fb.playerFactory = () => sfx;
      fb.mediaBusy = () => false;
      audio.voiceFactory = () {
        final v = FakeVoice();
        voices.add(v);
        return v;
      };
    });
    tearDown(() async {
      await audio.reset();
      fb.reset();
    });

    test('each one stops its own sound only, and is remembered', () async {
      await audio.playMusic(GameMusic.kids);
      expect(voices.length, 2);
      await fb.setMuted(true);
      fb.play(GameSound.correct);
      expect(sfx.played, isEmpty);
      expect(fb.soundAllowed(), isFalse);
      expect(voices.every((v) => !v.disposed), isTrue, reason: 'the music plays on');
      await fb.setMuted(false);
      await fb.setMusic(false);
      await Future<void>.delayed(Duration.zero);
      expect(voices.every((v) => v.disposed), isTrue);
      fb.play(GameSound.correct);
      expect(sfx.played, [GameSound.correct]);
      await fb.setMusic(true);
      await Future<void>.delayed(Duration.zero);
      expect(voices.length, 4, reason: 'the track of the round comes back');
      await fb.setMusic(false);
      fb.reset();
      await fb.load();
      expect((fb.muted.value, fb.musicOn.value), (false, false));
    });

    test('the HUD button turns both off and gives back what was on', () async {
      await fb.setMusic(false);
      await fb.toggleSound();
      expect(fb.quiet, isTrue);
      fb.reset();
      await fb.load();
      expect(fb.quiet, isTrue);
      await fb.toggleSound();
      expect((fb.muted.value, fb.musicOn.value), (false, false));
    });

    test('a device muted before there were two switches stays quiet', () async {
      SharedPreferences.setMockInitialValues({'games.muted': true});
      await fb.load();
      expect(fb.quiet, isTrue);
      await fb.setMuted(false);
      fb.reset();
      await fb.load();
      expect((fb.muted.value, fb.musicOn.value), (false, false), reason: 'the music was never turned on');
    });

    testWidgets('the settings sheet has both', (t) async {
      await expectNoLayoutErrors(t, () => const SingleChildScrollView(child: GamesSettingsBody(reciters: [], selectedReciter: null)));
      await t.pumpWidget(layoutHost(const SingleChildScrollView(child: GamesSettingsBody(reciters: [], selectedReciter: null))));
      await t.tap(find.byKey(const ValueKey('games.settings.music')));
      await t.pump(const Duration(milliseconds: 300));
      expect((fb.muted.value, fb.musicOn.value), (false, false));
      await t.tap(find.byKey(const ValueKey('games.settings.sound')));
      await t.pump(const Duration(milliseconds: 300));
      expect((fb.muted.value, fb.musicOn.value), (true, false));
      AppConfig.disableList = [kGamesSoundsFeatureKey];
      await t.pumpWidget(layoutHost(SingleChildScrollView(key: UniqueKey(), child: const GamesSettingsBody(reciters: [], selectedReciter: null))));
      expect(find.byKey(const ValueKey('games.settings.music')), findsNothing);
    });
  });

  test('the classic memory cards are offered to nobody new but still play', () {
    expect(kRetiredEngines, {'memory'});
    expect(gameEditorEngines(null).map((e) => e.key), isNot(contains('memory')));
    expect(gameEditorEngines([(key: 'memory', nameAr: '', nameEn: ''), (key: 'quiz', nameAr: '', nameEn: '')]).map((e) => e.key), ['quiz']);
    expect(gameEngine('memory'), isNotNull);
  });

  testWidgets('result card: the plus stands before the number as it is read', (t) async {
    for (final (lang, dir) in [('ar', TextDirection.rtl), ('en', TextDirection.ltr)]) {
      AppConfig.lang = lang;
      await t.pumpWidget(layoutHost(SingleChildScrollView(key: ValueKey(lang), child: const GameFinishView(score: 3, max: 3, points: 30))));
      await t.pump(const Duration(seconds: 2));
      expect(t.widget<Text>(find.text(appDigits('+30'))).textDirection, dir);
    }
  });
}
