// The grammar models against what a server can really send (nahw_models.dart, nahw_api.dart): a payload with missing
// fields, nulls, wrong types or an exercise the app cannot draw never throws and never reaches the student broken; the
// device grades exactly like the server (nahw_grade.py): with the tashkeel when the stored answer carries it, without
// it otherwise; and what is sent back is the server's shape for every kind.
import 'dart:async';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/nahw/nahw_api.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_test/flutter_test.dart';

String _c(int code) => String.fromCharCode(code);

final _fatha = _c(0x064E), _damma = _c(0x064F), _kasra = _c(0x0650), _shadda = _c(0x0651), _tatweel = _c(0x0640);

NahwExercise _ex(String kind, Map<String, dynamic> data, Map<String, dynamic> answer, {int id = 1, String stage = 'practice'}) =>
    NahwExercise.from({'id': id, 'kind': kind, 'stage': stage, 'prompt': 'س', 'data': data, 'answer': answer, 'explanation': 'لأن'});

final _choose = _ex('choose', {'options': ['قلم', 'جلسَ', 'إلى']}, {'index': 1});
final _fill = _ex('fill', {'text': 'ذهب ___ إلى المدرسة', 'options': ['الطالبُ', 'الطالبَ']}, {'text': 'الطالبُ'});
final _fillPlain = _ex('fill', {'text': 'اسم وفعل و___', 'options': ['حرف', 'جملة']}, {'text': 'حرف'});
final _classify = _ex('classify', {
  'categories': [
    {'key': 'ism', 'label_ar': 'اسم', 'label_en': 'Noun'},
    {'key': 'fil', 'label_ar': 'فعل', 'label_en': 'Verb'},
  ],
  'items': [
    {'text': 'كتاب'},
    'ذهبَ',
    {'text': 'بيت'},
  ],
}, {
  'items': ['ism', 'fil', 'ism'],
});
final _ending = _ex('case_ending', {
  'sentence': 'نجح الطالب في الامتحان',
  'word': 'الطالب',
  'options': ['الطالب$_damma', 'الطالب$_fatha', 'الطالب$_kasra'],
}, {
  'index': 0,
});
final _fix = _ex('fix', {
  'words': ['ذهب', 'الطالب$_fatha', 'إلى', 'المدرسة'],
}, {
  'wrong_index': 1,
  'correct': 'الطالب$_damma',
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => AppConfig.lang = 'en');

  group('payloads that are not what the app expects', () {
    test('levels: null, a list, a string, junk inside: an empty list or safe defaults, never a throw', () {
      for (final v in [null, 'x', 7, const [], const {}, {'levels': null}, {'levels': 'x'}, {'levels': 5}, {'levels': [1, 'a', null]}]) {
        expect(NahwLevel.listFrom(v), isEmpty, reason: '$v');
      }
      final l = NahwLevel.listFrom({
        'levels': [
          <String, dynamic>{},
          {'id': '12', 'key': null, 'title_ar': null, 'stage_id': '3', 'grade_id': null, 'total': 'x', 'completed': null, 'lessons': 'none'},
        ],
      });
      expect(l.length, 2);
      expect((l[0].id, l[0].key, l[0].titleAr, l[0].total, l[0].completed), (0, '', '', 0, 0));
      expect(l[0].lessons, isEmpty);
      expect(l[0].stageId, isNull);
      expect(l[0].fraction, 0);
      expect((l[1].id, l[1].stageId, l[1].gradeId, l[1].total), (12, 3, null, 0), reason: 'a number sent as text is read');
    });

    test('a level counts its own lessons when the server sends no totals, and its bar never leaves 0..1', () {
      final l = NahwLevel.from({
        'id': 1,
        'lessons': [
          {'id': 1, 'progress': {'completed': true}},
          {'id': 2, 'progress': {'completed': false}},
          {'id': 3, 'progress': null},
          {'id': 4, 'progress': 'done'},
        ],
      });
      expect((l.total, l.completed), (4, 1));
      expect(l.fraction, 0.25);
      expect(NahwLevel.from({'total': 3, 'completed': 9}).fraction, 1);
      expect(NahwLevel.from({'total': 3, 'completed': -2}).fraction, 0);
      expect(NahwLevel.from({'total': 0, 'completed': 4}).fraction, 0);
    });

    test('progress: not a map is "no progress"; the percent stays inside 0..100', () {
      for (final v in [null, 'x', 4, const []]) {
        expect(NahwProgress.from(v), isNull, reason: '$v');
      }
      expect(NahwProgress.from(const <String, dynamic>{})!.percent, 0);
      expect(NahwProgress.from({'best_score': 6, 'max_score': 8})!.percent, 75);
      expect(NahwProgress.from({'best_score': 12, 'max_score': 8})!.percent, 100);
      expect(NahwProgress.from({'best_score': 3, 'max_score': 0})!.percent, 0);
      expect(NahwProgress.from({'best_score': -3, 'max_score': 8})!.percent, 0);
      expect(NahwProgress.from({'completed': 'yes'})!.completed, isFalse, reason: 'only a real true completes a lesson');
      expect(NahwProgress.from({'stage_reached': 2})!.stageReached, isNull);
    });

    test('a lesson: null, text, a list, or fields of the wrong type', () {
      for (final v in [null, 'x', 3, const [], const {}]) {
        final l = NahwLesson.from(v);
        expect((l.id, l.titleAr, l.bodyAr, l.stageReached), (0, '', '', 0), reason: '$v');
        expect(l.exercises, isEmpty, reason: '$v');
        expect(l.stages.length, 3, reason: 'the path always has its three stages');
        expect(l.nextStage, isNotNull);
        expect(l.maxScore, 0);
      }
      final l = NahwLesson.from({
        'id': '9', 'level_id': null, 'title_ar': 5, 'body_ar': null, 'exercises': 'none', 'progress': 'x', 'stage_reached': '2', 'stages': 'x', //
        'examples': 'x', 'mistakes': 7,
      });
      expect((l.id, l.levelId, l.titleAr, l.bodyAr), (9, 0, '5', ''));
      expect(l.exercises, isEmpty);
      expect(l.progress, isNull);
      expect(l.stageReached, 0, reason: 'a stage count that is not a number is not trusted');
    });

    test('exercises the app cannot draw or could never be answered right are dropped, the rest stay in order', () {
      final l = NahwLesson.from({
        'id': 1,
        'exercises': [
          null,
          'x',
          7,
          <String, dynamic>{},
          {'id': 1, 'kind': null},
          {'id': 2, 'kind': 'order', 'data': <String, dynamic>{}, 'answer': <String, dynamic>{}},
          {'id': 3, 'kind': 'match', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
          {'id': 4, 'kind': 'choose', 'data': 'x', 'answer': {'index': 0}},
          {'id': 5, 'kind': 'choose', 'data': {'options': <String>[]}, 'answer': {'index': 0}},
          {'id': 6, 'kind': 'choose', 'data': {'options': ['a', 'b']}, 'answer': 'b'},
          {'id': 7, 'kind': 'choose', 'data': {'options': ['a', 'b']}, 'answer': {'index': 'b'}},
          {'id': 8, 'kind': 'choose', 'data': {'options': ['a', 'b']}, 'answer': {'index': 5}},
          {'id': 9, 'kind': 'choose', 'data': {'options': ['a', 'b']}, 'answer': {'index': -1}},
          {'id': 10, 'kind': 'fill', 'data': {'text': 'a ___', 'options': ['x']}, 'answer': {'text': ''}},
          {'id': 11, 'kind': 'fill', 'data': {'text': 'a ___', 'options': null}, 'answer': {'text': 'x'}},
          {'id': 12, 'kind': 'classify', 'data': {'items': ['a', 'b'], 'categories': [{'key': 'k'}]}, 'answer': {'items': ['k']}},
          {'id': 13, 'kind': 'classify', 'data': {'items': <String>[], 'categories': [{'key': 'k'}]}, 'answer': {'items': <String>[]}},
          {'id': 14, 'kind': 'classify', 'data': {'items': ['a'], 'categories': 'x'}, 'answer': {'items': ['k']}},
          {'id': 15, 'kind': 'case_ending', 'data': {'sentence': 'a b', 'options': ['b']}, 'answer': {'index': 0}},
          {'id': 16, 'kind': 'case_ending', 'data': {'sentence': 'a b', 'options': ['b', 'c']}, 'answer': {'index': 2}},
          {'id': 17, 'kind': 'case_ending', 'data': {'sentence': 'a b', 'options': ['b', 'c']}, 'answer': <String, dynamic>{}},
          {'id': 18, 'kind': 'fix', 'data': {'words': ['a']}, 'answer': {'wrong_index': 0, 'correct': 'b'}},
          {'id': 19, 'kind': 'fix', 'data': {'words': ['a', 'b']}, 'answer': {'wrong_index': 2, 'correct': 'c'}},
          {'id': 20, 'kind': 'fix', 'data': {'words': ['a', 'b']}, 'answer': {'wrong_index': 1, 'correct': '  '}},
          {'id': 21, 'kind': 'fix', 'data': {'words': 'a b'}, 'answer': {'wrong_index': 0, 'correct': 'c'}},
          // the good ones
          {'id': 30, 'kind': 'choose', 'data': {'options': ['a', 'b']}, 'answer': {'index': 1}},
          {'id': 31, 'kind': 'fix', 'data': {'words': ['a', 'b']}, 'answer': {'wrong_index': '1', 'correct': 'c'}},
        ],
      });
      expect([for (final e in l.exercises) e.id], [30, 31]);
      expect(l.maxScore, 2);
    });

    test('an exercise with half its fields still reads: no prompt, no explanation, a stage the app does not know', () {
      final e = NahwExercise.from({'id': null, 'kind': 'choose', 'data': {'options': [1, 2, null]}, 'answer': {'index': 1.0}, 'stage': 'boss'});
      expect((e.id, e.prompt, e.promptEn, e.explanation, e.stage), (0, '', '', '', 'practice'));
      expect(e.options, ['1', '2', 'null']);
      expect(e.supported, isTrue);
      expect(NahwExercise.from(const <String, dynamic>{}).supported, isFalse);
      expect(NahwExercise.from({'kind': 7, 'stage': 3}).kind, '7');
    });

    test('classify items come as text or as {text}; a category without labels keeps its key', () {
      expect(_classify.items, ['كتاب', 'ذهبَ', 'بيت']);
      expect(_classify.maxScore, 3);
      final e = _ex('classify', {'items': [{'text': null}, {'t': 1}, 4], 'categories': [{'key': 'k'}, 'x', null]}, {'items': ['k', 'k', 'k']});
      expect(e.items, ['', '', '4']);
      expect([for (final c in e.categories) (c.key, c.labelAr, c.labelEn)], [('k', '', '')]);
    });

    test('the sentence of a fix is its words when the server sends none; the fixed sentence replaces only the wrong word', () {
      expect(_fix.sentence, 'ذهب الطالب$_fatha إلى المدرسة');
      expect(_fix.fixedSentence, 'ذهب الطالب$_damma إلى المدرسة');
      final stored = _ex('fix', {'words': ['a', 'b']}, {'wrong_index': 0, 'correct': 'c', 'sentence': '  c  b '});
      expect(stored.fixedSentence, 'c  b');
    });

    test('a stage answer from the server: junk is "nothing told"', () {
      for (final v in [null, 'x', const [], const <String, dynamic>{}]) {
        final a = NahwStageAnswer.from(v);
        expect((a.progress, a.duplicate, a.stage, a.score, a.maxScore, a.passed, a.stageReached, a.next, a.badge, a.points),
            (null, false, null, null, null, null, null, null, null, 0),
            reason: '$v');
        expect(a.results, isEmpty, reason: '$v');
        expect(a.stages, isEmpty, reason: '$v');
      }
      final a = NahwStageAnswer.from({
        'score': '3', 'max_score': 4.0, 'passed': 'true', 'stage': 2, 'results': 'x', 'stages': [{'key': 'boss'}, 'x'], 'stage_reached': 2, //
        'next_lesson': {'id': 'x', 'name': 'n'}, 'points_awarded': null, 'badge': 'x', 'duplicate': 1,
      });
      expect((a.score, a.maxScore, a.passed, a.stage, a.stageReached, a.next, a.points, a.duplicate), (null, 4, null, null, 2, null, 0, false));
      expect(a.stages, isEmpty, reason: 'a stage the app does not know is not a stage');
      expect(NahwStageAnswer.from({'next_lesson': {'id': 8, 'name': 'الفاعل', 'name_en': 'The doer'}}).next, (id: 8, name: 'The doer'));
    });

    test('results: a verdict that is not true / false is "not graded", never wrong', () {
      final r = NahwResult.listFrom([
        {'exercise_id': 1, 'correct': true},
        {'exercise_id': 2, 'correct': false, 'answered': false},
        {'exercise_id': 3, 'correct': null},
        {'exercise_id': '4', 'correct': 'yes'},
        'x',
        null,
      ]);
      expect([for (final x in r) (x.exerciseId, x.correct, x.graded, x.answered)],
          [(1, true, true, true), (2, false, true, false), (3, false, false, true), (4, false, false, true)]);
      expect(NahwResult.listFrom('x'), isEmpty);
      expect(NahwResult.listFrom(null), isEmpty);
    });
  });

  group('the path of a lesson', () {
    NahwLesson lesson(int reached, {List<String> stages = const ['example', 'practice', 'practice', 'test']}) => NahwLesson.from({
          'id': 1,
          'stage_reached': reached,
          'exercises': [
            for (final (i, s) in stages.indexed)
              {'id': i + 1, 'kind': 'choose', 'stage': s, 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
          ],
        });

    test('a stage opens only when the one before it is finished', () {
      for (var reached = 0; reached <= 3; reached++) {
        final l = lesson(reached);
        expect([for (final s in l.stages) s.passed], [reached >= 1, reached >= 2, reached >= 3], reason: 'reached $reached');
        expect([for (final s in l.stages) s.locked], [false, reached < 1, reached < 2], reason: 'reached $reached');
        expect(l.nextStage?.key, reached >= 3 ? null : nahwStageKeys[reached]);
      }
    });

    test('a reach outside 0..3 is brought back inside', () {
      expect(lesson(99).stageReached, 3);
      expect(lesson(-4).stageReached, 0);
      expect(lesson(-4).stages.first.locked, isFalse, reason: 'the first stage is always open');
    });

    test('a stage with no exercises is skipped and not shown, and never blocks the one after it', () {
      final l = lesson(0, stages: ['practice', 'test']);
      expect([for (final s in l.stages) s.skipped], [true, false, false]);
      expect([for (final s in l.visibleStages) s.key], ['practice', 'test']);
      // an older payload tells the reach through the progress only
      final old = NahwLesson.from({
        'id': 1,
        'progress': {'stage_reached': null, 'completed': false},
        'exercises': [
          {'id': 1, 'kind': 'choose', 'stage': 'practice', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
        ],
      });
      expect(old.stageReached, 1, reason: 'the empty examples count as done');
      expect(old.nextStage?.key, 'practice');
      expect(old.stage('practice')!.locked, isFalse);
    });

    test('nahwReachedFrom: the stored stage, a completed lesson, and the empty stages after it', () {
      const all = {'example': 1, 'practice': 1, 'test': 1};
      expect(nahwReachedFrom(null, false, all), 0);
      expect(nahwReachedFrom('example', false, all), 1);
      expect(nahwReachedFrom('practice', false, all), 2);
      expect(nahwReachedFrom('test', false, all), 3);
      expect(nahwReachedFrom('boss', false, all), 0, reason: 'an unknown stage is no stage');
      expect(nahwReachedFrom(null, true, all), 3);
      expect(nahwReachedFrom('example', false, {'example': 1, 'practice': 0, 'test': 2}), 2);
      expect(nahwReachedFrom('example', false, {'example': 1, 'practice': 0, 'test': 0}), 3);
      expect(nahwReachedFrom(null, false, const {}), 0, reason: 'a lesson with no exercises has nothing finished');
    });

    test('the server sends three stages or the device works them out: two are not a path', () {
      final l = NahwLesson.from({
        'id': 1,
        'stage_reached': 1,
        'stages': [
          {'stage': 1, 'key': 'example', 'passed': true},
          {'stage': 2, 'key': 'practice'},
        ],
        'exercises': [
          {'id': 1, 'kind': 'choose', 'stage': 'example', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
          {'id': 2, 'kind': 'choose', 'stage': 'test', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
        ],
      });
      expect([for (final s in l.stages) (s.key, s.count, s.skipped, s.passed, s.locked)],
          [('example', 1, false, true, false), ('practice', 0, true, false, false), ('test', 1, false, false, true)]);
      expect(NahwStage.from({'stars': 9}).stars, 3);
      expect(NahwStage.from({'stars': -2}).stars, 0);
    });

    test('hiding the questions of a whole stage skips it; the stars already won stay', () {
      final l = NahwLesson.from({
        'id': 1,
        'stage_reached': 1,
        'stages': [
          {'stage': 1, 'key': 'example', 'count': 1, 'passed': true, 'stars': 3},
          {'stage': 2, 'key': 'practice', 'count': 2},
          {'stage': 3, 'key': 'test', 'count': 1, 'locked': true},
        ],
        'exercises': [
          {'id': 1, 'kind': 'choose', 'stage': 'example', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
          {'id': 2, 'kind': 'choose', 'stage': 'practice', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
          {'id': 3, 'kind': 'choose', 'stage': 'practice', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
          {'id': 4, 'kind': 'choose', 'stage': 'test', 'data': {'options': ['a', 'b']}, 'answer': {'index': 0}},
        ],
      });
      final one = l.without({2});
      expect([for (final e in one.exercises) e.id], [1, 3, 4]);
      expect(one.stage('practice')!.count, 1);
      expect(one.stage('test')!.locked, isTrue, reason: 'the practice is still to do');
      final none = l.without({2, 3});
      expect(none.stage('practice')!.skipped, isTrue);
      expect(none.stageReached, 2);
      expect(none.stage('test')!.locked, isFalse, reason: 'nothing stands before the test any more');
      expect(none.stage('example')!.stars, 3);
      expect(l.without(const {}).exercises.length, 4);
      expect(l.without({1, 2, 3, 4}).exercises, isEmpty);
    });

    test('the path the server answers replaces the old one only when it is whole', () {
      final l = lesson(1);
      final next = [for (final s in NahwStage.derive(const {'example': 1, 'practice': 2, 'test': 1}, 2)) s];
      final a = l.withStages(2, next);
      expect(a.stageReached, 2);
      expect(a.stage('test')!.locked, isFalse);
      final b = l.withStages(7, const []);
      expect(b.stageReached, 3);
      expect(b.stages, same(l.stages), reason: 'an answer without the stages keeps the ones shown');
      expect(a.exercises, same(l.exercises));
    });

    test('the pass mark is 60 %', () {
      expect(nahwPassed(3, 5), isTrue);
      expect(nahwPassed(2, 5), isFalse);
      expect(nahwPassed(6, 10), isTrue);
      expect(nahwPassed(59, 100), isFalse);
      expect(nahwPassed(1, 1), isTrue);
      expect(nahwPassed(0, 1), isFalse);
      expect(nahwPassed(0, 0), isFalse, reason: 'nothing asked is nothing passed');
      expect(nahwPassed(5, 0), isFalse);
    });
  });

  group('Arabic compared like the server', () {
    test('tatweel, spaces of any kind and the order of two marks on a letter never matter', () {
      expect(nahwNorm('  الطالب\t\n المجتهد  '), 'الطالب المجتهد');
      expect(nahwNorm('الـطـالـب'), 'الطالب');
      expect(nahwNorm('مد$_shadda$_fatha'), nahwNorm('مد$_fatha$_shadda'));
      expect(nahwNorm('مد$_shadda$_fatha').runes.toList().sublist(2), [0x064E, 0x0651], reason: 'the canonical order');
      expect(nahwNorm(''), '');
      expect(nahwNorm('   '), '');
    });

    test('without the tashkeel: every mark goes (the Quranic ones too), every letter stays', () {
      expect(nahwNorm('خَرَجَ التَّلَامِيذُ', marks: false), 'خرج التلاميذ');
      expect(nahwNorm('الرَّحْمَٰنِ', marks: false), 'الرحمن', reason: 'the dagger alef is a mark');
      expect(nahwNorm('إِلَى', marks: false), 'إلى');
      expect(nahwNorm('abc 12 ؟', marks: false), 'abc 12 ؟');
    });

    test('a stored answer with harakat is compared WITH them; one without is compared without', () {
      expect(nahwSameText('الطالب$_damma', 'الطالب$_damma'), isTrue);
      expect(nahwSameText('الطالب$_fatha', 'الطالب$_damma'), isFalse, reason: 'the ending is the point');
      expect(nahwSameText('الطالب', 'الطالب$_damma'), isFalse, reason: 'no ending is not the right ending');
      expect(nahwSameText('حَرْفٌ', 'حرف'), isTrue, reason: 'the stored answer asks for no marks');
      expect(nahwSameText('حرف', 'حرف'), isTrue);
      expect(nahwSameText(' حـرف ', 'حرف'), isTrue);
      expect(nahwSameText('حرفا', 'حرف'), isFalse);
      expect(nahwSameText('حَرْفٌ', 'حرف', withMarks: true), isFalse);
    });

    test('nothing equals an empty stored answer, not even nothing', () {
      expect(nahwSameText('', ''), isFalse);
      expect(nahwSameText('   ', '  '), isFalse);
      expect(nahwSameText('x', ''), isFalse);
      expect(nahwSameText('', 'حرف'), isFalse);
    });

    test('nahwHasHarakat: the eight marks, and nothing else', () {
      for (var c = 0x064B; c <= 0x0652; c++) {
        expect(nahwHasHarakat('ب${_c(c)}'), isTrue);
      }
      expect(nahwHasHarakat('كتاب'), isFalse);
      expect(nahwHasHarakat('كـتاب'), isFalse);
      expect(nahwHasHarakat(''), isFalse);
      expect(nahwHasHarakat('abc'), isFalse);
    });
  });

  group('what the student answered', () {
    test('ready to check only when the answer is whole', () {
      const none = NahwResponse();
      for (final e in [_choose, _fill, _classify, _ending, _fix]) {
        expect(none.complete(e), isFalse, reason: e.kind);
      }
      expect(const NahwResponse(choice: 0).complete(_choose), isTrue);
      expect(const NahwResponse(choice: 2).complete(_ending), isTrue);
      expect(const NahwResponse(text: '   ').complete(_fill), isFalse, reason: 'spaces are not a word');
      expect(const NahwResponse(text: 'حرف').complete(_fill), isTrue);
      expect(none.withItem(0, 'ism', 3).withItem(1, 'fil', 3).complete(_classify), isFalse, reason: 'one word is still unsorted');
      expect(none.withItem(0, 'ism', 3).withItem(1, 'fil', 3).withItem(2, 'fil', 3).complete(_classify), isTrue);
      expect(const NahwResponse(wrongIndex: 1).complete(_fix), isFalse, reason: 'the word is found but not corrected');
      expect(const NahwResponse(text: 'x').complete(_fix), isFalse, reason: 'a correction for no word');
      expect(const NahwResponse(wrongIndex: 1, text: 'x').complete(_fix), isTrue);
      expect(const NahwResponse(sentence: '  ').complete(_fix), isFalse);
      expect(const NahwResponse(sentence: 'ذهب الطالب').complete(_fix), isTrue);
      expect(const NahwResponse(choice: 0, text: 'x', sentence: 'x').complete(_ex('order', const {}, const {})), isFalse);
    });

    test('sorting: a word placed, moved, and taken back, without touching the others', () {
      var r = const NahwResponse().withItem(2, 'ism', 3);
      expect(r.items, [null, null, 'ism']);
      r = r.withItem(0, 'fil', 3).withItem(2, 'fil', 3);
      expect(r.items, ['fil', null, 'fil']);
      r = r.withoutItem(0, 3);
      expect(r.items, [null, null, 'fil']);
      expect(r.withoutItem(1, 3).items, [null, null, 'fil'], reason: 'taking back a word not placed changes nothing');
    });

    test('fix: tapping another word starts the correction again; typing drops the picked option', () {
      const picked = NahwResponse(wrongIndex: 1, choice: 2, text: 'x');
      final again = picked.withWrong(3);
      expect((again.wrongIndex, again.choice, again.text, again.sentence), (3, null, null, null));
      final typed = picked.withText('الطالب$_damma');
      expect((typed.wrongIndex, typed.choice, typed.text), (1, null, 'الطالب$_damma'));
      final rebuilt = picked.withSentence('ذهب الطالب');
      expect((rebuilt.wrongIndex, rebuilt.choice, rebuilt.text, rebuilt.sentence), (null, null, null, 'ذهب الطالب'));
    });

    test('sent in the shape the server reads, for every kind', () {
      expect(const NahwResponse(choice: 1).toAnswer(_choose), {'exercise_id': 1, 'index': 1});
      expect(const NahwResponse(choice: 2).toAnswer(_ending), {'exercise_id': 1, 'index': 2});
      expect(const NahwResponse(choice: 1).toAnswer(_fill), {'exercise_id': 1, 'text': 'الطالبَ'}, reason: 'a picked chip is sent as its word');
      expect(const NahwResponse(text: '  حرف ').toAnswer(_fillPlain), {'exercise_id': 1, 'text': 'حرف'});
      expect(const NahwResponse(choice: 9, text: 'حرف').toAnswer(_fillPlain), {'exercise_id': 1, 'text': 'حرف'});
      expect(const NahwResponse(items: ['ism', 'fil', 'ism']).toAnswer(_classify), {'exercise_id': 1, 'items': ['ism', 'fil', 'ism']});
      expect(const NahwResponse(wrongIndex: 1, text: ' x ').toAnswer(_fix), {'exercise_id': 1, 'wrong_index': 1, 'correct': 'x'});
      expect(const NahwResponse(wrongIndex: 1, text: 'x', sentence: ' a b ').toAnswer(_fix), {'exercise_id': 1, 'sentence': 'a b'},
          reason: 'a rewritten sentence is the answer');
      expect(const NahwResponse(choice: 0).toAnswer(_ex('order', const {}, const {}, id: 5)), {'exercise_id': 5});
    });
  });

  group('graded on the device like the server', () {
    test('choose and case_ending: the right option, any other, none', () {
      expect(nahwGrade(_choose, const NahwResponse(choice: 1)).correct, isTrue);
      for (final r in [const NahwResponse(choice: 0), const NahwResponse(choice: 2), const NahwResponse(), const NahwResponse(choice: 7)]) {
        final g = nahwGrade(_choose, r);
        expect((g.score, g.max, g.correct), (0, 1, false));
      }
      expect(nahwGrade(_ending, const NahwResponse(choice: 0)).correct, isTrue);
      expect(nahwGrade(_ending, const NahwResponse(choice: 1)).correct, isFalse);
      expect(nahwGrade(_ending, const NahwResponse()).correct, isFalse);
    });

    test('case_ending typed: the ending must be there even when the word is right', () {
      expect(nahwGrade(_ending, NahwResponse(text: 'الطالب$_damma')).correct, isTrue);
      expect(nahwGrade(_ending, const NahwResponse(text: 'الطالب')).correct, isFalse);
      expect(nahwGrade(_ending, NahwResponse(text: 'الطالب$_kasra')).correct, isFalse);
    });

    test('fill: a chip or a typed word; the tashkeel counts only when the stored answer has it', () {
      expect(nahwGrade(_fill, const NahwResponse(choice: 0)).correct, isTrue);
      expect(nahwGrade(_fill, const NahwResponse(choice: 1)).correct, isFalse);
      expect(nahwGrade(_fill, const NahwResponse(text: 'الطالبُ')).correct, isTrue);
      expect(nahwGrade(_fill, const NahwResponse(text: 'الطالب')).correct, isFalse);
      expect(nahwGrade(_fillPlain, const NahwResponse(text: ' حَرْفٌ ')).correct, isTrue);
      expect(nahwGrade(_fillPlain, NahwResponse(text: 'ح${_tatweel}رف')).correct, isTrue);
      expect(nahwGrade(_fillPlain, const NahwResponse(text: 'جملة')).correct, isFalse);
      expect(nahwGrade(_fillPlain, const NahwResponse()).correct, isFalse);
      expect(nahwGrade(_fillPlain, const NahwResponse(choice: 5)).correct, isFalse, reason: 'a chip that is not there is no answer');
    });

    test('classify: a point per word, and each word right or wrong on its own', () {
      final all = nahwGrade(_classify, const NahwResponse(items: ['ism', 'fil', 'ism']));
      expect((all.score, all.max, all.correct), (3, 3, true));
      expect(all.itemsRight, [true, true, true]);
      final some = nahwGrade(_classify, const NahwResponse(items: ['ism', 'ism', 'ism']));
      expect((some.score, some.max, some.correct), (2, 3, false));
      expect(some.itemsRight, [true, false, true]);
      final short = nahwGrade(_classify, const NahwResponse(items: ['ism']));
      expect((short.score, short.max), (1, 3));
      expect(short.itemsRight, [true, false, false], reason: 'a word not sorted is not right');
      final none = nahwGrade(_classify, const NahwResponse(items: [null, null, null]));
      expect((none.score, none.correct), (0, false));
    });

    test('fix: the right word AND its right form; or the whole sentence', () {
      expect(nahwGrade(_fix, NahwResponse(wrongIndex: 1, text: 'الطالب$_damma')).correct, isTrue);
      expect(nahwGrade(_fix, NahwResponse(wrongIndex: 0, text: 'الطالب$_damma')).correct, isFalse, reason: 'the wrong word was not found');
      expect(nahwGrade(_fix, NahwResponse(wrongIndex: 1, text: 'الطالب$_kasra')).correct, isFalse);
      expect(nahwGrade(_fix, const NahwResponse(wrongIndex: 1, text: 'الطالب')).correct, isFalse, reason: 'the ending is the correction');
      expect(nahwGrade(_fix, const NahwResponse(wrongIndex: 1)).correct, isFalse);
      expect(nahwGrade(_fix, NahwResponse(sentence: '  ذهب  الطالب$_damma إلى المدرسة ')).correct, isTrue);
      expect(nahwGrade(_fix, NahwResponse(sentence: 'ذهب الطالب$_fatha إلى المدرسة')).correct, isFalse);
      expect(nahwGrade(_fix, NahwResponse(sentence: 'الطالب$_damma ذهب إلى المدرسة')).correct, isFalse, reason: 'the order is the sentence');
    });

    test('the worked answer of every kind is the right answer', () {
      for (final e in [_choose, _fill, _fillPlain, _classify, _ending, _fix]) {
        final r = nahwWorkedResponse(e);
        expect(r.complete(e), isTrue, reason: e.kind);
        expect(nahwGrade(e, r).correct, isTrue, reason: e.kind);
      }
    });

    test('a stage on the device: one verdict per exercise, a sort counts only when every word is right, no answer is not right', () {
      final list = [
        _ex('choose', {'options': ['a', 'b']}, {'index': 1}, id: 1),
        NahwExercise.from({'id': 2, 'kind': 'classify', 'data': _classify.data, 'answer': _classify.answer, 'explanation': 'e2'}),
        NahwExercise.from({'id': 3, 'kind': 'fix', 'data': _fix.data, 'answer': _fix.answer}),
        NahwExercise.from({'id': 4, 'kind': 'case_ending', 'data': _ending.data, 'answer': _ending.answer}),
      ];
      final r = nahwLocalResults(list, {
        1: const NahwResponse(choice: 1),
        2: const NahwResponse(items: ['ism', 'ism', 'ism']),
        4: const NahwResponse(choice: 2),
      });
      expect([for (final x in r) (x.exerciseId, x.kind, x.answered, x.correct, x.graded)], [
        (1, 'choose', true, true, true),
        (2, 'classify', true, false, true),
        (3, 'fix', false, false, true),
        (4, 'case_ending', true, false, true),
      ]);
      expect(r[1].explanation, 'e2');
      expect(r[0].expected, {'index': 1});
      expect(r[2].expected, {'wrong_index': 1, 'correct': 'الطالب$_damma', 'sentence': 'ذهب الطالب$_damma إلى المدرسة'});
      expect(r[3].expected, {'index': 0, 'text': 'الطالب$_damma'});
      expect(nahwLocalResults(const [], const {}), isEmpty);
    });
  });

  group('errors in words', () {
    test('a nahw code has its own text in both languages; a timeout and a lost network are told apart from a refusal', () {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        for (final code in ['nahw_lesson_not_found', 'nahw_bad_score', 'LINK_NOT_FOUND']) {
          final text = nahwCodeText(code);
          expect(text, isNotNull, reason: code);
          expect(text!.trim(), isNotEmpty);
          expect(text, isNot(code), reason: 'a person never reads a code');
          expect(nahwErrorText(ApiException(statusCode: 404, message: 'raw server words', code: code)), text);
        }
      }
      expect(nahwCodeText(null), isNull);
      expect(nahwCodeText('no_such_code_anywhere'), isNull);
      expect(nahwErrorText(TimeoutException('slow')), ApiMessages.timeout);
      expect(nahwErrorText(StateError('boom')).trim(), isNotEmpty);
    });

    test('only a real answer of the server ends an attempt: offline and a timeout keep it for the retry', () {
      expect(nahwDefiniteAnswer(const ApiException(statusCode: 403, message: 'x', code: 'stage_locked')), isTrue);
      expect(nahwDefiniteAnswer(const ApiException(statusCode: 500, message: 'x')), isTrue);
      expect(nahwDefiniteAnswer(const ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network)), isFalse);
      expect(nahwDefiniteAnswer(TimeoutException('slow')), isFalse);
      expect(nahwDefiniteAnswer(StateError('x')), isFalse);
    });

    test('every attempt has its own id; the switch that turns the tab off', () {
      final ids = {for (var i = 0; i < 50; i++) nahwClientId()};
      expect(ids.length, 50);
      final before = [...AppConfig.disableList];
      addTearDown(() => AppConfig.setDisableList(before));
      AppConfig.setDisableList(const []);
      expect(nahwOff(), isFalse);
      AppConfig.setDisableList(const [kNahwTabKey]);
      expect(nahwOff(), isTrue);
    });
  });
}
