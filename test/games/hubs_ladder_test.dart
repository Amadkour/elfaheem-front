// Hubs U2: which question comes next (core/game_deck.dart: the ladder, hidden questions), what a play sends
// (../back docs/hubs/api_games.md §4, api_reports.md §1.1), and that every template leaves a hidden question.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/game_deck.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/game_play_page.dart';
import 'package:flutter_education_app/features/games/shell/game_result.dart';
import 'package:flutter_education_app/features/games/shell/game_shell.dart' show GameSessionShell;
import 'package:flutter_education_app/features/games/shell/game_sounds.dart';
import 'package:flutter_education_app/features/games/templates/register_all.dart';
import 'package:flutter_education_app/features/hubs/games_hub.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/hubs_u2_demo.dart';
import '../ui/layout_harness.dart';

GameSession round({bool ladder = true, int count = 8, int n = 6}) {
  var now = 0;
  return GameSession.fromDraw(drawJson('challenge_quiz', ladder: ladder, count: count, n: n), nowMs: () => now += 500)!..start();
}

/// Plays the next question of [s] right or wrong; its position in the draw.
int one(GameSession s, int after, {bool right = true}) {
  final i = s.next(after);
  s.answer(i, right ? 0 : 1);
  return s.items[i].id - 100;
}

void main() {
  setUpAll(loadU2Strings);
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
    SharedPreferences.setMockInitialValues({});
    GameFeedback.instance.reset();
  });

  group('the ladder', () {
    test('three right in a row: one step harder; two wrong: one easier; never the same question twice', () {
      final s = round();
      expect([for (var i = 0; i < 3; i++) one(s, i - 1)], [0, 1, 2]);
      expect(one(s, 2, right: false), 8);
      expect(one(s, 3, right: false), 9);
      // back on the middle step, which has one left, then the nearest one (the easier of two)
      expect([one(s, 4), one(s, 5)], [3, 4]);
      expect(one(s, 6), 5);
      expect(s.next(7), -1);
      expect(s.deck.picked, [0, 1, 2, 8, 9, 3, 4, 5]);
      expect(s.deck.picked!.toSet().length, 8);
    });

    test('two right do not move it, a wrong one starts the run again', () {
      final s = round();
      expect([one(s, -1), one(s, 0), one(s, 1, right: false), one(s, 2)], [0, 1, 2, 3]);
      expect(s.deck.level, 'medium');
    });

    test('at the top it stays; nothing outside what the server sent', () {
      final s = round(count: 12);
      final got = [for (var i = 0; i < 12; i++) one(s, i - 1)];
      expect(got.take(7), [0, 1, 2, 8, 9, 10, 11]);
      expect(got.toSet(), {for (var i = 0; i < 12; i++) i});
    });

    test('bad positions are dropped; no ladder plays the draw in order', () {
      final d = GameDeck([for (var i = 0; i < 3; i++) GameItem.fromJson(mcqJson(i))!],
          ladder: const GameLadder(centre: 'x', count: 9, steps: [GameLadderStep(level: 'a', positions: [0, 0, 7, -1, 2])]));
      expect(d.items.length, 3);
      expect(d.next(-1), 0);
      final plain = round(ladder: false);
      expect([for (var i = 0; i < 6; i++) one(plain, i - 1)], [0, 1, 2, 3, 4, 5]);
      expect(plain.deck.picked, isNull);
    });
  });

  group('what the play sends', () {
    test('picked in the order served, the trace counted in it, every shown id, the total over the graded list', () {
      final s = round();
      for (var i = 0; i < 3; i++) {
        one(s, i - 1);
      }
      s.next(2); // shown, not answered
      s.finish('quit');
      final sub = V4PlaySubmission.of(s, gameId: 2, durationS: 9), p = sub.payload;
      expect(p['picked'], [0, 1, 2, 8]);
      expect([for (final e in (p['trace'] as List).cast<Map>()) if (e['i'] as int >= 0) e['i']], [0, 1, 2]);
      expect(p['shown_ids'], [100, 101, 102, 108]);
      expect((p['score'], p['max_score'], p['draw_id']), (3, 8, 'd2'));
      // the server's list: picked, the rest of the centre step, then from 0 up
      expect(s.deck.graded, [0, 1, 2, 8, 3, 4, 5, 6]);
    });

    test('no ladder: no picked, the draw\'s own total', () {
      final s = round(ladder: false);
      one(s, -1);
      s.finish('done');
      final p = V4PlaySubmission.of(s, gameId: 2).payload;
      expect(p.containsKey('picked'), isFalse);
      expect(p['max_score'], 6);
      expect(p['shown_ids'], [100]);
    });
  });

  group('a hidden question', () {
    test('is left without an answer, sends none, leaves the total and is not missed', () {
      final s = round(ladder: false);
      var at = s.next(-1);
      s.onLeave = () => at = s.next(at);
      s.answer(at, 0);
      at = s.next(at);
      expect(s.hide({101, 103}), isTrue);
      expect(at, 2, reason: 'went on');
      s.answer(at, 1);
      expect(s.next(at), 4, reason: 'the other hidden one is passed over');
      s.answer(4, 0);
      s.finish('done');
      final sub = V4PlaySubmission.of(s, gameId: 2);
      expect([for (final e in sub.trace!) if (e['i'] as int >= 0) e['i']], [0, 2, 4]);
      expect(sub.maxScore, 6, reason: 'the server takes what it excludes itself');
      // 6 questions: only one may leave (a fifth, five stay graded)
      expect(s.deck.leftOut, [101]);
      expect(sub.shownMax, 5);
      final ids = [for (final m in gameMissedOf(s)) m.ref?.ref];
      expect(ids, contains('102'));
      expect(ids.toSet().intersection({'101', '103'}), isEmpty);
      expect([for (final m in gameMissedOf(s, leftOut: [102])) m.ref?.ref], isNot(contains('102')));
    });

    test('one that has its answer stays and counts', () {
      final s = round(ladder: false);
      var left = 0;
      s.onLeave = () => left++;
      s.next(-1);
      s.answer(0, 1);
      expect(s.hide({100}), isFalse);
      expect((left, s.deck.leftOut.length), (0, 0));
    });

    test('in a ladder it is never served again', () {
      final s = round();
      one(s, -1);
      s.hide({101, 102});
      expect([for (var i = 0; i < 3; i++) one(s, i)], [3, 4, 8], reason: 'the third right one goes a step up');
      expect(s.deck.picked, [0, 3, 4, 8]);
    });
  });

  group('every template', () {
    final stored = {
      for (final i in (jsonDecode(File('docs/games-v4/fixtures/items_stored.json').readAsStringSync()) as Map)['items'] as List) (i as Map)['type'] as String: i,
    };
    // the last fixture of these two types is for other games: a plain sentence, and no case endings to choose
    stored['sequence'] = {
      'type': 'sequence',
      'prompt': {'ar': 'رتّب', 'en': 'Order'},
      'body': {'mode': 'order', 'unit': 'word', 'tokens': ['one', 'two', 'three', 'four'], 'distractors': 0},
    };
    setUp(mockRequestPlugins);

    for (final tp in kReadyTemplates) {
      testWidgets('${tp.key}: the question on screen can be hidden and the round goes on', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final type = tp.accepts.firstWhere((x) => stored.containsKey(x.wire) && !(tp.key == 'drag_place' && x == ItemType.classify));
        final items = [
          for (var i = 0; i < 6; i++) GameItem.fromJson({...jsonDecode(jsonEncode(stored[type.wire])) as Map<String, dynamic>, 'n': i, 'id': 100 + i})!,
        ];
        final host = GameSession(items: items, templateKey: tp.key, seed: 3, settings: const GameSettings(music: false));
        await tester.runAsync(() async {
          await tester.pumpWidget(layoutHost(tp.play(host), scaffold: false, scale: 1));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        host.start();
        // quiz_rush plays a session of its own over the host's
        for (var i = 0; i < 200 && (host.deck.current < 0 || find.byType(GameSessionShell).evaluate().isEmpty); i++) {
          if (i % 20 == 0) await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 50));
        }
        final s = tester.widget<GameSessionShell>(find.byType(GameSessionShell)).session;
        expect(s.deck.current, greaterThanOrEqualTo(0), reason: 'no question reported');
        expect(s.onLeave, isNotNull);
        final id = s.items[s.deck.current].id, lives = s.lives;
        expect(s.hide({id}), isTrue);
        for (var i = 0; i < 160 && !s.finished && (s.deck.current < 0 || s.items[s.deck.current].id == id); i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(tester.takeException(), isNull);
        expect(s.finished || s.items[s.deck.current].id != id, isTrue, reason: 'still on the hidden question');
        expect(s.finished, isFalse, reason: 'five questions are left');
        expect([for (final e in s.trace) if (e['i'] as int >= 0) e], isEmpty);
        expect(s.lives, lives);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }
  });
}
