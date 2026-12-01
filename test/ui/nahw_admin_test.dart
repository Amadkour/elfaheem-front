// The super admin's nahw content editor (6.R #8, D-1349): the draft reads the server's exercise shapes and sends
// them back in the shape `check_exercise` accepts, says what is missing first, and every part of the page lays out
// on a phone and a desktop in both languages.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/nahw/admin/nahw_admin_api.dart';
import 'package:flutter_education_app/features/nahw/admin/nahw_admin_page.dart';
import 'package:flutter_education_app/features/nahw/admin/nahw_exercise_draft.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _classify = {
  'id': 1,
  'kind': 'classify',
  'prompt': 'صنّف الكلمات الآتية إلى اسم وفعل وحرف.',
  'data': {
    'prompt_en': 'Sort the words into noun, verb and particle.',
    'categories': [
      {'key': 'ism', 'label_ar': 'اسم', 'label_en': 'Noun'},
      {'key': 'fil', 'label_ar': 'فعل', 'label_en': 'Verb'},
      {'key': 'harf', 'label_ar': 'حرف', 'label_en': 'Particle'},
    ],
    'items': [
      {'text': 'كتاب'},
      {'text': 'ذهبَ'},
      {'text': 'في'},
    ],
  },
  'answer': {
    'items': ['ism', 'fil', 'harf'],
  },
  'explanation': 'كتاب اسم يقبل (ال)، وذهبَ فعل، وفي حرف جر.',
  'sort': 0,
};

final _choose = {
  'id': 2,
  'kind': 'choose',
  'prompt': 'أيّ الكلمات الآتية فعل؟',
  'data': {
    'prompt_en': 'Which word is a verb?',
    'options': ['قلم', 'جلسَ', 'إلى', 'بيت'],
  },
  'answer': {'index': 1},
  'explanation': 'جلسَ فعل ماضٍ.',
  'sort': 1,
};

final _fill = {
  'id': 3,
  'kind': 'fill',
  'prompt': 'أكمل',
  'data': {
    'prompt_en': 'Complete',
    'text': 'الكلمة ثلاثة أقسام: اسم وفعل و___',
    'options': ['حرف', 'جملة', 'خبر'],
    'hint_ar': 'kept',
  },
  'answer': {'text': 'حرف'},
  'explanation': 'الحرف هو القسم الثالث.',
  'sort': 2,
  'stage': 'example',
};

final _damma = String.fromCharCode(0x064F), _fatha = String.fromCharCode(0x064E), _kasra = String.fromCharCode(0x0650);

Map<String, dynamic> _caseEnding() => {
      'id': 5,
      'kind': 'case_ending',
      'prompt': 'اضبط آخر كلمة الطالب',
      'data': {
        'sentence': 'نجح الطالب',
        'word': 'الطالب',
        'options': ['الطالب$_damma', 'الطالب$_fatha', 'الطالب$_kasra'],
      },
      'answer': {'index': 0},
      'explanation': 'فاعل مرفوع.',
      'sort': 3,
      'stage': 'practice',
    };

Map<String, dynamic> _fix() => {
      'id': 6,
      'kind': 'fix',
      'prompt': 'صحّح الخطأ',
      'data': {
        'sentence': 'ذهب الطالب$_fatha إلى المدرسة',
        'words': ['ذهب', 'الطالب$_fatha', 'إلى', 'المدرسة'],
      },
      'answer': {'wrong_index': 1, 'correct': 'الطالب$_damma'},
      'explanation': 'الفاعل مرفوع.',
      'sort': 4,
      'stage': 'test',
    };

final _levels = NahwAdminLevel.listFrom({
  'levels': [
    {
      'id': 1,
      'key': 'beginner',
      'title_ar': 'المستوى المبتدئ في قواعد اللغة العربية للصفوف الأولى',
      'title_en': 'Beginner level of Arabic grammar for the first grades',
      'stage_id': null,
      'sort': 0,
      'active': true,
      'lessons': [
        {'id': 7, 'level_id': 1, 'title_ar': 'أقسام الكلمة', 'title_en': 'Parts of speech', 'exercise_count': 5, 'active': true},
        {'id': 8, 'level_id': 1, 'title_ar': 'الجملة الاسمية والجملة الفعلية وأركانهما', 'title_en': 'Sentences', 'exercise_count': 1, 'active': false},
      ],
    },
    {'id': 2, 'key': 'mid', 'title_ar': 'المتوسط', 'title_en': 'Intermediate', 'stage_id': 4, 'active': false, 'lessons': []},
  ],
});

final _lesson = NahwAdminLesson.from({
  'id': 7,
  'level_id': 1,
  'title_ar': 'أقسام الكلمة',
  'title_en': 'Parts of speech',
  'body_ar': 'الكلمة في العربية ثلاثة أقسام: اسم، وفعل، وحرف.\nالاسم: كلمة تدل على معنى في نفسها غير مقترن بزمن.',
  'active': true,
  'exercises': [
    _classify,
    _choose,
    _fill,
    {'id': 4, 'kind': 'order', 'prompt': 'رتّب', 'data': {}, 'answer': {}},
  ],
});

Future<String?> _noSave(Map<String, dynamic> _) async => null;

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('draft', () {
    test('each kind reads and writes the server shape', () {
      for (final raw in [_classify, _choose, _fill, _caseEnding(), _fix()]) {
        final d = NahwExerciseDraft.from(raw);
        expect(d.problem(), isNull, reason: '${raw['kind']}');
        final out = d.toJson();
        expect(out['kind'], raw['kind']);
        expect(out['stage'], raw['stage'] ?? 'practice');
        expect(out['prompt'], raw['prompt']);
        expect(out['data'], raw['data'], reason: '${raw['kind']} data');
        expect(out['answer'], raw['answer'], reason: '${raw['kind']} answer');
        expect(d.toExercise().supported, isTrue);
      }
    });

    test('says what is missing first, and never offers order', () {
      final d = NahwExerciseDraft();
      expect(d.problem(), isNotNull);
      d.prompt = 'أيّها اسم؟';
      d.options = ['قلم', ''];
      expect(d.problem(), contains('خيارين'));
      d.options = ['قلم', 'كتبَ'];
      expect(d.problem(), contains('الإجابة الصحيحة'));
      d.answerIndex = 0;
      expect(d.problem(), contains('الشرح'), reason: 'the explanation is required (server: explanation_required)');
      d.explanation = 'القلم اسم.';
      expect(d.problem(), isNull);
      expect(d.toJson()['answer'], {'index': 0});

      final ce = NahwExerciseDraft.from(_caseEnding())..options = ['الطالب$_damma', 'المعلم$_fatha'];
      expect(ce.problem(), contains('كلمة واحدة'), reason: 'the options are one word, only the ending differs');
      expect(nahwSuggestEndings('الطالب$_damma'), ['الطالب$_damma', 'الطالب$_fatha', 'الطالب$_kasra']);

      final fx = NahwExerciseDraft.from(_fix())..correct = 'الطالب$_fatha';
      expect(fx.problem(), contains('نفس'));
      fx
        ..correct = 'الطالب$_damma'
        ..options = ['الطالب$_damma', ''];
      expect(fx.problem(), contains('خيارين'));
      fx.options = ['', ''];
      expect(fx.problem(), isNull, reason: 'no options: the student types the word');
      expect(fx.toJson()['data'], isNot(contains('options')));

      final c = NahwExerciseDraft.from(_classify)..items.first.category = null;
      expect(c.problem(), isNotNull);

      final f = NahwExerciseDraft.from(_fill)..text = 'لا فراغ هنا';
      expect(f.problem(), contains('___'));

      expect(kNahwEditableKinds, isNot(contains('order')));
      expect(NahwExerciseDraft.from({'kind': 'order', 'prompt': 'x'}).problem(), isNotNull);
    });

    test('a new category gets a key no other category uses', () {
      final d = NahwExerciseDraft.from(_classify);
      expect(d.nextCategoryKey(), isNot(anyOf('ism', 'fil', 'harf')));
      final n = NahwExerciseDraft();
      expect(n.nextCategoryKey(), 'c3');
    });
  });

  testWidgets('levels body: list, loading, error, empty — no layout errors', (tester) async {
    Widget host(Widget w) => ListView(padding: const EdgeInsets.all(16), children: [w]);
    await expectNoLayoutErrors(
        tester, () => host(NahwAdminLevelsBody(levels: _levels, onEditLevel: (_) {}, onAddLesson: (_) {}, onOpenLesson: (_) {})));
    await expectNoLayoutErrors(tester, () => host(const NahwAdminLevelsBody(levels: null)));
    await expectNoLayoutErrors(tester, () => host(const NahwAdminLevelsBody(levels: null, error: 'تعذر الاتصال بالخادم')));
    await expectNoLayoutErrors(tester, () => host(const NahwAdminLevelsBody(levels: [])));
  });

  testWidgets('lesson body: no layout errors', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: [
              NahwAdminLessonBody(lesson: _lesson, onEditLesson: () {}, onEditExercise: (_) {}, onDeleteExercise: (_) {}),
            ]));
  });

  testWidgets('forms and the exercise editor for each kind: no layout errors', (tester) async {
    await expectNoLayoutErrors(tester, () => NahwLevelForm(onSave: _noSave));
    await expectNoLayoutErrors(tester, () => NahwLevelForm(initial: _levels.first, onSave: _noSave));
    await expectNoLayoutErrors(tester, () => NahwLessonForm(levelId: 1, initial: _lesson, onSave: _noSave));
    for (final raw in [_classify, _choose, _fill, _caseEnding(), _fix()]) {
      await expectNoLayoutErrors(tester, () => NahwExerciseEditor(draft: NahwExerciseDraft.from(raw), onSave: _noSave));
    }
    await expectNoLayoutErrors(tester, () => NahwExerciseEditor(draft: NahwExerciseDraft(), onSave: _noSave));
  });

  testWidgets('the editor previews with the student widget and saves the typed payload', (tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    Map<String, dynamic>? sent;
    await tester.pumpWidget(layoutHost(
      NahwExerciseEditor(
        draft: NahwExerciseDraft.from(_choose),
        onSave: (b) async {
          sent = b;
          return null;
        },
      ),
      scale: 1,
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('nahw.admin.preview')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('nahw.admin.option.0')), 'قلمٌ');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nahw.admin.save')));
    await tester.pump();
    expect(sent?['data']['options'], ['قلمٌ', 'جلسَ', 'إلى', 'بيت']);
    expect(sent?['answer'], {'index': 1});
    expect(sent?['data']['prompt_en'], 'Which word is a verb?');
  });

  testWidgets('the explanation is required: Save waits for it, and the server code has its own text', (tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    var saves = 0;
    await tester.pumpWidget(layoutHost(
      NahwExerciseEditor(
        draft: NahwExerciseDraft.from({..._choose, 'explanation': ''}),
        onSave: (b) async {
          saves++;
          return null;
        },
      ),
      scale: 1,
    ));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nahw.admin.save')), warnIfMissed: false);
    await tester.pump();
    expect(saves, 0);
    expect(find.textContaining('اكتب الشرح'), findsOneWidget);
    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('nahw.admin.explanation')), matching: find.byType(TextField)), 'جلس فعل.');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nahw.admin.save')));
    await tester.pump();
    expect(saves, 1);
    expect(nahwAdminErrorText(const ApiException(statusCode: 400, message: '', code: 'explanation_required')), contains('شرح'));
    expect(nahwAdminErrorText(const ApiException(statusCode: 422, message: '', code: 'nahw_bad_stage')), contains('المرحلة'));
  });

  testWidgets('case_ending and fix editors: stage, harakat row, the wrong word tapped, live preview, payload', (tester) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    Map<String, dynamic>? sent;
    await tester.pumpWidget(layoutHost(
      NahwExerciseEditor(
        draft: NahwExerciseDraft.from(_fix()),
        onSave: (b) async {
          sent = b;
          return null;
        },
      ),
      scale: 1,
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('nahw.admin.preview')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nahw.admin.fixword.3')));
    await tester.pump();
    final correct = find.descendant(of: find.byKey(const ValueKey('nahw.admin.correct')), matching: find.byType(TextField));
    await tester.enterText(correct, 'المدرسة');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nahw.admin.haraka.650')));
    await tester.pump();
    expect(tester.widget<TextField>(correct).controller!.text, 'المدرسة$_kasra');
    await tester.tap(find.byKey(const ValueKey('nahw.admin.save')));
    await tester.pump();
    expect(sent?['answer'], {'wrong_index': 3, 'correct': 'المدرسة$_kasra'});
    expect(sent?['stage'], 'test');
    expect(sent?['data']['words'], ['ذهب', 'الطالب$_fatha', 'إلى', 'المدرسة']);
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(layoutHost(
      NahwExerciseEditor(
        draft: NahwExerciseDraft.from({..._caseEnding(), 'data': {'sentence': 'نجح الطالب', 'word': 'الطالب', 'options': ['', '']}, 'answer': {}}),
        onSave: (b) async {
          sent = b;
          return null;
        },
      ),
      scale: 1,
    ));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nahw.admin.suggest')));
    await tester.pump();
    expect(find.byKey(const ValueKey('nahw.admin.option.2')), findsOneWidget);
    expect(find.byKey(const ValueKey('nahw.admin.preview')), findsNothing, reason: 'no right ending chosen yet');
  });

  testWidgets('the harakat target is let go when its field is removed or replaced', (tester) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(layoutHost(
      NahwExerciseEditor(
        draft: NahwExerciseDraft.from({..._caseEnding(), 'data': {'sentence': 'نجح الطالب', 'word': 'الطالب', 'options': ['', '']}, 'answer': {}}),
        onSave: (_) async => null,
      ),
      scale: 1,
    ));
    await tester.pump();
    dynamic state() => tester.state(find.byType(NahwExerciseEditor));
    Finder option(int i) => find.descendant(of: find.byKey(ValueKey('nahw.admin.option.$i')), matching: find.byType(TextField));
    // three endings, the third focused, then removed: the row writes into the first again, no disposed controller
    await tester.tap(find.byKey(const ValueKey('nahw.admin.suggest')));
    await tester.pump();
    await tester.tap(option(2));
    await tester.pump();
    expect(state().harakaTarget, same(tester.widget<TextField>(option(2)).controller));
    await tester.tap(find.byIcon(Icons.remove_circle_outline_rounded).at(2));
    await tester.pump();
    expect(state().harakaTarget, isNull);
    final first = tester.widget<TextField>(option(0)).controller!;
    final before = first.text;
    await tester.tap(find.byKey(const ValueKey('nahw.admin.haraka.64f')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(first.text, isNot(before));
    // a focused ending replaced by "Suggest" lets go too
    await tester.tap(option(1));
    await tester.pump();
    expect(state().harakaTarget, isNotNull);
    await tester.tap(find.byKey(const ValueKey('nahw.admin.suggest')));
    await tester.pump();
    expect(state().harakaTarget, isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
