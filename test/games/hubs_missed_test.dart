// Hubs U1: "what you missed" on the result page. What `gameMissedOf` reads out of a finished round for every item
// type, what it does with missing or odd data, the sacred rule (never the learner's wrong arrangement of the text),
// the card (three, then all; hide a question), and the layout of the result page with it.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/games/core/game_items.dart';
import 'package:flutter_education_app/features/games/core/game_session.dart';
import 'package:flutter_education_app/features/games/shell/game_result.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

GameItem item(int n, ItemType type, Map<String, dynamic> body,
        {String q = 'Question', String? why, int id = 0, bool sacred = false, String? source}) =>
    GameItem(
      n: n,
      id: id == 0 ? 100 + n : id,
      type: type,
      body: body,
      sacred: sacred,
      sourceKind: source,
      prompt: GameText('سؤال $n', '$q $n'),
      explain: GameText(why, why),
    );

GameItem mcq(int n, {String? why, int id = 0}) => item(n, ItemType.mcq, {
      'options': [for (final o in const ['Alexandria', 'Cairo', 'Giza']) {'text': o}],
      'answer': 1,
    }, why: why, id: id);

/// A finished round of [items] with the answers [a] (item → answers in order).
GameSession played(List<GameItem> items, Map<int, List<Object?>> a, {String end = 'done', bool sacred = false}) {
  var now = 0;
  final s = GameSession(items: items, sacred: sacred, nowMs: () => now += 1000)..start();
  a.forEach((i, list) {
    for (final x in list) {
      expect(s.answer(i, x), isNotNull, reason: 'item $i answer $x');
    }
  });
  s.finish(end);
  return s;
}

const List<GameMissed> three = [
  GameMissed(prompt: 'ما عاصمة مصر؟', yours: 'الإسكندرية', right: 'القاهرة', explain: 'القاهرة أكبر مدن مصر ومقر الحكومة.', ref: QuestionRef('game_item', '1')),
  GameMissed(prompt: 'Which planets are rocky? A long question that runs over more than one line on a phone', yours: 'Jupiter, Saturn', right: 'Mars, Earth, Mercury'),
  GameMissed(prompt: 'الشمس نجم', unanswered: true, right: 'صح', source: 'كتاب العلوم', ref: QuestionRef('game_item', '3')),
  GameMissed(prompt: '', right: '3/4', yours: '1/2', ref: QuestionRef('game_item', '4')),
  GameMissed(prompt: 'Only the question is known', ref: QuestionRef('game_item', '5')),
];

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    translation.addAll(jsonDecode(File('docs/hubs/strings/new_u1.json').readAsStringSync()) as Map<String, dynamic>);
  });
  setUp(() => AppConfig.lang = 'en');

  group('gameMissedOf', () {
    test('nothing for no session, a running round or a perfect one', () {
      expect(gameMissedOf(null), isEmpty);
      final s = GameSession(items: [mcq(0)])..start();
      expect(gameMissedOf(s), isEmpty);
      expect(gameMissedOf(played([mcq(0), mcq(1)], {0: [1], 1: [1]})), isEmpty);
    });

    test('a wrong choice: the question, my answer, the right one, the explanation, what to hide', () {
      final m = gameMissedOf(played([mcq(0), mcq(1, why: 'Cairo is the capital.', id: 77)], {0: [1], 1: [0]}));
      expect(m, hasLength(1));
      expect(m.single.prompt, 'Question 1');
      expect(m.single.yours, 'Alexandria');
      expect(m.single.right, 'Cairo');
      expect(m.single.explain, 'Cairo is the capital.');
      expect(m.single.unanswered, isFalse);
      expect((m.single.ref!.source, m.single.ref!.ref), ('game_item', '77'));
    });

    test('Arabic takes the Arabic side', () {
      AppConfig.lang = 'ar';
      final m = gameMissedOf(played([mcq(0)], {0: [2]}));
      expect(m.single.prompt, 'سؤال 0');
    });

    test('an unanswered question is listed only when the round was played to its end', () {
      final items = [mcq(0), mcq(1), mcq(2)];
      final done = gameMissedOf(played(items, {0: [1]}));
      expect([for (final m in done) (m.prompt, m.unanswered, m.yours)], [('Question 1', true, null), ('Question 2', true, null)]);
      expect(done.first.right, 'Cairo');
      for (final end in ['timer', 'lives', 'quit']) {
        expect(gameMissedOf(played(items, {0: [0]}, end: end)).map((m) => m.prompt), ['Question 0'], reason: end);
      }
    });

    test('true / false, select all, fraction, combine', () {
      final items = [
        item(0, ItemType.trueFalse, {'answer': true}),
        item(1, ItemType.selectAll, {
          'options': [for (final o in const ['Mars', 'Jupiter', 'Earth', 'Saturn']) {'text': o}],
          'answers': [0, 2],
        }),
        item(2, ItemType.fraction, {'shape': 'pizza', 'n': 6, 'd': 8}),
        item(3, ItemType.combine, {
          'ingredients': [
            {'key': 'vinegar', 'label': {'ar': 'خل', 'en': 'Vinegar'}},
            {'key': 'soda', 'label': {'ar': 'صودا', 'en': 'Baking soda'}},
            {'key': 'water', 'label': {'ar': 'ماء', 'en': 'Water'}},
          ],
          'answer': ['soda', 'vinegar'],
        }),
      ];
      final m = gameMissedOf(played(items, {0: [0], 1: [[0, 1]], 2: [[1, 2]], 3: [[0, 2]]}));
      expect([for (final x in m) (x.yours, x.right)], [
        ('False', 'True'),
        ('Mars, Jupiter', 'Mars, Earth'),
        (isolateMath('1/2'), isolateMath('3/4')),
        ('Vinegar, Water', 'Baking soda, Vinegar'),
      ]);
    });

    test('a sentence: my words in their places, the right sentence; a slot left empty is a gap', () {
      final seq = item(0, ItemType.sequence, {
        'mode': 'order',
        'unit': 'word',
        'tokens': ['the', 'cat', 'sat', 'down'],
        'eq': [0, 1, 2, 3],
        'blanks': [1, 2, 3],
        'extra': ['dog'],
      });
      final m = gameMissedOf(played([seq], {0: [[1, 4], [1, 1], [2, 2]]})).single;
      // the first try of a slot is the answer (the grader's rule), the slot never tried is a gap
      expect(m.yours, 'the dog sat …');
      expect(m.right, 'the cat sat down');
    });

    test('sacred text is shown only as it is: never my wrong arrangement of it', () {
      final ayah = item(0, ItemType.sequence, {
        'mode': 'order',
        'unit': 'word',
        'tokens': ['A', 'B', 'C'],
        'eq': [0, 1, 2],
        'blanks': [0, 1, 2],
      }, sacred: true);
      final m = gameMissedOf(played([ayah], {0: [[0, 1], [1, 0], [2, 2]]})).single;
      expect(m.yours, isNull);
      expect(m.right, 'A B C');
      final bySource = item(0, ItemType.sequence, ayah.body, source: 'quran');
      expect(gameMissedOf(played([bySource], {0: [[0, 1]]}, end: 'quit')).single.yours, isNull);
      expect(gameMissedOf(played([item(0, ItemType.sequence, ayah.body)], {0: [[0, 1]]}, sacred: true, end: 'quit')).single.yours, isNull);
    });

    test('sorting words and matching pairs: what went where, and where it belongs', () {
      final sort = item(0, ItemType.classify, {
        'buckets': [
          {'key': 'verb', 'label': {'ar': 'فعل', 'en': 'Verb'}},
          {'key': 'noun', 'label': {'ar': 'اسم', 'en': 'Noun'}},
        ],
        'cases': [
          {'key': 'raf', 'label': {'ar': 'رفع', 'en': 'Raf'}},
          {'key': 'nasb', 'label': {'ar': 'نصب', 'en': 'Nasb'}},
        ],
        'tokens': [
          {'text': 'wrote', 'bucket': 'verb', 'case': null},
          {'text': 'student', 'bucket': 'noun', 'case': 'raf'},
        ],
      });
      final pairs = item(1, ItemType.pair, {
        'pairs': [
          {'a': 'Egypt', 'b': 'Cairo'},
          {'a': 'Jordan', 'b': 'Amman'},
          {'a': 'Tunisia', 'b': 'Tunis'},
        ],
      });
      final m = gameMissedOf(played([sort, pairs], {
        0: [[0, 1], [1, 1], [1, 1, 1]],
        1: [[0, 1], [1, 1]],
      }));
      expect(m[0].yours, 'wrote: Noun, student: Nasb');
      expect(m[0].right, 'wrote: Verb, student: Noun, Raf');
      expect(m[1].yours, 'Egypt ↔ Amman');
      // the pair that went wrong and the one never tried
      expect(m[1].right, 'Egypt ↔ Cairo, Tunisia ↔ Tunis');
    });

    test('missing data never throws: an item it cannot read still gives its question', () {
      final odd = [
        item(0, ItemType.mcq, {}),
        item(1, ItemType.selectAll, {'options': 'x'}),
        item(2, ItemType.sequence, {}),
        item(3, ItemType.classify, {'tokens': [1, 2]}),
        item(4, ItemType.pair, {'pairs': [null]}),
        item(5, ItemType.fraction, {'op': 'add'}),
        item(6, ItemType.combine, {}),
        item(7, ItemType.trueFalse, {}),
        item(8, ItemType.program, {'w': 2}),
        const GameItem(n: 9, type: ItemType.mcq, body: {'options': [{'text': 'a'}, {'text': 'b'}], 'answer': 0}),
      ];
      var now = 0;
      final s = GameSession(items: odd, nowMs: () => now += 1000)..start();
      s.answer(9, 1);
      s.finish();
      final m = gameMissedOf(s);
      expect(m, hasLength(greaterThanOrEqualTo(2)));
      final last = m.last;
      expect((last.prompt, last.yours, last.right, last.explain, last.source, last.ref), ('', 'b', 'a', null, null, null));
      for (final x in m.take(m.length - 1)) {
        expect(x.prompt, startsWith('Question'));
      }
    });
  });

  group('the card', () {
    testWidgets('three questions, then all of them; my answer, the right one, the explanation', (tester) async {
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: GameMissedCard(items: three, canHide: false)), scale: 1));
      expect(find.text('What you missed'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.byKey(const ValueKey('games.missed.2')), findsOneWidget);
      expect(find.byKey(const ValueKey('games.missed.3')), findsNothing);
      expect(find.text('الإسكندرية'), findsOneWidget);
      expect(find.text('القاهرة'), findsOneWidget);
      expect(find.text('القاهرة أكبر مدن مصر ومقر الحكومة.'), findsOneWidget);
      expect(find.text('You did not answer this one'), findsOneWidget);
      // no student, no switch: nothing to hide
      expect(find.text('Hide this question'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('games.missed.all')));
      await tester.tap(find.byKey(const ValueKey('games.missed.all')));
      await tester.pump();
      expect(find.byKey(const ValueKey('games.missed.4')), findsOneWidget);
      expect(find.byKey(const ValueKey('games.missed.all')), findsNothing);
      // a question with nothing but its text draws no empty line
      expect(find.byKey(const ValueKey('games.missed.4.yours')), findsNothing);
      expect(find.byKey(const ValueKey('games.missed.4.right')), findsNothing);
    });

    testWidgets('hide this question: only where it can be hidden; a hidden one folds to one line', (tester) async {
      final asked = <GameMissed>[];
      var answer = false;
      await tester.pumpWidget(layoutHost(
          SingleChildScrollView(
              child: GameMissedCard(
                  items: three,
                  canHide: true,
                  onHide: (q) async {
                    asked.add(q);
                    return answer;
                  })),
          scale: 1));
      expect(find.text('Hide this question'), findsNWidgets(3));
      // closed without hiding: nothing changes
      await tester.tap(find.byKey(const ValueKey('games.missed.0.hide')));
      await tester.pump();
      await tester.pump();
      expect(asked.single.prompt, three[0].prompt);
      expect(find.byKey(const ValueKey('games.missed.0')), findsOneWidget);
      answer = true;
      await tester.tap(find.byKey(const ValueKey('games.missed.0.hide')));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('games.missed.0')), findsNothing);
      expect(find.byKey(const ValueKey('games.missed.hidden.0')), findsOneWidget);
      expect(find.text('This question is hidden. You will not see it again.'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('without an id a question has no hide link (the hubs\' sheet needs one)', (tester) async {
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: GameMissedCard(items: three, canHide: true)), scale: 1));
      // the second one has no ref
      expect(find.byKey(const ValueKey('games.missed.0.hide')), findsOneWidget);
      expect(find.byKey(const ValueKey('games.missed.1.hide')), findsNothing);
      expect(find.byKey(const ValueKey('games.missed.2.hide')), findsOneWidget);
    });

    testWidgets('the result page with the card and a kept gun fits a phone and a desktop, ar / en, large text', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          padding: const EdgeInsets.only(top: 80),
          child: GameFinishView(
            score: 5,
            max: 10,
            stars: 2,
            points: 120,
            coins: 5,
            gameTitle: 'Rocket shooter',
            upgrade: (icon: Icons.rocket_launch_rounded, label: 'hub_shooter_kept_3'.tr),
            missed: three,
            canHide: true,
            onHide: (_) async => true,
            onReplay: () {},
            onDone: () {},
          ),
        ),
        act: (t) async {
          await t.ensureVisible(find.byKey(const ValueKey('games.missed.all')));
          await t.tap(find.byKey(const ValueKey('games.missed.all')));
        },
      );
    });

    testWidgets('no missed question, no card', (tester) async {
      await tester.pumpWidget(layoutHost(SingleChildScrollView(padding: const EdgeInsets.only(top: 80), child: GameFinishView(score: 3, max: 3, onDone: () {})), scale: 1));
      expect(find.byKey(const ValueKey('games.finish.missed')), findsNothing);
      expect(find.byKey(const ValueKey('games.finish.upgrade')), findsNothing);
    });
  });
}
