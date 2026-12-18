// Sending the model answer (D-2782 – D-2787, F4): the board reads the attempts' key flags, the status card and the tags
// say where it stands, and the send flow walks its 409s (exam not over, review pending) before it reports.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show attemptMarked;
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' show resultStateText;
import 'package:flutter_education_app/features/exams/hub/result/exam_get_result_screen.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart';

const _b = '/api/v1/exam';

Map<String, dynamic> _exam({Map<String, dynamic> settings = const {}, String status = 'closed', String? endsAt}) => {
      'id': 9, 'title': 'Physics', 'course_id': 7, 'status': status, 'ends_at': endsAt, 'results_policy': 'when_published',
      'settings': settings, 'max_score': 20, 'sections': const [],
    };

Map<String, dynamic> _attempt(int id, int student, String state, {double? score, bool review = false, Map<String, dynamic>? flags}) => {
      'id': id, 'student_id': student, 'state': state, 'score': score, 'max_score': 20, 'percentage': score == null ? null : score * 5,
      'passed': score == null ? null : score >= 10, 'needs_review': review, 'flags': flags ?? {},
    };

ResultsBoard _board({Map<String, dynamic> settings = const {}, String status = 'closed', String? endsAt}) => ResultsBoard.fromSources(
      exam: _exam(settings: settings, status: status, endsAt: endsAt),
      attempts: {
        'items': [
          _attempt(1, 11, 'graded', score: 18, flags: {'key_sent': '2026-12-17T10:00:00'}),
          _attempt(2, 12, 'graded', score: 8),
          _attempt(3, 13, 'submitted', review: true, flags: {'key_waiting': '1'}),
        ]
      },
      names: const {11: 'Sara', 12: 'Omar', 13: 'Laila'},
    );

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() => AppConfig.lang = 'en');

  group('the board', () {
    test('reads the key flags per attempt and counts who gets it now and who waits', () {
      final b = _board();
      ResultEntry e(int a) => b.stats.entries.firstWhere((x) => x.attemptId == a);
      expect(e(1).keySent, isTrue);
      expect(e(2).keySent, isFalse);
      expect(e(3).keyWaiting, isTrue);
      expect(b.keyRecipients, 1); // only Omar: Sara has it, Laila waits for her marking
      expect(b.keyWaiting, 1);
      expect(b.keyRelease.sentCount, 1);
      expect(b.keyRelease.total, 3);
      expect(b.keyRelease.statusText, 'Sent to 1 of 3');
    });

    test('exam-wide release says «sent to everyone»; the exam is over when closed or past its end', () {
      expect(_board(settings: {'key_release': {'all': true, 'at': '2026-12-17T10:00:00', 'explain': true}}).keyRelease.all, isTrue);
      expect(_board().examOver, isTrue);
      expect(_board(status: 'published', endsAt: '2999-01-01T00:00:00').examOver, isFalse);
      expect(_board(status: 'published', endsAt: '2020-01-01T00:00:00').examOver, isTrue);
    });
  });

  group('an all-objective exam marked on submit (D-2820)', () {
    // the owner's exam 22: every attempt stays `submitted` / `auto_submitted` with its score
    ResultsBoard mcq({List<Map<String, dynamic>> extra = const [], Map<String, dynamic>? degrees}) => ResultsBoard.fromSources(
          exam: _exam(),
          attempts: {
            'items': [
              {..._attempt(1, 11, 'submitted', score: 18), 'platform': 'online'},
              {..._attempt(2, 12, 'auto_submitted', score: 8), 'platform': 'online'},
              _attempt(3, 13, 'submitted'), // still being marked: no score yet
              ...extra,
            ]
          },
          degrees: degrees,
          names: const {11: 'Sara', 12: 'Omar', 13: 'Laila', 14: 'Hana'},
        );

    test('submitted rows with a score are graded: statistics, key recipients and the per-student key', () {
      final b = mcq();
      ResultEntry e(int a) => b.stats.entries.firstWhere((x) => x.attemptId == a);
      expect(e(1).graded, isTrue);
      expect(e(2).graded, isTrue);
      expect(e(3).open, isTrue);
      expect(b.stats.graded, 2);
      expect(b.stats.average, 65);
      expect(b.stats.highest, 90);
      expect(b.stats.lowest, 40);
      expect(b.keyRecipients, 2);
      expect(attemptKeyOffered(e(1)), isTrue);
      expect(attemptKeyOffered(e(3)), isFalse);
    });

    test('a paper attempt still needs `graded`; a marked attempt is not replaced by an imported total', () {
      final b = mcq(
        extra: [{..._attempt(4, 14, 'submitted', score: 12), 'platform': 'paper'}],
        degrees: {
          'items': [
            {'student_id': 11, 'score': 5, 'max_score': 20},
          ]
        },
      );
      ResultEntry e(int sid) => b.stats.entries.firstWhere((x) => x.studentId == sid);
      expect(e(14).open, isTrue);
      expect(e(11).imported, isFalse);
      expect(e(11).score, 18);
    });

    test('a proctoring flag holds a scored attempt only on a high-stakes exam (results_visibility.held_attempt_ids)', () {
      ResultsBoard flagged(bool highStakes, {bool cleared = false}) => ResultsBoard.fromSources(
            exam: {..._exam(), 'high_stakes': highStakes},
            attempts: {
              'items': [
                {..._attempt(1, 11, 'submitted', score: 15, review: true, flags: {'integrity_review': true, if (cleared) 'integrity_cleared': true}), 'platform': 'web'},
                _attempt(2, 12, 'submitted', review: true), // an open answer: no score, held everywhere
              ]
            },
            names: const {11: 'Sara', 12: 'Omar'},
          );
      ResultEntry e(ResultsBoard b, int a) => b.stats.entries.firstWhere((x) => x.attemptId == a);
      expect(e(flagged(false), 1).graded, isTrue);
      expect(e(flagged(false), 2).open, isTrue);
      expect(e(flagged(true), 1).open, isTrue);
      expect(e(flagged(true, cleared: true), 1).graded, isTrue);
    });

    test('helper and the student header follow the same rule', () {
      expect(attemptMarked('submitted', 10), isTrue);
      expect(attemptMarked('auto_submitted', 0), isTrue);
      expect(attemptMarked('submitted', null), isFalse);
      expect(attemptMarked('submitted', 10, platform: 'paper'), isFalse);
      expect(attemptMarked('graded', 10, platform: 'paper'), isTrue);
      expect(attemptMarked('in_progress', 10), isFalse);
      expect(resultStateText('submitted', score: 10), 'Graded');
      expect(resultStateText('submitted'), 'Submitted');
      expect(resultStateText('submitted', score: 10, needsReview: true), 'Submitted · waiting for marking');
    });
  });

  group('plain widgets', () {
    testWidgets('the card says not sent / sent, offers withdraw and the preview only when wired', (tester) async {
      Future<void> pump(Widget w) async {
        await tester.pumpWidget(layoutHost(w));
        await tester.pump(const Duration(milliseconds: 100));
      }

      await pump(KeyStatusCard(state: const KeyReleaseState(), canSend: true, onSendAll: () {}, onPreview: () {}));
      expect(find.text('Not sent'), findsOneWidget);
      expect(find.byKey(const ValueKey('result.key.send')), findsOneWidget);
      expect(find.byKey(const ValueKey('result.key.withdraw')), findsNothing);
      expect(find.byKey(const ValueKey('result.key.preview')), findsOneWidget);

      await pump(KeyStatusCard(state: const KeyReleaseState(sentCount: 2, total: 5), canSend: true, onSendAll: () {}, onWithdraw: () {}));
      expect(find.text('Sent to 2 of 5'), findsOneWidget);
      expect(find.byKey(const ValueKey('result.key.withdraw')), findsOneWidget);
      expect(find.byKey(const ValueKey('result.key.preview')), findsNothing);

      await pump(KeyStatusCard(state: const KeyReleaseState(all: true), onWithdraw: () {}, onSendAll: () {}));
      expect(find.byKey(const ValueKey('result.key.send')), findsNothing);

      var closed = 0;
      await pump(KeyStatusCard(state: const KeyReleaseState(), examOver: false, onSendAll: () {}, onCloseNow: () => closed++));
      expect(find.byKey(const ValueKey('result.key.notOver')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('result.key.closeNow')));
      expect(closed, 1);

      var resent = 0;
      await pump(KeyStatusCard(state: const KeyReleaseState(sentCount: 1), mailFailed: true, onResend: () => resent++, onWithdraw: () {}));
      await tester.tap(find.byKey(const ValueKey('result.key.resend')));
      expect(resent, 1);
    });

    testWidgets('the students list tags «sent» and «waiting for marking»', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(layoutHost(SingleChildScrollView(
          child: ResultBoardView(board: _board(), wide: true, callbacks: ResultBoardCallbacks(onSendKey: () {})))));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const ValueKey('result.tag.keySent')), findsOneWidget);
      expect(find.byKey(const ValueKey('result.tag.keyWaiting')), findsOneWidget);
      expect(find.byKey(const ValueKey('result.key.card')), findsOneWidget);
    });

    testWidgets('the confirm sheet answers with the explain switch', (tester) async {
      KeySendChoice? got;
      await tester.pumpWidget(layoutHost(Builder(
          builder: (c) => TextButton(
              onPressed: () async => got = await Navigator.of(c).push<KeySendChoice>(MaterialPageRoute(builder: (_) => Scaffold(body: KeySendSheet(title: 'Sara', count: 1, single: true)))),
              child: const Text('go')))));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('keysend.preview')), findsNothing); // no preview hook wired
      await tester.tap(find.byKey(const ValueKey('keysend.explain')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('keysend.confirm')));
      await tester.pumpAndSettle();
      expect(got?.explain, isFalse);
    });
  });

  group('the flow', () {
    testWidgets('not over → «End the exam now» closes it and sends again; the outcome is reported', (tester) async {
      var sends = 0;
      final fake = FakeApi({
        'POST $_b/exams/9/answer-key/send': (_) => ++sends == 1
            ? const FakeResponse(409, {'detail': {'code': 'exam_not_over', 'open_attempts': 2, 'ends_at': '2999-01-01T00:00:00'}})
            : {'sent': 2, 'waiting': 1, 'already': 0, 'skipped': [], 'notified': 2, 'mail': {'configured': true, 'delivered': true, 'guests': 0}},
        'POST $_b/exams/9/close': (_) => {'status': 'closed'},
      }, latency: const Duration(milliseconds: 1))
        ..install();
      addTearDown(fake.uninstall);
      KeyFlowResult? out;
      await tester.pumpWidget(layoutHost(Builder(
          builder: (c) => TextButton(
              onPressed: () async => out = await runKeySend(c, examId: 9, api: ExamAnswerKeyApi(), authoring: ExamAuthoringApi(), all: true),
              child: const Text('go')))));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('2 students are still answering'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('keynotover.close')));
      await tester.pumpAndSettle();
      expect(out?.sent, isTrue);
      expect(out?.outcome?.sent, 2);
      expect(out?.outcome?.waiting, 1);
      expect(fake.calls.map((c) => c.key), ['POST $_b/exams/9/answer-key/send', 'POST $_b/exams/9/close', 'POST $_b/exams/9/answer-key/send']);
    });

    testWidgets('review pending → «reviewed ones only» sends again with graded_only', (tester) async {
      final bodies = <Object?>[];
      final fake = FakeApi({
        'POST $_b/exams/9/answer-key/send': (o) {
          bodies.add(o.data);
          return bodies.length == 1
              ? const FakeResponse(409, {'detail': {'code': 'review_pending', 'open_answers': 3, 'open_items': 0}})
              : {'sent': 4, 'waiting': 0, 'already': 0, 'skipped': [], 'notified': 4, 'mail': {'configured': false, 'delivered': false, 'guests': 0}};
        },
      }, latency: const Duration(milliseconds: 1))
        ..install();
      addTearDown(fake.uninstall);
      KeyFlowResult? out;
      await tester.pumpWidget(layoutHost(Builder(
          builder: (c) => TextButton(
              onPressed: () async => out = await runKeySend(c, examId: 9, api: ExamAnswerKeyApi(), authoring: ExamAuthoringApi(), all: true),
              child: const Text('go')))));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('publish.reviewedOnly')));
      await tester.pumpAndSettle();
      expect(out?.sent, isTrue);
      expect(out?.outcome?.mailFailed, isFalse); // not configured is not a failure
      expect(bodies.length, 2);
      expect((bodies[1] as Map)['graded_only'], isTrue);
    });
  });
}
