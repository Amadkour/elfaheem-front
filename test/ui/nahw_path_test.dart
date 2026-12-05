// V5 G8: the Nahw lesson as a path (explanation → examples → practice → test). The models read the stages and the
// two new kinds and grade them like the server (nahw_grade.py), the page keeps a locked stage locked and says why,
// "Got it" finishes the examples, a stage is sent as `answers: [{exercise_id, …}]`, every wrong answer shows the right
// one and its explanation, and every new widget lays out on a phone and a desktop in both languages.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/local_db.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/core/offline/sync/sync_status.dart';
import 'package:flutter_education_app/features/nahw/nahw_api.dart';
import 'package:flutter_education_app/features/nahw/nahw_exercise_view.dart';
import 'package:flutter_education_app/features/nahw/nahw_harakat.dart';
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/nahw/nahw_path_views.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _fatha = String.fromCharCode(0x064E), _damma = String.fromCharCode(0x064F), _kasra = String.fromCharCode(0x0650);
final _shadda = String.fromCharCode(0x0651);

List<Map<String, dynamic>> _stages(int reached) => [
      {'stage': 1, 'key': 'example', 'count': 1, 'skipped': false, 'locked': false, 'passed': reached >= 1, 'stars': reached >= 1 ? 3 : 0},
      {'stage': 2, 'key': 'practice', 'count': 2, 'skipped': false, 'locked': reached < 1, 'passed': reached >= 2, 'stars': reached >= 2 ? 2 : 0},
      {'stage': 3, 'key': 'test', 'count': 1, 'skipped': false, 'locked': reached < 2, 'passed': reached >= 3, 'stars': 0},
    ];

Map<String, dynamic> _lessonJson(int reached) => {
      'id': 9,
      'level_id': 1,
      'title_ar': 'الفاعل',
      'title_en': 'The subject of a verb',
      'body_ar': 'الفاعل اسم مرفوع يدل على من قام بالفعل.\nمثل: نجح الطالبُ.',
      'stage_reached': reached,
      'stages': _stages(reached),
      'exercises': [
        {
          'id': 11,
          'kind': 'choose',
          'stage': 'example',
          'prompt': 'ما الفاعل في: نجح الطالب؟',
          'data': {'prompt_en': 'Which word is the subject?', 'options': ['نجح', 'الطالب']},
          'answer': {'index': 1},
          'explanation': 'الطالب هو من قام بالنجاح، فهو الفاعل.',
        },
        {
          'id': 12,
          'kind': 'case_ending',
          'stage': 'practice',
          'prompt': 'اضبط آخر كلمة الطالب',
          'data': {
            'prompt_en': 'Mark the ending of the word',
            'sentence': 'نجح الطالب في الامتحان',
            'word': 'الطالب',
            'options': ['الطالب$_damma', 'الطالب$_fatha', 'الطالب$_kasra'],
          },
          'answer': {'index': 0},
          'explanation': 'الطالب فاعل مرفوع وعلامة رفعه الضمة.',
        },
        {
          'id': 13,
          'kind': 'fix',
          'stage': 'practice',
          'prompt': 'صحّح الخطأ في الجملة',
          'data': {
            'prompt_en': 'Fix the mistake',
            'sentence': 'ذهب الطالب$_fatha إلى المدرسة',
            'words': ['ذهب', 'الطالب$_fatha', 'إلى', 'المدرسة'],
          },
          'answer': {'wrong_index': 1, 'correct': 'الطالب$_damma'},
          'explanation': 'الطالب فاعل، والفاعل مرفوع.',
        },
        {
          'id': 14,
          'kind': 'choose',
          'stage': 'test',
          'prompt': 'الفاعل دائماً…',
          'data': {'prompt_en': 'The subject is always…', 'options': ['مرفوع', 'منصوب']},
          'answer': {'index': 0},
          'explanation': 'الفاعل مرفوع دائماً.',
        },
        {'id': 15, 'kind': 'order', 'stage': 'practice', 'prompt': 'رتّب', 'data': {}, 'answer': {}, 'explanation': 'x'},
      ],
    };

final _classify = NahwExercise.from({
  'id': 21,
  'kind': 'classify',
  'stage': 'practice',
  'prompt': 'صنّف الكلمات',
  'data': {
    'prompt_en': 'Sort the words',
    'categories': [
      {'key': 'ism', 'label_ar': 'اسم', 'label_en': 'Noun'},
      {'key': 'fil', 'label_ar': 'فعل', 'label_en': 'Verb'},
    ],
    'items': [
      {'text': 'كتاب'},
      {'text': 'ذهبَ'},
    ],
  },
  'answer': {'items': ['ism', 'fil']},
  'explanation': 'كتاب اسم، وذهب فعل.',
});

class _FakeNahw extends NahwApi {
  _FakeNahw(this.json);

  final Map<String, dynamic> json;
  int exampleCalls = 0;

  /// The examples call gets no answer (offline).
  bool offline = false;
  final submits = <Map<String, dynamic>>[];
  Map<String, dynamic>? answer;

  @override
  Future<NahwLesson> lesson(int id) async => NahwLesson.from(json);

  @override
  Future<NahwStageAnswer> exampleDone(int lessonId) async {
    exampleCalls++;
    if (offline) throw const ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network);
    return NahwStageAnswer.from({'stage_reached': 1, 'stages': _stages(1)});
  }

  @override
  Future<NahwStageAnswer> submitStage(int lessonId,
      {required String clientId, required String stage, required List<Map<String, dynamic>> answers, int? score, int? maxScore}) async {
    submits.add({'stage': stage, 'answers': answers});
    return NahwStageAnswer.from(answer ?? const {});
  }
}

Future<void> _pumps(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _pumps(tester);
}

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    Outbox.instance = Outbox(available: () => false);
  });

  group('models', () {
    test('stages, stage exercises and the older payload without stages', () {
      final l = NahwLesson.from(_lessonJson(1));
      expect(l.stageReached, 1);
      expect(l.exercises.map((e) => e.kind), ['choose', 'case_ending', 'fix', 'choose'], reason: 'order is skipped');
      expect(l.stageExercises('practice').map((e) => e.id), [12, 13]);
      expect(l.stage('test')!.locked, isTrue);
      expect(l.nextStage!.key, 'practice');

      final old = NahwLesson.from({
        'id': 1,
        'exercises': [
          {'id': 1, 'kind': 'choose', 'prompt': 'x', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
        ],
      });
      expect(old.exercises.single.stage, 'practice');
      expect([for (final s in old.stages) s.skipped], [true, false, true]);
      expect(old.stageReached, 1, reason: 'the empty example stage counts as passed');
      expect(old.stage('practice')!.locked, isFalse);
      expect(old.visibleStages.single.key, 'practice');
    });

    test('Arabic compared like the server: mark order, tatweel, harakat only when the stored answer has them', () {
      expect(nahwNorm('ب$_shadda$_fatha'), nahwNorm('ب$_fatha$_shadda'));
      expect(nahwNorm('كـتـاب  جديد'), 'كتاب جديد');
      expect(nahwSameText('الطالب', 'الطالب$_damma'), isFalse);
      expect(nahwSameText('الطالب$_damma', 'الطالب$_damma'), isTrue);
      expect(nahwSameText('الطالب$_fatha', 'الطالب'), isTrue, reason: 'no harakat stored: compared without them');
    });

    test('case_ending and fix: graded and sent in the server shape', () {
      final l = NahwLesson.from(_lessonJson(1));
      final ce = l.exercises.firstWhere((e) => e.kind == 'case_ending');
      expect(nahwGrade(ce, const NahwResponse(choice: 0)).correct, isTrue);
      expect(nahwGrade(ce, const NahwResponse(choice: 1)).correct, isFalse);
      expect(nahwGrade(ce, NahwResponse(text: 'الطالب$_damma')).correct, isTrue);
      expect(nahwGrade(ce, const NahwResponse(text: 'الطالب')).correct, isFalse, reason: 'the ending is the point');
      expect(const NahwResponse(choice: 2).toAnswer(ce), {'exercise_id': 12, 'index': 2});

      final fx = l.exercises.firstWhere((e) => e.kind == 'fix');
      final byWord = NahwResponse(wrongIndex: 1, text: 'الطالب$_damma');
      expect(nahwGrade(fx, byWord).correct, isTrue);
      expect(byWord.toAnswer(fx), {'exercise_id': 13, 'wrong_index': 1, 'correct': 'الطالب$_damma'});
      expect(nahwGrade(fx, const NahwResponse(wrongIndex: 0, text: 'ذهبَ')).correct, isFalse);
      final rebuilt = NahwResponse(sentence: 'ذهب الطالب$_damma إلى المدرسة');
      expect(nahwGrade(fx, rebuilt).correct, isTrue);
      expect(rebuilt.toAnswer(fx), {'exercise_id': 13, 'sentence': 'ذهب الطالب$_damma إلى المدرسة'});
      expect(nahwAnswerText(fx), 'ذهب الطالب$_damma إلى المدرسة');

      final results = nahwLocalResults(l.stageExercises('practice'), {12: const NahwResponse(choice: 1), 13: byWord});
      expect([for (final r in results) r.correct], [false, true]);
      expect(results.first.explanation, contains('الضمة'));
    });

    test('the harakat row puts a mark at the cursor', () {
      final v = nahwInsertMark(const TextEditingValue(text: 'كتب', selection: TextSelection.collapsed(offset: 1)), 0x064E);
      expect(v.text, 'ك' + _fatha + 'تب');
      expect(v.selection.baseOffset, 2);
      final end = nahwInsertMark(const TextEditingValue(text: 'كتب'), 0x064F);
      expect(end.text, 'كتب$_damma');
    });
  });

  group('V5 fix round (nahw)', () {
    test('the result lines carry no arrow: a colon for a sort, words for a fix', () {
      final l = NahwLesson.from(_lessonJson(1));
      final fx = l.exercises.firstWhere((e) => e.kind == 'fix');
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        final sorted = nahwGivenText(_classify, const NahwResponse(items: ['ism', 'fil']));
        final fixed = nahwGivenText(fx, NahwResponse(wrongIndex: 1, text: 'الطالب$_damma'));
        for (final s in [sorted, fixed, nahwAnswerText(_classify)]) {
          expect(s, isNot(contains('←')), reason: '$lang: $s');
          expect(s, isNot(contains('→')), reason: '$lang: $s');
        }
        expect(sorted, contains(':'));
        expect(fixed, contains('الطالب$_damma'));
      }
      AppConfig.lang = 'en';
      expect(nahwFixGivenText('a', 'b'), 'a, corrected to: b');
    });

    test('with no outbox the examples are told by the page', () async {
      expect(await nahwQueueExampleDone(9), EnqueueResult.postDirectly);
    });

    testWidgets('"Got it" offline queues example/done in the outbox, ahead of any attempt', (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      final db = MemoryLocalDb();
      Outbox.instance = Outbox(open: () async => db, userId: () async => 7, available: () => true, status: SyncStatus());
      final api = _FakeNahw(_lessonJson(0))..offline = true;
      await tester.pumpWidget(layoutHost(NahwLessonPage(lessonId: 9, api: api), scaffold: false));
      await _pumps(tester);
      await _tap(tester, find.byKey(const ValueKey('nahw.start')));
      await _tap(tester, find.byKey(const ValueKey('nahw.example.done')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await _pumps(tester);
      expect(api.exampleCalls, 1);
      final rows = await tester.runAsync(db.outboxRows);
      expect(rows!.single.kind, SyncKinds.nahwExampleDone);
      expect(jsonDecode(rows.single.payload), {'lesson_id': 9});
      expect(find.byKey(const ValueKey('nahw.case.12.0')), findsOneWidget, reason: 'the practice opens on the device');
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('a locked stage stays locked and says why', (tester) async {
    final api = _FakeNahw(_lessonJson(0));
    await tester.pumpWidget(layoutHost(NahwLessonPage(lessonId: 9, api: api), scaffold: false));
    await _pumps(tester);
    expect(find.byKey(const ValueKey('nahw.start')), findsOneWidget, reason: 'a new lesson opens on its explanation');
    await _tap(tester, find.byKey(const ValueKey('nahw.step.test')));
    expect(find.text(nahwLockedWhy('test')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('nahw.step.practice')));
    expect(find.text(nahwLockedWhy('practice')), findsOneWidget);
    expect(api.submits, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"Got it" finishes the examples and opens the practice', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final api = _FakeNahw(_lessonJson(0));
    await tester.pumpWidget(layoutHost(NahwLessonPage(lessonId: 9, api: api), scaffold: false));
    await _pumps(tester);
    await _tap(tester, find.byKey(const ValueKey('nahw.start')));
    expect(find.byKey(const ValueKey('nahw.example.11')), findsOneWidget);
    expect(find.text('الطالب هو من قام بالنجاح، فهو الفاعل.'), findsOneWidget, reason: 'an example shows its explanation');
    await _tap(tester, find.byKey(const ValueKey('nahw.example.done')));
    expect(api.exampleCalls, 1);
    expect(find.byKey(const ValueKey('nahw.case.12.0')), findsOneWidget, reason: 'the practice round starts');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('practice: case_ending + fix send the right JSON; every wrong answer shows its explanation', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final api = _FakeNahw(_lessonJson(1))
      ..answer = {
        'stage': 'practice',
        'score': 1,
        'max_score': 2,
        'passed': false,
        'results': [
          {'exercise_id': 12, 'kind': 'case_ending', 'answered': true, 'correct': false, 'expected': {'index': 0, 'text': 'الطالب$_damma'}, 'explanation': 'server: the subject takes damma'},
          {'exercise_id': 13, 'kind': 'fix', 'answered': true, 'correct': true, 'expected': {}, 'explanation': 'server: fixed right'},
        ],
        'stage_reached': 1,
        'stages': _stages(1),
      };
    await tester.pumpWidget(layoutHost(NahwLessonPage(lessonId: 9, api: api), scaffold: false, scale: 1));
    await _pumps(tester);
    // the examples are done: the page opens where the student left off
    await _tap(tester, find.byKey(const ValueKey('nahw.case.12.1')));
    await _tap(tester, find.byKey(const ValueKey('nahw.check')));
    expect(find.textContaining('The right answer: الطالب$_damma'), findsOneWidget);
    expect(find.textContaining('علامة رفعه الضمة'), findsOneWidget);
    await _tap(tester, find.text('Next'));

    await _tap(tester, find.byKey(const ValueKey('nahw.fix.13.word.1')));
    final typed = find.descendant(of: find.byKey(const ValueKey('nahw.fix.13.typed')), matching: find.byType(TextField));
    await tester.enterText(typed, 'الطالب');
    await _pumps(tester, 2);
    await _tap(tester, find.byKey(const ValueKey('nahw.fix.13.haraka.64f')));
    expect(tester.widget<TextField>(typed).controller!.text, 'الطالب$_damma', reason: 'the harakat button wrote the damma');
    await _tap(tester, find.byKey(const ValueKey('nahw.check')));
    await _tap(tester, find.text('See the result'));

    expect(api.submits.single, {
      'stage': 'practice',
      'answers': [
        {'exercise_id': 12, 'index': 1},
        {'exercise_id': 13, 'wrong_index': 1, 'correct': 'الطالب$_damma'},
      ],
    });
    // the v7 result card (Stu2Nahw step=result): the percent in the ring
    expect(find.text('50%'), findsOneWidget);
    expect(find.byKey(const ValueKey('nahw.result.12.why')), findsOneWidget, reason: 'a wrong answer is open');
    expect(find.text('server: the subject takes damma'), findsOneWidget, reason: "the server's explanation wins");
    expect(find.byKey(const ValueKey('nahw.result.12.expected')), findsOneWidget);
    expect(find.byKey(const ValueKey('nahw.result.13.why')), findsNothing, reason: 'a right answer is folded');
    await _tap(tester, find.byKey(const ValueKey('nahw.result.13.toggle')));
    expect(find.text('server: fixed right'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('classify: a word tapped, then its group tapped, is sorted (the no-drag way)', (tester) async {
    var r = const NahwResponse();
    await tester.pumpWidget(layoutHost(StatefulBuilder(
      builder: (context, set) => SingleChildScrollView(
        child: NahwExerciseView(exercise: _classify, response: r, onChanged: (v) => set(() => r = v)),
      ),
    )));
    await _pumps(tester, 2);
    await _tap(tester, find.byKey(const ValueKey('nahw.sort.21.word.1')));
    await _tap(tester, find.byKey(const ValueKey('nahw.sort.21.drop.fil')));
    expect(r.items, [null, 'fil']);
    await _tap(tester, find.byKey(const ValueKey('nahw.sort.21.word.0')));
    await _tap(tester, find.byKey(const ValueKey('nahw.sort.21.drop.ism')));
    expect(r.toAnswer(_classify), {'exercise_id': 21, 'items': ['ism', 'fil']});
    await _tap(tester, find.byKey(const ValueKey('nahw.sort.21.placed.0')));
    expect(r.items, [null, 'fil'], reason: 'a sorted word tapped goes back');
    await tester.pumpWidget(const SizedBox());
  });

  group('no layout errors', () {
    final l1 = NahwLesson.from(_lessonJson(1));
    final ce = l1.exercises.firstWhere((e) => e.kind == 'case_ending');
    final fx = l1.exercises.firstWhere((e) => e.kind == 'fix');

    testWidgets('the path strip', (tester) async {
      for (final reached in [0, 1, 2, 3]) {
        final l = NahwLesson.from(_lessonJson(reached));
        await expectNoLayoutErrors(tester, () => Padding(padding: const EdgeInsets.all(16), child: NahwStagePath(lesson: l, current: 'practice', onOpen: (_) {})));
      }
    });

    testWidgets('examples, locked, round views', (tester) async {
      await expectNoLayoutErrors(tester, () => NahwExamplesView(exercises: [...l1.stageExercises('example'), ce, fx], onDone: () {}));
      await expectNoLayoutErrors(tester, () => NahwExamplesView(exercises: [ce], busy: true, error: 'Could not reach the server', passed: true));
      await expectNoLayoutErrors(tester, () => NahwLockedView(stage: 'test', goLabel: 'Open Practice', onGo: () {}));
      for (final checked in [false, true]) {
        await expectNoLayoutErrors(tester,
            () => NahwRoundView(exercise: ce, index: 0, total: 2, score: 0, label: 'Practice', response: const NahwResponse(choice: 1), checked: checked, onChanged: (_) {}));
        await expectNoLayoutErrors(tester,
            () => NahwRoundView(exercise: fx, index: 1, total: 2, response: const NahwResponse(wrongIndex: 1, text: 'الطالب'), checked: checked, onChanged: (_) {}));
      }
      await expectNoLayoutErrors(tester,
          () => NahwRoundView(exercise: ce, index: 0, total: 1, score: null, reveal: false, response: const NahwResponse(), onChanged: (_) {}));
      await expectNoLayoutErrors(tester,
          () => NahwRoundView(exercise: _classify, index: 0, total: 1, response: const NahwResponse(items: ['ism']), onChanged: (_) {}));
      // the fix view in rebuild mode
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(child: NahwFixView(exercise: fx, response: const NahwResponse(), onChanged: (_) {})),
        act: (t) async {
          await t.ensureVisible(find.byKey(const ValueKey('nahw.fix.13.mode')));
          await t.tap(find.byKey(const ValueKey('nahw.fix.13.mode')));
        },
      );
    });

    testWidgets('the result list and the harakat field', (tester) async {
      final ex = l1.stageExercises('practice');
      final responses = {12: const NahwResponse(choice: 2), 13: const NahwResponse(wrongIndex: 0, text: 'ذهبَ')};
      await expectNoLayoutErrors(
        tester,
        () => NahwStageResultView(
          stage: 'practice',
          score: 0,
          max: 2,
          exercises: ex,
          results: nahwLocalResults(ex, responses),
          responses: responses,
          onReplay: () {},
          onDone: () {},
          note: 'Kept on this device',
        ),
      );
      await expectNoLayoutErrors(
        tester,
        () => NahwStageResultView(
          stage: 'practice',
          score: 2,
          max: 2,
          stars: 3,
          exercises: ex,
          results: nahwLocalResults(ex, {12: const NahwResponse(choice: 0), 13: NahwResponse(wrongIndex: 1, text: 'الطالب$_damma')}),
          responses: const {},
          saving: true,
          onNext: () {},
          nextLabel: 'On to the test',
          onReplay: () {},
        ),
      );
      final c = TextEditingController();
      addTearDown(c.dispose);
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: NahwHarakatField(controller: c, label: 'The word')));
    });

    testWidgets('the whole page on each step', (tester) async {
      for (final step in ['explain', 'example', 'practice', 'test']) {
        await expectNoLayoutErrors(
          tester,
          () => NahwLessonPage(lessonId: 9, api: _FakeNahw(_lessonJson(2)), initialStage: step),
          scaffold: false,
        );
      }
    });
  });
}
