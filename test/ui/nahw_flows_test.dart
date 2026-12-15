// A grammar lesson from the first screen to the saved result (NahwLessonPage), with a server that can fail: the lesson
// cannot load and is tried again; a locked stage cannot be entered through a link; a test tells nothing until its end; a
// result that could not be sent is kept and sent again as the SAME attempt with the SAME answers; the server's score
// decides what opens next; leaving mid-round asks first. Then who sees what: a guest, a parent (read only), a student.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/features/nahw/nahw_api.dart';
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/nahw/nahw_tab.dart';
import 'package:flutter_education_app/features/parent/pa_child_tabs.dart' show ParentNahwView;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'nahw_hub_demo.dart' show loadNahwStrings;

const _offline = ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network);

List<Map<String, dynamic>> _stages(int reached, {int practiceStars = 0}) => [
      {'stage': 1, 'key': 'example', 'count': 1, 'skipped': false, 'locked': false, 'passed': reached >= 1, 'stars': 0},
      {'stage': 2, 'key': 'practice', 'count': 2, 'skipped': false, 'locked': reached < 1, 'passed': reached >= 2, 'stars': practiceStars},
      {'stage': 3, 'key': 'test', 'count': 2, 'skipped': false, 'locked': reached < 2, 'passed': reached >= 3, 'stars': 0},
    ];

Map<String, dynamic> _q(int id, String stage, String prompt, List<String> options, int answer, String why) => {
      'id': id,
      'kind': 'choose',
      'stage': stage,
      'prompt': prompt,
      'data': {'prompt_en': 'Question $id', 'options': options},
      'answer': {'index': answer},
      'explanation': why,
    };

Map<String, dynamic> _lessonJson(int reached) => {
      'id': 9,
      'level_id': 1,
      'title_ar': 'الفاعل',
      'title_en': 'The subject of a verb',
      'body_ar': 'الفَاعِلُ اسمٌ مرفوعٌ يدلُّ على من قام بالفعل.\nمثل: نَجَحَ الطَّالِبُ.',
      'stage_reached': reached,
      'stages': _stages(reached),
      'exercises': [
        _q(11, 'example', 'ما الفاعل؟', ['نَجَحَ', 'الطَّالِبُ'], 1, 'why 11'),
        _q(21, 'practice', 'الفاعل دائماً…', ['مرفوع', 'منصوب'], 0, 'why 21'),
        _q(22, 'practice', 'علامة رفع الفاعل المفرد…', ['الضمة', 'الفتحة'], 0, 'why 22'),
        _q(31, 'test', 'الفاعل في «قَرَأَ الوَلَدُ»', ['قَرَأَ', 'الوَلَدُ'], 1, 'why 31'),
        _q(32, 'test', 'الفاعل يأتي بعد…', ['الفعل', 'الحرف'], 0, 'why 32'),
      ],
    };

class _Api extends NahwApi {
  _Api(this.json);

  Map<String, dynamic> json;

  /// Thrown by the next lesson loads / stage submits, first one first.
  final loadFails = <Object>[], submitFails = <Object>[];
  int loads = 0;
  final submits = <({String clientId, String stage, List<Map<String, dynamic>> answers, int? score, int? max})>[];

  /// What the server answers to a stage (null: an empty answer).
  Map<String, dynamic>? answer;

  @override
  Future<NahwLesson> lesson(int id) async {
    loads++;
    if (loadFails.isNotEmpty) throw loadFails.removeAt(0);
    return NahwLesson.from(json);
  }

  @override
  Future<NahwStageAnswer> exampleDone(int lessonId) async => NahwStageAnswer.from({'stage_reached': 1, 'stages': _stages(1)});

  @override
  Future<NahwStageAnswer> submitStage(int lessonId,
      {required String clientId, required String stage, required List<Map<String, dynamic>> answers, int? score, int? maxScore}) async {
    submits.add((clientId: clientId, stage: stage, answers: answers, score: score, max: maxScore));
    if (submitFails.isNotEmpty) throw submitFails.removeAt(0);
    return NahwStageAnswer.from(answer ?? const <String, dynamic>{});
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
  await tester.tap(f, warnIfMissed: false);
  await _pumps(tester);
}

Finder _k(String key) => find.byKey(ValueKey(key));

Future<void> _open(WidgetTester tester, _Api api, {String? initialStage}) async {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(layoutHost(NahwLessonPage(lessonId: 9, api: api, initialStage: initialStage), scaffold: false, scale: 1));
  await _pumps(tester);
}

/// Practice: answer both (option [a] then [b]), checking each, and open the result.
Future<void> _practice(WidgetTester tester, int a, int b) async {
  await _tap(tester, _k('learn.option.$a'));
  await _tap(tester, _k('nahw.check'));
  await _tap(tester, _k('learn.feedback.action'));
  await _tap(tester, _k('learn.option.$b'));
  await _tap(tester, _k('nahw.check'));
  await _tap(tester, _k('learn.feedback.action'));
}

void main() {
  setUpAll(loadNahwStrings);
  setUp(() {
    AppConfig.lang = 'en';
    Outbox.instance = Outbox(available: () => false);
  });

  group('opening a lesson', () {
    testWidgets('the lesson cannot load: the reason and a retry, and the retry opens it', (tester) async {
      final api = _Api(_lessonJson(0))..loadFails.add(_offline);
      await _open(tester, api);
      expect(find.text('retry'.tr), findsWidgets, reason: 'a failed load is never a blank page');
      expect(find.textContaining('الفَاعِلُ اسمٌ'), findsNothing);
      await _tap(tester, find.text('retry'.tr).first);
      expect(api.loads, 2);
      expect(find.textContaining('الفَاعِلُ اسمٌ مرفوعٌ'), findsWidgets, reason: 'the reading text, every haraka');
      expect(_k('nahw.start'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a lesson that is gone says so in words, not in a code', (tester) async {
      final api = _Api(_lessonJson(0))..loadFails.add(const ApiException(statusCode: 404, message: 'Not Found', code: 'nahw_lesson_not_found'));
      await _open(tester, api);
      expect(find.text('This lesson is not available'), findsOneWidget);
      expect(find.textContaining('nahw_lesson_not_found'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a slow server: the timeout text and a retry', (tester) async {
      final api = _Api(_lessonJson(0))..loadFails.add(TimeoutException('slow'));
      await _open(tester, api);
      expect(find.text(ApiMessages.timeout), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a lesson with nothing to answer is only read: no start button, no broken path', (tester) async {
      for (final exercises in [
        const <Map<String, dynamic>>[],
        [
          {'id': 1, 'kind': 'order', 'stage': 'practice', 'prompt': 'رتّب', 'data': <String, dynamic>{}, 'answer': <String, dynamic>{}},
          {'id': 2, 'kind': 'choose', 'stage': 'test', 'prompt': 'x', 'data': {'options': <String>[]}, 'answer': {'index': 0}},
        ],
      ]) {
        final api = _Api({..._lessonJson(0), 'stages': null, 'exercises': exercises});
        await _open(tester, api);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('الفَاعِلُ اسمٌ مرفوعٌ'), findsWidgets);
        expect(_k('nahw.check'), findsNothing);
        expect(_k('nahw.next'), findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a link to a locked stage does not open it: the lesson starts at its explanation', (tester) async {
      final api = _Api(_lessonJson(0));
      await _open(tester, api, initialStage: 'test');
      expect(_k('nahw.next'), findsNothing, reason: 'no test question before the practice is passed');
      expect(find.text('Question 31'), findsNothing);
      expect(_k('nahw.start'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the student comes back where they stopped: practice after the examples, the test after the practice', (tester) async {
      await _open(tester, _Api(_lessonJson(1)));
      expect(find.text('Question 21'), findsOneWidget);
      expect(_k('nahw.check'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _Api(_lessonJson(2)));
      expect(find.text('Question 31'), findsOneWidget);
      expect(_k('nahw.next'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the practice', () {
    testWidgets('passed: the answers go once, as answered, and the way to the test opens', (tester) async {
      final api = _Api(_lessonJson(1))
        ..answer = {'stage': 'practice', 'score': 2, 'max_score': 2, 'passed': true, 'stage_reached': 2, 'stages': _stages(2, practiceStars: 3)};
      await _open(tester, api);
      await _practice(tester, 0, 0);
      expect(api.submits.length, 1);
      expect(api.submits.single.stage, 'practice');
      expect(api.submits.single.answers, [
        {'exercise_id': 21, 'index': 0},
        {'exercise_id': 22, 'index': 0},
      ]);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('On to the test'), findsOneWidget);
      await _tap(tester, _k('nahw.result.next'));
      expect(find.text('Question 31'), findsOneWidget, reason: 'the test round');
      expect(find.text('The answers show once you finish the test.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('not passed: no way on; "again" starts the stage from its first question with nothing answered, as a new attempt', (tester) async {
      final api = _Api(_lessonJson(1))
        ..answer = {'stage': 'practice', 'score': 0, 'max_score': 2, 'passed': false, 'stage_reached': 1, 'stages': _stages(1)};
      await _open(tester, api);
      await _practice(tester, 1, 1);
      expect(find.text('0%'), findsOneWidget);
      expect(_k('nahw.result.next'), findsNothing, reason: 'the test stays closed under 60 %');
      expect(find.text('On to the test'), findsNothing);
      await _tap(tester, _k('learn.result.replay'));
      expect(find.text('Question 21'), findsOneWidget);
      expect(_k('nahw.feedback'), findsNothing);
      await _tap(tester, _k('nahw.check'));
      expect(_k('nahw.feedback'), findsNothing, reason: 'the old pick is gone: nothing to check yet');
      api.answer = {'stage': 'practice', 'score': 2, 'max_score': 2, 'passed': true, 'stage_reached': 2, 'stages': _stages(2)};
      await _practice(tester, 0, 0);
      expect(api.submits.length, 2);
      expect(api.submits[1].clientId, isNot(api.submits[0].clientId), reason: 'a second try is a second attempt');
      expect(api.submits[1].answers, [
        {'exercise_id': 21, 'index': 0},
        {'exercise_id': 22, 'index': 0},
      ]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the server decides: a result the device counted as passed but the server did not opens nothing', (tester) async {
      final api = _Api(_lessonJson(1))
        ..answer = {
          'stage': 'practice', 'score': 1, 'max_score': 2, 'passed': false, 'stage_reached': 1, 'stages': _stages(1), //
          'results': [
            {'exercise_id': 21, 'kind': 'choose', 'answered': true, 'correct': true, 'expected': {'index': 0}, 'explanation': 'server 21'},
            {'exercise_id': 22, 'kind': 'choose', 'answered': true, 'correct': false, 'expected': {'index': 1}, 'explanation': 'server 22: the content changed'},
          ],
        };
      await _open(tester, api);
      await _practice(tester, 0, 0);
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('100%'), findsNothing);
      expect(_k('nahw.result.next'), findsNothing);
      expect(find.text('server 22: the content changed'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('a result that could not be sent', () {
    testWidgets('offline: the result still shows, and "try again" sends the SAME attempt with the SAME answers', (tester) async {
      final api = _Api(_lessonJson(1))
        ..submitFails.addAll([_offline, TimeoutException('slow')])
        ..answer = {'stage': 'practice', 'score': 1, 'max_score': 2, 'passed': false, 'stage_reached': 1, 'stages': _stages(1)};
      await _open(tester, api);
      await _practice(tester, 0, 1);
      expect(find.text('50%'), findsOneWidget, reason: 'the device graded it: the child is not left waiting');
      expect(_k('learn.result.retry'), findsOneWidget);
      await _tap(tester, _k('learn.result.retry'));
      expect(_k('learn.result.retry'), findsOneWidget, reason: 'a timeout is still not an answer');
      await _tap(tester, _k('learn.result.retry'));
      expect(_k('learn.result.retry'), findsNothing, reason: 'saved');
      expect(api.submits.length, 3);
      expect({for (final s in api.submits) s.clientId}.length, 1, reason: 'one attempt, sent three times: the server counts it once');
      for (final s in api.submits) {
        expect(s.stage, 'practice');
        expect(s.answers, [
          {'exercise_id': 21, 'index': 0},
          {'exercise_id': 22, 'index': 1},
        ]);
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the server refuses it: the reason is shown in words, the answers are still on the page', (tester) async {
      final api = _Api(_lessonJson(1))..submitFails.add(const ApiException(statusCode: 422, message: 'Unprocessable', code: 'nahw_bad_score'));
      await _open(tester, api);
      await _practice(tester, 0, 1);
      expect(find.text('This result could not be saved. Do the exercises again.'), findsOneWidget);
      expect(find.textContaining('nahw_bad_score'), findsNothing);
      expect(_k('nahw.result.21'), findsOneWidget);
      expect(_k('nahw.result.22'), findsOneWidget);
      expect(_k('nahw.result.22.why'), findsOneWidget, reason: 'the wrong answer is open with its explanation');
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the test', () {
    testWidgets('nothing is told during it; at the end the answers go as one test and the lesson is finished', (tester) async {
      final api = _Api(_lessonJson(2))
        ..answer = {
          'stage': 'test', 'score': 2, 'max_score': 2, 'passed': true, 'stage_reached': 3, 'stages': _stages(3), //
          'progress': {'lesson_id': 9, 'best_score': 2, 'max_score': 2, 'attempts': 1, 'completed': true},
          'next_lesson': {'id': 10, 'name': 'المفعول به', 'name_en': 'The object'},
          'points_awarded': 15,
        };
      await _open(tester, api);
      expect(_k('nahw.check'), findsNothing);
      await _tap(tester, _k('nahw.next'));
      expect(find.text('Question 31'), findsOneWidget, reason: 'no answer, no next question');
      await _tap(tester, _k('learn.option.1'));
      expect(_k('nahw.feedback'), findsNothing);
      expect(find.text('why 31'), findsNothing);
      await _tap(tester, _k('nahw.next'));
      expect(find.text('Question 32'), findsOneWidget);
      expect(find.text('Finish the test'), findsOneWidget);
      await _tap(tester, _k('learn.option.0'));
      expect(find.text('why 32'), findsNothing);
      await _tap(tester, _k('nahw.next'));
      expect(api.submits.single.stage, 'test');
      expect(api.submits.single.answers, [
        {'exercise_id': 31, 'index': 1},
        {'exercise_id': 32, 'index': 0},
      ]);
      expect(find.text('100%'), findsOneWidget);
      expect(_k('nahw.result.points'), findsOneWidget, reason: 'the points the server told');
      expect(find.textContaining('The object'), findsWidgets, reason: 'the lesson after this one is offered by its name');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('failed: every wrong answer opens with the right one and why; the lesson is not finished', (tester) async {
      final api = _Api(_lessonJson(2))..answer = {'stage': 'test', 'score': 0, 'max_score': 2, 'passed': false, 'stage_reached': 2, 'stages': _stages(2)};
      await _open(tester, api);
      await _tap(tester, _k('learn.option.0'));
      await _tap(tester, _k('nahw.next'));
      await _tap(tester, _k('learn.option.1'));
      await _tap(tester, _k('nahw.next'));
      expect(find.text('0%'), findsOneWidget);
      expect(_k('nahw.result.31.expected'), findsOneWidget);
      expect(_k('nahw.result.32.expected'), findsOneWidget);
      expect(find.text('why 31'), findsOneWidget);
      expect(find.text('why 32'), findsOneWidget);
      expect(_k('nahw.result.next'), findsNothing);
      expect(find.text('Done: lesson finished'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('no points and no badge are drawn when the server tells none', (tester) async {
      final api = _Api(_lessonJson(2))..answer = {'stage': 'test', 'score': 2, 'max_score': 2, 'passed': true, 'stage_reached': 3, 'stages': _stages(3)};
      await _open(tester, api);
      await _tap(tester, _k('learn.option.1'));
      await _tap(tester, _k('nahw.next'));
      await _tap(tester, _k('learn.option.0'));
      await _tap(tester, _k('nahw.next'));
      expect(_k('nahw.result.points'), findsNothing);
      expect(_k('nahw.result.badge'), findsNothing);
      expect(find.text('Done: lesson finished'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('leaving', () {
    testWidgets('mid-round the page asks first; staying keeps the round; before any answer it does not ask', (tester) async {
      final api = _Api(_lessonJson(1));
      await _open(tester, api);
      await tester.binding.handlePopRoute();
      await _pumps(tester);
      expect(find.textContaining('will be lost'), findsNothing, reason: 'nothing answered, nothing to lose');
      await tester.pumpWidget(const SizedBox());

      await _open(tester, api);
      await _tap(tester, _k('learn.option.0'));
      await _tap(tester, _k('nahw.check'));
      await tester.binding.handlePopRoute();
      await _pumps(tester);
      expect(find.text('Your answers in this stage will be lost. Leave?'), findsOneWidget);
      // stay
      await tester.binding.handlePopRoute();
      await _pumps(tester);
      expect(find.text('Your answers in this stage will be lost. Leave?'), findsNothing);
      expect(_k('nahw.feedback'), findsOneWidget, reason: 'the round is as it was');
      expect(api.submits, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('in Arabic', () {
    testWidgets('the same lesson reads right to left in Arabic words, and grades the same', (tester) async {
      AppConfig.lang = 'ar';
      final api = _Api(_lessonJson(1))
        ..answer = {'stage': 'practice', 'score': 1, 'max_score': 2, 'passed': false, 'stage_reached': 1, 'stages': _stages(1)};
      await _open(tester, api);
      expect(find.text('الفاعل دائماً…'), findsOneWidget);
      expect(find.text('تحقّق'), findsOneWidget);
      expect(Directionality.of(tester.element(_k('nahw.check'))), TextDirection.rtl);
      await _tap(tester, _k('learn.option.1'));
      await _tap(tester, _k('nahw.check'));
      expect(find.textContaining('الإجابة الصحيحة: مرفوع'), findsOneWidget);
      expect(find.textContaining('why 21'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('who sees what', () {
    final levels = NahwLevel.listFrom({
      'levels': [
        {
          'id': 1, 'key': 'beginner', 'title_ar': 'المستوى المبتدئ', 'title_en': 'Beginner', 'total': 2, 'completed': 1, //
          'lessons': [
            {'id': 7, 'level_id': 1, 'title_ar': 'أقسام الكلمة', 'title_en': 'Parts of speech', 'exercise_count': 5, 'progress': {'lesson_id': 7, 'best_score': 6, 'max_score': 8, 'attempts': 2, 'completed': true}},
            {'id': 8, 'level_id': 1, 'title_ar': 'الجملة الاسمية', 'title_en': 'The nominal sentence', 'exercise_count': 5, 'progress': null},
          ],
        },
      ],
    });

    testWidgets('a student opens a lesson with a tap; the row is a button that says where they stand', (tester) async {
      final handle = tester.ensureSemantics();
      final opened = <int>[];
      await tester.pumpWidget(layoutHost(NahwLevelsView(levels: levels, onOpen: (l) => opened.add(l.id)), scale: 1));
      await _pumps(tester, 3);
      expect(tester.getSemantics(_k('nahw.lesson.8')), containsSemantics(isButton: true));
      expect(tester.getSemantics(_k('nahw.lesson.7')).label, contains('Parts of speech'));
      await _tap(tester, _k('nahw.lesson.8'));
      expect(opened, [8]);
      handle.dispose();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a parent reads the same levels and cannot open a lesson', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(layoutHost(NahwLevelsView(levels: levels), scale: 1));
      await _pumps(tester, 3);
      expect(_k('nahw.lesson.7'), findsOneWidget);
      expect(tester.getSemantics(_k('nahw.lesson.8')), isNot(containsSemantics(isButton: true)), reason: 'read only');
      await _tap(tester, _k('nahw.lesson.8'));
      expect(tester.takeException(), isNull);
      handle.dispose();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets("a parent's page of a child: loading, an error with a retry, no lessons, the levels: every window", (tester) async {
      var retried = 0;
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: ParentNahwView(levels: null, error: 'This student is not linked to your account', onRetry: () => retried++)), scale: 1));
      await _pumps(tester, 3);
      expect(find.text('This student is not linked to your account'), findsOneWidget);
      await _tap(tester, find.text('retry'.tr).first);
      expect(retried, 1);
      await tester.pumpWidget(const SizedBox());
      await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: ParentNahwView(levels: null)));
      await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: ParentNahwView(levels: null, error: 'تعذّر الاتصال بالخادم. تحقق من الإنترنت ثم أعد المحاولة.')));
      await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: ParentNahwView(levels: [])));
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ParentNahwView(levels: levels)));
    });

    testWidgets('a guest is asked to sign in or to create an account, and nothing else', (tester) async {
      var signIn = 0, register = 0;
      await tester.pumpWidget(layoutHost(NahwGuestView(onSignIn: () => signIn++, onRegister: () => register++), scale: 1));
      await _pumps(tester, 3);
      expect(_k('nahw.guest'), findsOneWidget);
      expect(find.byKey(const ValueKey('nahw.lesson.7')), findsNothing);
      await _tap(tester, _k('nahw.guest.register'));
      expect((signIn, register), (0, 1));
      await _tap(tester, find.descendant(of: _k('nahw.guest'), matching: find.text('s7q_sign_in'.tr)).first);
      expect(signIn, 1);
      await tester.pumpWidget(const SizedBox());
      await expectNoLayoutErrors(tester, () => NahwGuestView(onSignIn: () {}, onRegister: () {}));
    });
  });

  group('every state of the page fits', () {
    testWidgets('the result with a save error, while saving, and with a long explanation', (tester) async {
      final api = _Api(_lessonJson(1))..submitFails.add(_offline);
      await _open(tester, api);
      await _practice(tester, 0, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in layoutSizes) {
        for (final lang in layoutLangs) {
          AppConfig.lang = lang;
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          final a = _Api(_lessonJson(1))..submitFails.add(_offline);
          await tester.pumpWidget(layoutHost(NahwLessonPage(lessonId: 9, api: a), scaffold: false));
          await _pumps(tester);
          await _practice(tester, 0, 1);
          expect(_k('learn.result.retry'), findsOneWidget, reason: '$size $lang');
          expect(tester.takeException(), isNull, reason: 'the unsaved result at $size in $lang');
          await tester.pumpWidget(const SizedBox());
        }
      }
    });

    testWidgets('the error page and the loading page', (tester) async {
      await expectNoLayoutErrors(tester, () => NahwLessonPage(lessonId: 9, api: _Api(_lessonJson(0))..loadFails.add(_offline)), scaffold: false);
      await expectNoLayoutErrors(
          tester,
          () => NahwLessonPage(
              lessonId: 9, api: _Api(_lessonJson(0))..loadFails.add(const ApiException(statusCode: 404, message: 'x', code: 'nahw_lesson_not_found'))),
          scaffold: false);
    });
  });
}
