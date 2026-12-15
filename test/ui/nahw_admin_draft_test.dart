// The admin's exercise editor as a gate (nahw_exercise_draft.dart): what it lets through must be an exercise a student
// can draw AND answer right, for every kind; what a student could never answer is stopped with words that say what to
// fix; what the server stored that the editor does not own survives an edit; a stored exercise of any shape opens.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/nahw/admin/nahw_exercise_draft.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_test/flutter_test.dart';

String _c(int code) => String.fromCharCode(code);

final _fatha = _c(0x064E), _damma = _c(0x064F), _kasra = _c(0x0650), _shadda = _c(0x0651);

NahwExerciseDraft _choose() => NahwExerciseDraft(
    kind: 'choose', prompt: 'أيّ الكلمات فعل؟', explanation: 'جلس فعل ماض.', options: ['قلم', 'جلسَ', 'إلى'], answerIndex: 1);

NahwExerciseDraft _fill() => NahwExerciseDraft(
    kind: 'fill', prompt: 'أكمل', explanation: 'الفاعل مرفوع.', text: 'ذهب ___ إلى المدرسة', options: ['الطالبُ', 'الطالبَ'], answerIndex: 0);

NahwExerciseDraft _classify() => NahwExerciseDraft(
      kind: 'classify',
      prompt: 'صنّف',
      explanation: 'كتاب اسم وذهب فعل.',
      categories: [NahwCategoryDraft(key: 'ism', labelAr: 'اسم', labelEn: 'Noun'), NahwCategoryDraft(key: 'fil', labelAr: 'فعل', labelEn: 'Verb')],
      items: [NahwItemDraft(text: 'كتاب', category: 'ism'), NahwItemDraft(text: 'ذهبَ', category: 'fil')],
    );

NahwExerciseDraft _ending() => NahwExerciseDraft(
      kind: 'case_ending',
      prompt: 'اضبط آخر الكلمة',
      explanation: 'الطالب فاعل مرفوع.',
      sentence: 'نجح الطالب في الامتحان',
      word: 'الطالب',
      options: ['الطالب$_damma', 'الطالب$_fatha', 'الطالب$_kasra'],
      answerIndex: 0,
    );

NahwExerciseDraft _fix() => NahwExerciseDraft(
      kind: 'fix',
      prompt: 'صحّح الخطأ',
      explanation: 'الفاعل مرفوع.',
      sentence: 'ذهب الطالب$_fatha إلى المدرسة',
      wrongIndex: 1,
      correct: 'الطالب$_damma',
      options: ['', ''],
    );

List<NahwExerciseDraft> _all() => [_choose(), _fill(), _classify(), _ending(), _fix()];

void main() {
  setUp(() => AppConfig.lang = 'en');

  test('what the editor lets through, a student can draw and answer right, in every stage', () {
    for (final stage in ['example', 'practice', 'test']) {
      for (final d in _all()) {
        d.stage = stage;
        expect(d.problem(), isNull, reason: d.kind);
        final e = d.toExercise();
        expect(e.supported, isTrue, reason: '${d.kind}: the lesson would drop it');
        expect(e.stage, stage);
        final worked = nahwWorkedResponse(e);
        expect(worked.complete(e), isTrue, reason: d.kind);
        expect(nahwGrade(e, worked).correct, isTrue, reason: '${d.kind}: its own right answer must grade right');
        expect(e.explanation.trim(), isNotEmpty);
      }
    }
  });

  test('saved and opened again, a draft is the same draft', () {
    for (final d in _all()) {
      final json = d.toJson();
      final again = NahwExerciseDraft.from({...json, 'id': 7}).toJson();
      expect(again, json, reason: d.kind);
      expect(NahwExerciseDraft.from({...json, 'id': 7}).id, 7);
    }
  });

  test('spaces around what was typed are not part of the content', () {
    final d = _choose()
      ..prompt = '  أيّ الكلمات فعل؟  '
      ..explanation = ' جلس فعل ماض. \n'
      ..options = [' قلم ', 'جلسَ  ', ' إلى'];
    expect(d.problem(), isNull);
    final j = d.toJson();
    expect(j['prompt'], 'أيّ الكلمات فعل؟');
    expect(j['explanation'], 'جلس فعل ماض.');
    expect((j['data'] as Map)['options'], ['قلم', 'جلسَ', 'إلى']);
    final f = _fix()
      ..sentence = '  ذهب   الطالب$_fatha  إلى المدرسة '
      ..correct = ' الطالب$_damma ';
    expect(f.problem(), isNull);
    expect((f.toJson()['data'] as Map)['words'], ['ذهب', 'الطالب$_fatha', 'إلى', 'المدرسة']);
    expect((f.toJson()['answer'] as Map)['correct'], 'الطالب$_damma');
  });

  group('stopped, with what to fix', () {
    void stopped(NahwExerciseDraft d, String reason) {
      final p = d.problem();
      expect(p, isNotNull, reason: reason);
      expect(p!.trim(), isNotEmpty);
    }

    test('nothing without a question; nothing without its explanation', () {
      for (final d in _all()) {
        final q = d.prompt;
        d.prompt = '   ';
        expect(d.problem(), 'Write the question', reason: d.kind);
        d
          ..prompt = q
          ..explanation = ' ';
        expect(d.problem(), contains('explanation'), reason: d.kind);
      }
    });

    test('choose / fill: an empty option, a repeated one, no right answer, a right answer that is not there', () {
      for (final make in [_choose, _fill]) {
        stopped(make()..options = ['قلم'], 'one option is no choice');
        stopped(make()..options = ['قلم', '  '], 'an empty option');
        stopped(make()..options = ['قلم', 'قلم'], 'the same option twice');
        stopped(make()..options = ['قلم', ' قلم '], 'the same option twice, with spaces');
        stopped(make()..answerIndex = null, 'no right answer');
        stopped(make()..answerIndex = 9, 'a right answer outside the options');
        stopped(make()..answerIndex = -1, 'a right answer outside the options');
      }
      expect((_fill()..text = 'ذهب الطالب').problem(), contains('___'));
      expect((_fill()..text = '').problem(), isNull, reason: 'the question alone may carry the gap');
    });

    test('case_ending: one word, different endings, no ending twice, the sentence there', () {
      stopped(_ending()..sentence = ' ', 'no sentence');
      stopped(_ending()..options = ['الطالب$_damma'], 'one ending is no choice');
      stopped(_ending()..options = ['الطالب$_damma', ''], 'an empty ending');
      stopped(_ending()..options = ['الطالب$_damma', 'الطالب$_damma'], 'the same ending twice');
      stopped(_ending()..options = ['مد$_shadda$_fatha', 'مد$_fatha$_shadda'], 'the same ending, its two marks typed the other way round');
      stopped(_ending()..options = ['الطالب$_damma', 'المعلم$_fatha'], 'two different words');
      stopped(_ending()..answerIndex = null, 'no right ending');
      stopped(_ending()..answerIndex = 3, 'a right ending outside the options');
    });

    test('fix: a sentence, the wrong word tapped, a correction that corrects, the correction among the options', () {
      stopped(_fix()..sentence = 'ذهب', 'one word is no sentence');
      stopped(_fix()..wrongIndex = null, 'no wrong word');
      stopped(_fix()..wrongIndex = 4, 'a wrong word past the end');
      stopped(_fix()..wrongIndex = -1, 'a wrong word before the start');
      stopped(_fix()..correct = '  ', 'no correction');
      stopped(_fix()..correct = 'الطالب$_fatha', 'the correction is the mistake');
      stopped(_fix()..options = ['الطالب$_damma', ''], 'one option is no choice');
      stopped(_fix()..options = ['الطالب$_kasra', 'الطالب$_fatha'], 'the right word is not offered');
      expect((_fix()..options = ['الطالب$_damma', 'الطالب$_kasra']).problem(), isNull);
      // the sentence was shortened after the word was tapped
      stopped(
          _fix()
            ..wrongIndex = 3
            ..sentence = 'ذهب الطالب$_fatha',
          'the tapped word is gone');
    });

    test('classify: two named groups, every word written and sorted into a group that exists', () {
      stopped(_classify()..categories = [NahwCategoryDraft(key: 'ism', labelAr: 'اسم')], 'one group');
      stopped(_classify()..categories.last.labelAr = ' ', 'a group with no name');
      stopped(_classify()..items = [], 'no words');
      stopped(_classify()..items.first.text = ' ', 'an empty word');
      stopped(_classify()..items.first.category = null, 'a word not sorted');
      stopped(_classify()..items.first.category = 'harf', 'a word sorted into a group that is not there');
    });

    test('a kind the editor does not own cannot be saved from it', () {
      for (final kind in ['order', 'match', '']) {
        final d = NahwExerciseDraft.from({'kind': kind, 'prompt': 'x', 'explanation': 'y'});
        expect(d.editable, isFalse);
        expect(d.problem(), isNotNull, reason: '"$kind"');
      }
    });

    test('the words are told in the language of the admin', () {
      AppConfig.lang = 'ar';
      expect((_choose()..prompt = '').problem(), 'اكتب نص السؤال');
      AppConfig.lang = 'en';
      expect((_choose()..prompt = '').problem(), 'Write the question');
    });
  });

  group('a stored exercise of any shape opens in the editor', () {
    test('junk never throws, and is never ready to save by accident', () {
      for (final m in <Map<String, dynamic>>[
        {},
        {'kind': null},
        {'kind': 'choose', 'data': 'x', 'answer': 'y'},
        {'kind': 'choose', 'data': {'options': 'x'}, 'answer': {'index': 'one'}},
        {'kind': 'fill', 'data': {'options': [1, null]}, 'answer': {'text': null}},
        {'kind': 'classify', 'data': {'categories': 'x', 'items': 7}, 'answer': {'items': 'x'}},
        {'kind': 'classify', 'data': {'categories': [1, null, {'key': 'k'}], 'items': [null, 3, {'text': null}]}, 'answer': {'items': [null]}},
        {'kind': 'case_ending', 'data': {'sentence': null, 'options': null}, 'answer': null},
        {'kind': 'fix', 'data': {'words': 'x', 'sentence': 5}, 'answer': {'wrong_index': '1', 'correct': null}},
        {'id': 'x', 'sort': 'y', 'difficulty': 'z', 'stage': 9, 'kind': 'choose'},
      ]) {
        late NahwExerciseDraft d;
        expect(() => d = NahwExerciseDraft.from(m), returnsNormally, reason: '$m');
        expect(d.problem(), isNotNull, reason: '$m');
        expect(d.toJson, returnsNormally, reason: '$m');
        expect(d.toExercise, returnsNormally, reason: '$m');
        expect(d.options.length, greaterThanOrEqualTo(2), reason: 'the editor always has two option fields');
      }
    });

    test('defaults: practice, difficulty inside 1..5, a new exercise has no id', () {
      final d = NahwExerciseDraft.from({'kind': 'choose', 'stage': 'boss', 'difficulty': 99});
      expect((d.stage, d.difficulty, d.id, d.sort), ('practice', 5, null, 0));
      expect(NahwExerciseDraft.from({'difficulty': -3}).difficulty, 1);
      expect(NahwExerciseDraft.from({'id': 4.0, 'sort': 2.0}).id, 4);
    });

    test('what the server stored and the editor does not own is sent back untouched', () {
      final d = NahwExerciseDraft.from({
        'id': 3,
        'kind': 'choose',
        'prompt': 'أيّها فعل؟',
        'explanation': 'جلس فعل.',
        'data': {'options': ['قلم', 'جلس'], 'prompt_en': 'Which is a verb?', 'options_en': ['pen', 'sat'], 'rule_key': 'fil_azmina', 'hint': {'a': 1}},
        'answer': {'index': 1},
      });
      expect(d.problem(), isNull);
      final data = d.toJson()['data'] as Map;
      expect(data['options_en'], ['pen', 'sat']);
      expect(data['rule_key'], 'fil_azmina');
      expect(data['hint'], {'a': 1});
      expect(data['prompt_en'], 'Which is a verb?');
    });

    test('a fill whose right word is not among its choices opens with no right answer picked', () {
      final d = NahwExerciseDraft.from({
        'kind': 'fill',
        'prompt': 'أكمل',
        'explanation': 'x',
        'data': {'text': 'a ___', 'options': ['حرف', 'جملة']},
        'answer': {'text': 'خبر'},
      });
      expect(d.answerIndex, isNull);
      expect(d.problem(), 'Choose the right answer');
    });

    test('a fix stored as words only shows its sentence; switching nothing loses nothing', () {
      final d = NahwExerciseDraft.from({
        'kind': 'fix',
        'prompt': 'صحّح',
        'explanation': 'x',
        'data': {'words': ['ذهب', 'الطالب$_fatha']},
        'answer': {'wrong_index': 1, 'correct': 'الطالب$_damma'},
      });
      expect(d.sentence, 'ذهب الطالب$_fatha');
      expect(d.problem(), isNull);
      expect((d.toJson()['data'] as Map)['words'], ['ذهب', 'الطالب$_fatha']);
    });
  });

  group('helpers', () {
    test('the three endings of a word are suggested on its bare form, whatever marks were typed', () {
      expect(nahwSuggestEndings('الطالب'), ['الطالب$_damma', 'الطالب$_fatha', 'الطالب$_kasra']);
      expect(nahwSuggestEndings('الطَّالِبُ'), ['الطالب$_damma', 'الطالب$_fatha', 'الطالب$_kasra']);
      expect(nahwSuggestEndings(''), isEmpty);
      expect(nahwSuggestEndings('  '), isEmpty);
      expect(nahwSuggestEndings(_damma), isEmpty, reason: 'a mark alone is no word');
    });

    test('every kind and stage has a name in both languages; an unknown kind shows as it is', () {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        final kinds = {for (final k in [...kNahwEditableKinds, 'order']) nahwKindName(k)};
        expect(kinds.length, kNahwEditableKinds.length + 1, reason: 'no two kinds share a name ($lang)');
        expect(kinds.any((n) => kNahwEditableKinds.contains(n)), isFalse, reason: 'a name, not a key ($lang)');
        expect({for (final s in ['example', 'practice', 'test']) nahwStageName(s)}.length, 3);
      }
      expect(nahwKindName('mystery'), 'mystery');
      expect(kNahwEditableKinds.toSet(), NahwExercise.kinds, reason: 'the editor makes exactly the kinds the student app draws');
    });

    test('a new category never takes a key in use', () {
      final d = _classify()..categories.add(NahwCategoryDraft(key: 'c3', labelAr: 'حرف'));
      final k = d.nextCategoryKey();
      expect({for (final c in d.categories) c.key}.contains(k), isFalse);
      d.categories.add(NahwCategoryDraft(key: k));
      expect({for (final c in d.categories) c.key}.contains(d.nextCategoryKey()), isFalse);
    });
  });
}
