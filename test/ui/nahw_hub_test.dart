// Hubs U5: the grammar path (stage, locks, test, doors), the level test and the review of weak rules, which the SERVER
// grades (a lost answer is sent again with its token, a dead token offers a new set, no verdict is never "wrong"), the
// role labels cut from the lesson's own text, and the layout on a phone and a desktop in both languages.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/hubs/nahw_hub.dart';
import 'package:flutter_education_app/features/nahw/nahw_api.dart';
import 'package:flutter_education_app/features/nahw/nahw_home_parts.dart';
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/nahw/nahw_path_views.dart';
import 'package:flutter_education_app/features/nahw/nahw_review_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_roles.dart';
import 'package:flutter_education_app/features/nahw/nahw_session.dart';
import 'package:flutter_education_app/features/nahw/nahw_tab.dart';
import 'package:flutter_education_app/features/nahw/nahw_test_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/hubs_u2_demo.dart' show asStudent, bodyOf;
import 'layout_harness.dart';
import 'nahw_hub_demo.dart';

const _offline = ApiException(statusCode: 0, message: 'offline', type: ApiErrorType.network);

Future<void> _pumps(WidgetTester tester, [int n = 8]) async {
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

Finder _k(String key) => find.byKey(ValueKey(key));

Future<void> _open(WidgetTester tester, Widget page) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(layoutHost(page, scaffold: false));
  await _pumps(tester);
}

/// Answers the three demo questions of a round.
Future<void> _answerAll(WidgetTester tester) async {
  await _tap(tester, find.text('التشبيه'));
  await _tap(tester, _k('nahw.next'));
  await _tap(tester, _k('nahw.fix.2.word.3'));
  await _tap(tester, _k('nahw.fix.2.option.2'));
  await _tap(tester, _k('nahw.next'));
  await _tap(tester, find.text('True'));
  await _tap(tester, _k('nahw.next'));
}

NahwPathLevel _level() => NahwPath.fromJson(nahwPathJson()).levels[1];

void main() {
  setUp(() {
    loadNahwStrings();
    AppConfig.lang = 'en';
    AppConfig.setDisableList(const []);
    SharedPreferences.setMockInitialValues({});
  });

  group('roles', () {
    test('only what the text says about a quoted word', () {
      final w = 'عَادَ العُمَّالُ مِنَ المَصْنَعِ'.split(' ');
      expect(nahwNoteRoles(w, '«المَصْنَعِ» اسم مجرور بـ«مِنْ» وعلامة جره الكسرة.'), {3: 'اسم مجرور'});
      expect(nahwNoteRoles(const ['كَتَبْتُ', 'بِالقَلَمِ'], '«القَلَمِ» اسم مجرور بالباء.'), {1: 'اسم مجرور'});
      expect(nahwNoteRoles(w, 'الاسم بعد «مِنْ» مجرور.'), isEmpty);
      expect(nahwNoteRoles(const ['قلم', 'قلم'], '«قلم» فاعل'), isEmpty, reason: 'which of the two is not told');
    });

    test('a question that carries its sentence', () {
      final s = nahwSplitPrompt('ما معنى الكاف في هذه الجملة؟\nالعِلْمُ كَالنُّورِ')!;
      expect(s.words, ['العِلْمُ', 'كَالنُّورِ']);
      expect(nahwSplitPrompt('أي كلمة حرف جر؟'), isNull);
    });
  });

  group('rows', () {
    final draw = NahwHubDraw.from(nahwDrawJson())!;
    test('a question missing from the results has no verdict; equal numbers stay apart', () {
      final r = nahwHubRows(draw.questions, NahwHubResult.fromJson(nahwResultJson(score: 1, changed: true)));
      expect([for (final x in r.results) x.graded], [true, true, false]);
      expect([for (final x in r.exercises) x.id], [1, 2, 3]);
      expect(r.exercises[1].answer['correct'], 'الفَصْلِ');
      expect(nahwHubRows(draw.questions, NahwHubResult.fromJson(nahwResultJson()), leave: {0}).exercises.map((e) => e.id), [2, 3]);
    });

    test('a question the student hid is left out, never wrong', () {
      final json = nahwResultJson(score: 1);
      (json['results'] as List)[1]['excluded'] = true;
      final r = nahwHubRows(draw.questions, NahwHubResult.fromJson(json), leave: {1, 2});
      expect([for (final x in r.results) (x.exerciseId, x.leftOut, x.graded)], [(1, false, true), (2, true, false)]);
    });

    test('a hidden exercise leaves the lesson', () {
      final l = NahwLesson.from(nahwJarrLesson());
      expect(l.without({204}).exercises.map((e) => e.id), [203, 205]);
      expect(l.without({204}).extras.mistakes.length, 2);
    });
  });

  group('path', () {
    test('what opens a level, and the names of the middle years', () {
      final p = NahwPath.fromJson(nahwPathJson());
      expect(nahwLockWhy(p, p.levels[1]), isNull);
      expect(nahwLockWhy(p, p.levels[2]), contains('Intermediate'));
      AppConfig.lang = 'ar';
      expect((nahwBandName('middle', country: 'EG'), nahwBandName('middle', country: 'SA')), ('الإعدادية', 'المتوسطة'));
    });

    testWidgets('locks say why, the test opens, the doors follow the switches', (tester) async {
      final hub = FakeNahwHub();
      await _open(tester, NahwTab(hubApi: hub));
      expect(hub.bands, [null]);
      expect(_k('nahw.level.2'), findsOneWidget);
      expect(_k('nahw.level.3'), findsNothing, reason: 'not of the stage');
      expect(_k('nahw.door.review'), findsOneWidget);
      await _tap(tester, find.text('Every level'));
      expect(_k('nahw.level.3.locked'), findsOneWidget);
      expect(_k('nahw.level.3.test'), findsNothing);
      await _tap(tester, _k('nahw.lesson.30'));
      expect(find.byType(NahwLessonPage), findsNothing);
      await _tap(tester, _k('nahw.level.2.test'));
      expect(find.byType(NahwTestPage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('switched off: no test row, no review, no games, no teachers', (tester) async {
      AppConfig.setDisableList(const ['nahw.tests', 'nahw.review', 'student_tab_games', 'student_tab_teachers']);
      await _open(tester, NahwTab(hubApi: FakeNahwHub()));
      for (final k in ['nahw.level.2.test', 'nahw.door.review', 'nahw.door.games', 'nahw.door.teachers']) {
        expect(_k(k), findsNothing, reason: k);
      }
      expect(_k('nahw.level.2'), findsOneWidget);
    });

    testWidgets('the stage is asked of the server and remembered', (tester) async {
      final hub = FakeNahwHub();
      await _open(tester, NahwTab(hubApi: hub));
      await _tap(tester, _k('nahw.stage'));
      await _tap(tester, _k('nahw.stage.middle'));
      await _tap(tester, _k('nahw.stage.go'));
      expect(hub.bands, [null, 'middle']);
      await tester.pumpWidget(const SizedBox());
      final again = FakeNahwHub();
      await _open(tester, NahwTab(hubApi: again));
      expect(again.bands, ['middle']);
    });

    testWidgets('an error offers a retry', (tester) async {
      final hub = FakeNahwHub()..fails.add(_offline);
      await _open(tester, NahwTab(hubApi: hub));
      expect(_k('nahw.level.2'), findsNothing);
      await _tap(tester, find.text('Retry'));
      expect(_k('nahw.level.2'), findsOneWidget);
    });
  });

  group('level test', () {
    testWidgets('a pass opens the next level; a lost answer goes again with the same token', (tester) async {
      final hub = FakeNahwHub();
      await _open(tester, NahwTestPage(level: _level(), band: 'primary', api: hub));
      await _tap(tester, _k('nahw.test.start'));
      hub.fails.add(_offline);
      final before = NahwBus.revision.value;
      await _answerAll(tester);
      expect(_k('nahw.result.card'), findsNothing);
      await _tap(tester, _k('nahw.next'));
      expect([for (final s in hub.submits) s.token], ['t1', 't1']);
      expect(hub.submits.last.answers, [
        {'key': 'nahw_exercise:120', 'index': 0},
        {'key': 'nahw_exercise:121', 'wrong_index': 3, 'correct': 'الفَصْلِ'},
        {'key': 'game_item:120', 'index': 0},
      ]);
      expect(_k('nahw.result.card'), findsOneWidget);
      expect(find.textContaining('Advanced'), findsWidgets);
      expect(NahwBus.revision.value, before + 1, reason: 'the path behind it loads again');
    });

    testWidgets('not passed: the right answer and why, again, and no verdict is not wrong', (tester) async {
      final hub = FakeNahwHub()..result = nahwResultJson(score: 1, changed: true);
      await _open(tester, NahwTestPage(level: _level(), api: hub, onReview: () {}));
      await _tap(tester, _k('nahw.test.start'));
      await _answerAll(tester);
      expect(find.text('nh_test_failed'.tr), findsOneWidget);
      expect(find.textContaining('nh_no_verdict'.tr), findsOneWidget);
      expect(_k('nahw.test.review'), findsOneWidget);
      if (_k('nahw.result.2.why').evaluate().isEmpty) await _tap(tester, _k('nahw.result.2.toggle'));
      expect(_k('nahw.result.2.expected'), findsOneWidget);
      expect(_k('nahw.result.2.why'), findsOneWidget);
      await _tap(tester, find.text('nh_test_again'.tr));
      expect(hub.draws, 2);
    });

    testWidgets('a question hidden during the test: the report first, no answer for it, drawn as left out', (tester) async {
      mockRequestPlugins();
      final student = await asStudent();
      final sent = <Object?>[];
      final api = FakeApi({
        'POST /api/v1/me/question-reports': (o) {
          sent.add(bodyOf(o)['ref']);
          return {'source': 'nahw_exercise', 'ref': '121', 'refs': ['121'], 'hidden': true};
        },
      }, latency: Duration.zero)
        ..install();
      addTearDown(api.uninstall);
      final result = nahwResultJson(score: 1)..['max_score'] = 2;
      (result['results'] as List)[1].addAll({'excluded': true, 'answered': false, 'correct': false});
      (result['results'] as List)[2]['correct'] = false;
      final hub = FakeNahwHub()..result = result;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 2400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(student(layoutHost(NahwTestPage(level: _level(), api: hub), scaffold: false)));
      await _pumps(tester);
      await _tap(tester, _k('nahw.test.start'));
      await _tap(tester, find.text('التشبيه'));
      await _tap(tester, _k('nahw.next'));
      // an answer already chosen goes with it
      await _tap(tester, _k('nahw.fix.2.word.3'));
      await _tap(tester, _k('nahw.fix.2.option.2'));
      await _tap(tester, _k('nahw.hide'));
      await _tap(tester, _k('hide_question_typo'));
      await _tap(tester, _k('hide_question_send'));
      await _tap(tester, _k('hide_question_close'));
      expect(sent, ['121']);
      await _tap(tester, find.text('True'));
      await _tap(tester, _k('nahw.next'));
      expect([for (final a in hub.submits.single.answers) a['key']], ['nahw_exercise:120', 'game_item:120']);
      expect(find.textContaining('nh_left_out'.tr), findsOneWidget);
      expect(_k('nahw.result.2.expected'), findsNothing);
      expect(tester.widget<NahwResultCard>(find.byType(NahwResultCard)).max, 2, reason: "the server's total");
      await _tap(tester, _k('nahw.result.2.toggle'));
      expect(find.text('nh_left_out_why'.tr), findsOneWidget);
      expect(_k('nahw.result.2.hide'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('a dead token offers a new test', (tester) async {
      final hub = FakeNahwHub();
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      await _tap(tester, _k('nahw.test.start'));
      hub.fails.add(const ApiException(statusCode: 409, message: 'x', type: ApiErrorType.unknown, code: 'nahw_draw_expired'));
      await _answerAll(tester);
      await _tap(tester, find.text('nh_test_new'.tr));
      expect(hub.draws, 2);
      expect(find.text('التشبيه'), findsOneWidget);
    });

    testWidgets('every question skipped is not sent', (tester) async {
      final hub = FakeNahwHub();
      await _open(tester, NahwTestPage(level: _level(), api: hub));
      await _tap(tester, _k('nahw.test.start'));
      for (var i = 0; i < 3; i++) {
        await _tap(tester, _k('nahw.skip'));
      }
      expect(hub.submits, isEmpty);
      expect(find.text('nh_answer_one'.tr), findsOneWidget);
    });

    testWidgets('switched off', (tester) async {
      AppConfig.setDisableList(const ['nahw.tests']);
      await _open(tester, NahwTestPage(level: _level(), api: FakeNahwHub()));
      expect(find.byType(NahwOffView), findsOneWidget);
    });
  });

  group('review', () {
    testWidgets('the weak rules, one practised alone, then the rest', (tester) async {
      final hub = FakeNahwHub()..result = nahwResultJson(review: true, left: 1);
      await _open(tester, NahwReviewPage(api: hub));
      expect(hub.rules, isEmpty, reason: 'no question is drawn for the list');
      await _tap(tester, _k('nahw.review.fail.go'));
      expect(hub.rules, ['fail']);
      await _answerAll(tester);
      expect(hub.submits.single.token, 'r1');
      await _tap(tester, _k('nahw.result.next'));
      expect(hub.rules, ['fail', null]);
    });

    testWidgets('nothing due', (tester) async {
      await _open(tester, NahwReviewPage(api: FakeNahwHub(emptyReview: true)));
      expect(find.text('nh_rev_empty'.tr), findsOneWidget);
    });
  });

  test('points: drawn only when the server tells them', () {
    expect(NahwStageAnswer.from(const {'stage_reached': 2}).points, 0);
    expect(NahwStageAnswer.from(const {'stage_reached': 2, 'points_awarded': 5}).points, 5);
  });

  group('layout', () {
    testWidgets('home, every level', (tester) async {
      final p = NahwPath.fromJson(nahwPathJson());
      await expectNoLayoutErrors(
        tester,
        () => NahwLevelsView(
          levels: nahwLevelsOf(p), path: p, hero: true, mine: false, onMine: (_) {}, onOpen: (_) {}, onTest: (_) {}, //
          stage: NahwStageButton(name: nahwBandName('middle'), onTap: () {}),
          doors: NahwDoors(review: p.review, onReview: () {}, onGames: () {}, onTeachers: () {}),
        ),
      );
    });

    testWidgets('stage tiles, review, test intro, reading', (tester) async {
      final p = NahwPath.fromJson(nahwPathJson());
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: NahwStageChoices(bands: p.bands, value: 'primary', mine: 'primary', onChanged: (_) {})));
      await expectNoLayoutErrors(tester, () => NahwReviewView(review: NahwReview.fromJson(nahwReviewJson()), onStart: ([_]) {}));
      await expectNoLayoutErrors(tester, () => NahwTestIntro(level: _level(), hero: nahwTestHero(_level()), error: 'x', onStart: () {}));
      await expectNoLayoutErrors(tester, () => NahwReadingView(lesson: NahwLesson.from(nahwJarrLesson()), onStart: () {}));
    });

    testWidgets('a round and its result', (tester) async {
      for (final r in [nahwResultJson(), nahwResultJson(score: 1, changed: true)]) {
        await expectNoLayoutErrors(tester, () => NahwTestPage(level: _level(), api: FakeNahwHub()..result = r), scaffold: false, act: (t) async {
          await _tap(t, _k('nahw.test.start'));
          await _tap(t, find.text('التشبيه'));
          await _tap(t, _k('nahw.next'));
          await _tap(t, _k('nahw.skip'));
          await _tap(t, _k('nahw.skip'));
        });
      }
    });
  });
}
