// Every kind of grammar exercise as the child meets it (nahw_exercise_view.dart inside NahwRoundView): it draws with
// its full tashkeel, takes an answer by tap (and by keyboard), Check waits for a whole answer, the right answer and the
// explanation are NOT on the screen before the check, after it the verdict is told (and announced) and the answer can no
// longer be changed. In a test (reveal off) nothing is told at all. Long vowelled sentences fit a 320 px phone at 1.3.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/nahw/nahw_exercise_view.dart';
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _why = 'الشرح: لأن القاعدة تقول ذلك.';

NahwExercise _ex(String kind, String prompt, Map<String, dynamic> data, Map<String, dynamic> answer, {int id = 1, String en = 'Do it'}) =>
    NahwExercise(id: id, kind: kind, prompt: prompt, promptEn: en, data: data, answer: answer, explanation: _why);

final _choose = _ex('choose', 'أيّ الكلمات الآتية فعل؟', {'options': ['قَلَمٌ', 'جَلَسَ', 'إِلَى', 'بَيْتٌ']}, {'index': 1});
final _wordPick = _ex('choose', 'أين الفاعل في الجملة: نَجَحَ الطَّالِبُ المُجْتَهِدُ؟', {'options': ['نَجَحَ', 'الطَّالِبُ', 'المُجْتَهِدُ']}, {'index': 1},
    en: 'Where is the subject in: نَجَحَ الطَّالِبُ المُجْتَهِدُ?');
final _fill = _ex('fill', 'أكمل', {'text': 'ذَهَبَ ___ إِلَى المَدْرَسَةِ', 'options': ['الطَّالِبُ', 'الطَّالِبَ', 'الطَّالِبِ']}, {'text': 'الطَّالِبُ'});
final _fillTyped = _ex('fill', 'أكمل', {'text': 'الكلمة اسم وفعل و___'}, {'text': 'حرف'});
final _classify = _ex('classify', 'صنّف الكلمات', {
  'categories': [
    {'key': 'ism', 'label_ar': 'اسم', 'label_en': 'Noun'},
    {'key': 'fil', 'label_ar': 'فعل', 'label_en': 'Verb'},
  ],
  'items': [
    {'text': 'كِتَابٌ'},
    {'text': 'ذَهَبَ'},
  ],
}, {
  'items': ['ism', 'fil'],
});
final _ending = _ex('case_ending', 'اضبط آخر الكلمة المحددة.', {
  'sentence': 'هَبَطَ العُصْفُورُ عَلَى الشجرة',
  'word': 'الشجرة',
  'options': ['الشَّجَرَةِ', 'الشَّجَرَةُ', 'الشَّجَرَةَ'],
}, {
  'index': 0,
});
final _fix = _ex('fix', 'في الجملة خطأ واحد: حدّده ثم صحّحه.', {
  'sentence': 'خَرَجَ التَّلَامِيذُ مِنَ الفَصْلُ',
  'words': ['خَرَجَ', 'التَّلَامِيذُ', 'مِنَ', 'الفَصْلُ'],
  'options': ['الفَصْلُ', 'الفَصْلَ', 'الفَصْلِ'],
}, {
  'wrong_index': 3,
  'correct': 'الفَصْلِ',
});
/// A round of one exercise, as the lesson page holds it.
class _Round extends StatefulWidget {
  const _Round(this.exercise, {this.reveal = true, this.initial = const NahwResponse()});
  final NahwExercise exercise;
  final bool reveal;
  final NahwResponse initial;

  @override
  State<_Round> createState() => _RoundState();
}

class _RoundState extends State<_Round> {
  late NahwResponse r = widget.initial;
  bool checked = false;
  int changes = 0, checks = 0, nexts = 0;

  @override
  Widget build(BuildContext context) => NahwRoundView(
        exercise: widget.exercise,
        index: 0,
        total: 2,
        score: widget.reveal ? 0 : null,
        reveal: widget.reveal,
        response: r,
        checked: checked,
        onChanged: (v) => setState(() {
          r = v;
          changes++;
        }),
        onCheck: () => setState(() {
          checked = true;
          checks++;
        }),
        onNext: () => setState(() => nexts++),
      );
}

Future<void> _pumps(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f, warnIfMissed: false);
  await _pumps(tester);
}

Finder _k(String key) => find.byKey(ValueKey(key));

Future<_RoundState> _open(WidgetTester tester, NahwExercise e, {bool reveal = true, NahwResponse initial = const NahwResponse()}) async {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(layoutHost(_Round(e, reveal: reveal, initial: initial), scale: 1));
  await _pumps(tester, 3);
  return tester.state<_RoundState>(find.byType(_Round));
}

/// Nothing of the answer is on the screen: no verdict, no explanation, no "right answer" line.
void _expectNothingTold() {
  expect(_k('nahw.feedback'), findsNothing);
  expect(find.textContaining('الشرح'), findsNothing, reason: 'the explanation waits for the check');
  expect(find.textContaining('The right answer'), findsNothing);
  expect(find.textContaining('الإجابة الصحيحة'), findsNothing);
}

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('choose', () {
    testWidgets('Check waits for a pick; a wrong pick is told with the right answer and why; then it is locked', (tester) async {
      final s = await _open(tester, _choose);
      for (final o in _choose.options) {
        expect(find.text(o), findsOneWidget, reason: 'the option with every haraka');
      }
      _expectNothingTold();
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0, reason: 'nothing to check yet');
      await _tap(tester, _k('learn.option.0'));
      expect(s.r.choice, 0);
      await _tap(tester, _k('learn.option.3'));
      expect(s.r.choice, 3, reason: 'the pick can change until the check');
      _expectNothingTold();
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 1);
      expect(_k('nahw.feedback'), findsOneWidget);
      expect(find.textContaining('The right answer: جَلَسَ'), findsOneWidget);
      expect(find.textContaining(_why), findsOneWidget);
      expect(_k('nahw.check'), findsNothing, reason: 'no second check');
      final before = s.changes;
      await _tap(tester, _k('learn.option.1'));
      expect(s.changes, before, reason: 'the answer cannot be changed after the verdict');
      expect(s.r.choice, 3);
      await _tap(tester, _k('learn.feedback.action'));
      expect(s.nexts, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a right pick: the calm "why", no "right answer" line', (tester) async {
      final s = await _open(tester, _choose);
      await _tap(tester, _k('learn.option.1'));
      await _tap(tester, _k('nahw.check'));
      expect(nahwGrade(_choose, s.r).correct, isTrue);
      expect(_k('nahw.feedback'), findsOneWidget);
      expect(find.textContaining(_why), findsOneWidget);
      expect(find.textContaining('The right answer'), findsNothing);
      expect(find.textContaining('Not this one'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the keyboard: Tab to an option, Space picks it', (tester) async {
      final s = await _open(tester, _choose);
      for (var i = 0; i < 12 && s.r.choice == null; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await _pumps(tester, 2);
      }
      expect(s.r.choice, isNotNull, reason: 'an option can be reached and picked without a pointer');
      expect(s.checked, isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the words of the sentence are the options: tapped on the board, the question without the sentence', (tester) async {
      final s = await _open(tester, _wordPick);
      expect(find.text('Where is the subject in?'), findsOneWidget);
      expect(_k('learn.option.0'), findsNothing, reason: 'no list under the board');
      for (final (i, w) in _wordPick.options.indexed) {
        expect(find.descendant(of: _k('nahw.word.1.$i'), matching: find.text(w)), findsOneWidget);
      }
      await _tap(tester, _k('nahw.word.1.2'));
      expect(s.r.choice, 2);
      _expectNothingTold();
      await _tap(tester, _k('nahw.check'));
      expect(find.textContaining('The right answer: الطَّالِبُ'), findsOneWidget);
      final before = s.changes;
      await _tap(tester, _k('nahw.word.1.1'));
      expect(s.changes, before);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('fill', () {
    testWidgets('the gap shows, then the picked word stands in it; the chips lock after the check', (tester) async {
      final s = await _open(tester, _fill);
      expect(find.text('ذَهَبَ ___ إِلَى المَدْرَسَةِ'), findsOneWidget);
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0);
      await _tap(tester, _k('nahw.fill.1.1'));
      expect(s.r.choice, 1);
      expect(find.text('ذَهَبَ الطَّالِبَ إِلَى المَدْرَسَةِ'), findsOneWidget, reason: 'the sentence is read with the picked word, marks and all');
      _expectNothingTold();
      await _tap(tester, _k('nahw.check'));
      expect(find.textContaining('The right answer: الطَّالِبُ'), findsOneWidget);
      final before = s.changes;
      await _tap(tester, _k('nahw.fill.1.0'));
      expect(s.changes, before);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('no choices: the word is typed, with the harakat row; spaces are not an answer', (tester) async {
      final s = await _open(tester, _fillTyped);
      final field = find.descendant(of: _k('nahw.fill.1.typed'), matching: find.byType(TextField));
      expect(field, findsOneWidget);
      expect(_k('nahw.fill.1.haraka.64e'), findsOneWidget);
      await tester.enterText(field, '   ');
      await _pumps(tester, 2);
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0);
      await tester.enterText(field, 'حرف');
      await _pumps(tester, 2);
      expect(s.r.text, 'حرف');
      expect(find.text('الكلمة اسم وفعل وحرف'), findsOneWidget);
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 1);
      expect(nahwGrade(_fillTyped, s.r).correct, isTrue);
      expect(field, findsNothing, reason: 'nothing more to type after the verdict');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('case_ending', () {
    testWidgets('the picked ending is read inside the sentence; right is told as right', (tester) async {
      final s = await _open(tester, _ending);
      expect(_k('nahw.case.sentence.1'), findsOneWidget);
      for (final (i, o) in _ending.options.indexed) {
        expect(find.descendant(of: _k('nahw.case.1.$i'), matching: find.text(o)), findsOneWidget);
      }
      _expectNothingTold();
      await _tap(tester, _k('nahw.case.1.2'));
      expect(s.r.choice, 2);
      expect(find.descendant(of: _k('nahw.case.sentence.1'), matching: find.textContaining('الشَّجَرَةَ', findRichText: true)), findsWidgets,
          reason: 'the sentence shows the word with the ending picked');
      await _tap(tester, _k('nahw.case.1.0'));
      await _tap(tester, _k('nahw.check'));
      expect(nahwGrade(_ending, s.r).correct, isTrue);
      expect(find.textContaining('The right answer'), findsNothing);
      final before = s.changes;
      await _tap(tester, _k('nahw.case.1.1'));
      expect(s.changes, before);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('fix', () {
    testWidgets('the corrections show only once a word is tapped; the wrong word and its right form are both needed', (tester) async {
      final s = await _open(tester, _fix);
      for (final (i, w) in _fix.words.indexed) {
        expect(find.descendant(of: _k('nahw.fix.1.word.$i'), matching: find.text(w)), findsOneWidget);
      }
      expect(_k('nahw.fix.1.option.0'), findsNothing);
      expect(_k('nahw.fix.1.fixed'), findsNothing, reason: 'the corrected sentence waits for the check');
      await _tap(tester, _k('nahw.fix.1.word.1'));
      expect(s.r.wrongIndex, 1);
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0, reason: 'a word found but not corrected is half an answer');
      await _tap(tester, _k('nahw.fix.1.option.2'));
      // another word: the correction starts again
      await _tap(tester, _k('nahw.fix.1.word.3'));
      expect((s.r.wrongIndex, s.r.choice), (3, null));
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0);
      await _tap(tester, _k('nahw.fix.1.option.2'));
      _expectNothingTold();
      await _tap(tester, _k('nahw.check'));
      expect(nahwGrade(_fix, s.r).correct, isTrue);
      expect(find.descendant(of: _k('nahw.fix.1.fixed'), matching: find.text('خَرَجَ التَّلَامِيذُ مِنَ الفَصْلِ')), findsOneWidget);
      expect(_k('nahw.fix.1.option.0'), findsNothing);
      expect(_k('nahw.fix.1.mode'), findsNothing);
      final before = s.changes;
      await _tap(tester, _k('nahw.fix.1.word.0'));
      expect(s.changes, before);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the right word with the wrong form is wrong, and the right sentence is shown', (tester) async {
      final s = await _open(tester, _fix);
      await _tap(tester, _k('nahw.fix.1.word.3'));
      await _tap(tester, _k('nahw.fix.1.option.1'));
      await _tap(tester, _k('nahw.check'));
      expect(nahwGrade(_fix, s.r).correct, isFalse);
      expect(find.textContaining('The right answer'), findsOneWidget);
      expect(find.descendant(of: _k('nahw.fix.1.fixed'), matching: find.text('خَرَجَ التَّلَامِيذُ مِنَ الفَصْلِ')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('typed without the case ending is not the correction; with it, it is', (tester) async {
      final e = _ex('fix', 'صحّح الخطأ', {
        'words': ['ذهب', 'الطالبَ', 'إلى', 'المدرسة'],
      }, {
        'wrong_index': 1,
        'correct': 'الطالبُ',
      });
      final s = await _open(tester, e);
      await _tap(tester, _k('nahw.fix.1.word.1'));
      final field = find.descendant(of: _k('nahw.fix.1.typed'), matching: find.byType(TextField));
      await tester.enterText(field, 'الطالب');
      await _pumps(tester, 2);
      expect(nahwGrade(e, s.r).correct, isFalse);
      await _tap(tester, _k('nahw.fix.1.haraka.64f'));
      expect(s.r.text, 'الطالبُ');
      await _tap(tester, _k('nahw.check'));
      expect(nahwGrade(e, s.r).correct, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('rewrite the whole sentence: it starts from the sentence, unchanged is no answer, corrected is right', (tester) async {
      final s = await _open(tester, _fix);
      await _tap(tester, _k('nahw.fix.1.mode'));
      final field = find.descendant(of: _k('nahw.fix.1.sentence'), matching: find.byType(TextField));
      expect(tester.widget<TextField>(field).controller!.text, 'خَرَجَ التَّلَامِيذُ مِنَ الفَصْلُ');
      expect(_k('nahw.fix.1.word.0'), findsNothing);
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0, reason: 'the sentence as it was is not a correction');
      await tester.enterText(field, 'خَرَجَ التَّلَامِيذُ مِنَ الفَصْلِ');
      await _pumps(tester, 2);
      expect(s.r.toAnswer(_fix), {'exercise_id': 1, 'sentence': 'خَرَجَ التَّلَامِيذُ مِنَ الفَصْلِ'});
      await _tap(tester, _k('nahw.check'));
      expect(nahwGrade(_fix, s.r).correct, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('back from rewriting: the answer starts again from nothing', (tester) async {
      final s = await _open(tester, _fix);
      await _tap(tester, _k('nahw.fix.1.mode'));
      final field = find.descendant(of: _k('nahw.fix.1.sentence'), matching: find.byType(TextField));
      await tester.enterText(field, 'خرج التلاميذ');
      await _pumps(tester, 2);
      await _tap(tester, _k('nahw.fix.1.mode'));
      expect((s.r.sentence, s.r.wrongIndex, s.r.text, s.r.choice), (null, null, null, null));
      expect(_k('nahw.fix.1.word.0'), findsOneWidget);
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('classify', () {
    testWidgets('Check waits for every word; after it each word is told right or wrong and the board is gone', (tester) async {
      final s = await _open(tester, _classify);
      await _tap(tester, _k('nahw.sort.1.word.0'));
      await _tap(tester, _k('nahw.sort.1.drop.fil'));
      expect(s.r.items, ['fil', null]);
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0, reason: 'one word is still unsorted');
      await _tap(tester, _k('nahw.sort.1.word.1'));
      await _tap(tester, _k('nahw.sort.1.drop.fil'));
      _expectNothingTold();
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 1);
      expect(_k('nahw.sort.1'), findsNothing);
      expect(_k('nahw.classify.1.0'), findsOneWidget);
      expect(_k('nahw.classify.1.1'), findsOneWidget);
      expect(find.textContaining('1 of 2 right'), findsOneWidget, reason: 'a part of a sort is told as a part');
      expect(find.textContaining(_why), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('a test round (nothing is told until the end)', () {
    for (final e in [_choose, _fill, _ending]) {
      testWidgets('${e.kind}: Next waits for an answer, and no verdict or explanation ever shows', (tester) async {
        final s = await _open(tester, e, reveal: false);
        expect(_k('nahw.check'), findsNothing);
        expect(find.text('The answers show once you finish the test.'), findsOneWidget);
        await _tap(tester, _k('nahw.next'));
        expect(s.nexts, 0);
        await _tap(tester, switch (e.kind) { 'choose' => _k('learn.option.0'), 'fill' => _k('nahw.fill.1.1'), _ => _k('nahw.case.1.1') });
        _expectNothingTold();
        await _tap(tester, _k('nahw.next'));
        expect(s.nexts, 1);
        _expectNothingTold();
        await tester.pumpWidget(const SizedBox());
      });
    }
  });

  group('a kind the app does not know', () {
    testWidgets('draws nothing, cannot be checked, never throws', (tester) async {
      final e = _ex('order', 'رتّب الكلمات', {'items': ['a', 'b']}, {'order': [1, 0]});
      final s = await _open(tester, e);
      expect(tester.takeException(), isNull);
      await _tap(tester, _k('nahw.check'));
      expect(s.checks, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('an exercise with nothing in it draws calmly, for every kind', (tester) async {
      for (final kind in ['choose', 'fill', 'classify', 'case_ending', 'fix', '']) {
        await tester.pumpWidget(layoutHost(SingleChildScrollView(
          child: NahwExerciseView(exercise: NahwExercise(id: 1, kind: kind, prompt: ''), response: const NahwResponse(), onChanged: (_) {}),
        )));
        await _pumps(tester, 2);
        expect(tester.takeException(), isNull, reason: 'kind "$kind"');
        await tester.pumpWidget(layoutHost(SingleChildScrollView(
          child: NahwExerciseView(
              exercise: NahwExercise(id: 1, kind: kind, prompt: ''), response: const NahwResponse(choice: 4, wrongIndex: 9, items: ['x']), checked: true, onChanged: (_) {}),
        )));
        await _pumps(tester, 2);
        expect(tester.takeException(), isNull, reason: 'kind "$kind", checked, with an answer that fits nothing');
      }
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('for a screen reader', () {
    testWidgets('a word says what it is: picked, then right / not right / the right answer', (tester) async {
      final handle = tester.ensureSemantics();
      final s = await _open(tester, _wordPick);
      expect(find.bySemanticsLabel('الطَّالِبُ'), findsOneWidget);
      await _tap(tester, _k('nahw.word.1.2'));
      expect(find.bySemanticsLabel('المُجْتَهِدُ, selected'), findsOneWidget);
      expect(tester.getSemantics(find.bySemanticsLabel('المُجْتَهِدُ, selected')), containsSemantics(isButton: true, isSelected: true));
      await _tap(tester, _k('nahw.check'));
      expect(s.checked, isTrue);
      expect(find.bySemanticsLabel(RegExp(r'^المُجْتَهِدُ, .*not right$')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^الطَّالِبُ, .*the right answer$')), findsOneWidget);
      handle.dispose();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the verdict is announced when it comes (a live region), in Arabic too', (tester) async {
      AppConfig.lang = 'ar';
      final handle = tester.ensureSemantics();
      await _open(tester, _choose);
      await _tap(tester, _k('learn.option.0'));
      await _tap(tester, _k('nahw.check'));
      final live = find.descendant(
          of: _k('nahw.feedback'), matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.liveRegion == true), matchRoot: true);
      expect(live, findsWidgets);
      expect(find.textContaining('الإجابة الصحيحة: جَلَسَ'), findsOneWidget);
      handle.dispose();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a word of a fix is named by its place; a group of a sort by its name', (tester) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _fix);
      expect(find.bySemanticsLabel('Word 4: الفَصْلُ'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _classify);
      expect(find.bySemanticsLabel(RegExp('Group Noun')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Group Verb')), findsWidgets);
      handle.dispose();
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('sizes', () {
    testWidgets('everything that is tapped is at least 48 dp high on a 320 px phone at large text', (tester) async {
      tester.view.physicalSize = const Size(320, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final cases = <(NahwExercise, NahwResponse, List<String>)>[
        (_choose, const NahwResponse(), ['learn.option.0', 'learn.option.3', 'nahw.check']),
        (_wordPick, const NahwResponse(), ['nahw.word.1.0', 'nahw.word.1.2']),
        (_fill, const NahwResponse(), ['nahw.fill.1.0', 'nahw.fill.1.2']),
        (_ending, const NahwResponse(), ['nahw.case.1.0', 'nahw.case.1.2']),
        (_fix, const NahwResponse(wrongIndex: 3), ['nahw.fix.1.word.0', 'nahw.fix.1.word.3', 'nahw.fix.1.option.0', 'nahw.fix.1.option.2']),
        (_classify, const NahwResponse(items: ['ism', null]), ['nahw.sort.1.word.1', 'nahw.sort.1.placed.0', 'nahw.sort.1.drop.ism']),
      ];
      for (final (e, r, keys) in cases) {
        await tester.pumpWidget(layoutHost(_Round(e, initial: r)));
        await _pumps(tester, 3);
        expect(tester.takeException(), isNull, reason: e.kind);
        for (final k in keys) {
          expect(_k(k), findsOneWidget, reason: k);
          expect(tester.getSize(_k(k)).height, greaterThanOrEqualTo(AppTouch.min), reason: k);
        }
        await tester.pumpWidget(const SizedBox());
      }
    });

    const longSentence = 'ذَهَبَ التَّلَامِيذُ المُجْتَهِدُونَ مَعَ مُعَلِّمِيهِمُ الأَفَاضِلِ إِلَى المَكْتَبَةِ العَامَّةِ الكَبِيرَةِ فِي وَسَطِ المَدِينَةِ القَدِيمَةِ صَبَاحَ يَوْمِ الخَمِيسِ';
    final longWords = longSentence.split(' ');
    final long = <NahwExercise>[
      _ex('choose', 'ما إعراب الكلمة التي بين القوسين؟\n${longSentence.replaceFirst('المَكْتَبَةِ', '«المَكْتَبَةِ»')}',
          {'options': ['اسمٌ مجرورٌ بحرف الجر «إِلَى» وعلامةُ جرِّه الكسرةُ الظاهرةُ على آخره', 'فاعلٌ مرفوعٌ وعلامةُ رفعِه الضمةُ الظاهرةُ', 'مفعولٌ به منصوبٌ']}, {'index': 0}),
      _ex('choose', 'أين الفاعل في الجملة: $longSentence؟', {'options': longWords}, {'index': 1}),
      _ex('fill', 'أكمل الجملة بالكلمة المناسبة مع ضبط آخرها', {'text': longSentence.replaceFirst('المَكْتَبَةِ', '___'), 'options': ['المَكْتَبَةِ', 'المَكْتَبَةُ', 'المَكْتَبَةَ']}, {'text': 'المَكْتَبَةِ'}),
      _ex('case_ending', 'اضبط آخر الكلمة المحددة.', {'sentence': longSentence, 'word': 'المكتبة', 'options': ['المَكْتَبَةِ', 'المَكْتَبَةُ', 'المَكْتَبَةَ']}, {'index': 0}),
      _ex('fix', 'في الجملة خطأ واحد: حدّده ثم صحّحه.', {'sentence': longSentence, 'words': longWords, 'options': ['المَكْتَبَةِ', 'المَكْتَبَةُ', 'المَكْتَبَةَ']}, {'wrong_index': 7, 'correct': 'المَكْتَبَةِ'}),
      _ex('classify', 'صنّف الكلمات الآتية', {
        'categories': [
          {'key': 'a', 'label_ar': 'اسم مرفوع بالضمة الظاهرة', 'label_en': 'A noun in the nominative with a visible damma'},
          {'key': 'b', 'label_ar': 'اسم مجرور بالكسرة الظاهرة', 'label_en': 'A noun in the genitive with a visible kasra'},
          {'key': 'c', 'label_ar': 'فعل ماض مبني على الفتح', 'label_en': 'A past verb built on fatha'},
        ],
        'items': [for (final w in longWords.take(9)) {'text': w}],
      }, {
        'items': ['c', 'a', 'a', 'b', 'b', 'b', 'b', 'b', 'b'],
      }),
    ];

    for (final e in long) {
      testWidgets('a long, fully vowelled ${e.kind} fits a phone and a desktop, in both languages, before and after the check', (tester) async {
        final r = nahwWorkedResponse(e);
        final wrong = switch (e.kind) {
          'classify' => NahwResponse(items: [for (final _ in e.items) 'a']),
          'fix' => const NahwResponse(wrongIndex: 2, choice: 1),
          _ => const NahwResponse(choice: 2),
        };
        await expectNoLayoutErrors(tester, () => NahwRoundView(exercise: e, index: 0, total: 3, response: const NahwResponse(), onChanged: (_) {}));
        await expectNoLayoutErrors(tester, () => NahwRoundView(exercise: e, index: 0, total: 3, response: wrong, onChanged: (_) {}));
        await expectNoLayoutErrors(tester, () => NahwRoundView(exercise: e, index: 1, total: 3, score: 1, response: r, checked: true, onChanged: (_) {}));
        await expectNoLayoutErrors(tester, () => NahwRoundView(exercise: e, index: 2, total: 3, score: 1, response: wrong, checked: true, onChanged: (_) {}));
        await expectNoLayoutErrors(
            tester, () => NahwRoundView(exercise: e, index: 2, total: 3, score: null, reveal: false, response: wrong, onChanged: (_) {}, onSkip: () {}, onBack: () {}));
      });
    }

    testWidgets('fix in rewrite mode with a long sentence fits', (tester) async {
      final e = long[4];
      await expectNoLayoutErrors(
          tester, () => NahwRoundView(exercise: e, index: 0, total: 3, response: NahwResponse(sentence: '$longSentence '), onChanged: (_) {}));
    });

    testWidgets('Arabic is never cut: the vowelled text has room for its marks and no ellipsis', (tester) async {
      AppConfig.lang = 'ar';
      await _open(tester, long[4], initial: const NahwResponse(wrongIndex: 7));
      final texts = tester.widgetList<Text>(find.descendant(of: find.byType(NahwExerciseView), matching: find.byType(Text)));
      // the lesson's own Arabic: the words of the sentence and the corrections offered
      final own = {...longWords, ...long[4].options};
      final vowelled = [for (final t in texts) if (own.contains(t.data)) t];
      expect(vowelled.length, greaterThanOrEqualTo(longWords.length));
      for (final t in vowelled) {
        expect(t.maxLines, isNull, reason: '"${t.data}" may wrap, never be cut');
        expect(t.overflow, anyOf(isNull, TextOverflow.clip, TextOverflow.visible), reason: '"${t.data}"');
        expect((t.style?.height ?? 0) >= 1.5, isTrue, reason: 'a shadda with its haraka above and a kasra below need the line height ("${t.data}")');
      }
      // every word of the sentence is there exactly as the lesson wrote it
      for (final (i, w) in longWords.indexed) {
        expect(find.descendant(of: _k('nahw.fix.1.word.$i'), matching: find.text(w)), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
    });
  });
}
