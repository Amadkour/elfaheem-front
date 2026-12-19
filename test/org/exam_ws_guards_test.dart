// Exams redesign P0: one case per server rule of DESIGN.md §3b (ws_guards.dart), so the screens draw an action
// disabled with its reason instead of meeting the 409.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show ReopenPreview, kExamPauseFeatureKey;
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_strings.dart';

final now = DateTime.utc(2026, 12, 18, 10);
String iso(Duration d) => now.add(d).toIso8601String().replaceAll('Z', '');

ExamWsGuards guards({
  String status = 'published',
  bool paper = false,
  Duration? starts,
  Duration? ends,
  bool ended = true,
  int open = 0,
  bool degrees = true,
  bool published = false,
  bool keyAll = false,
  bool paused = false,
  int sitting = 0,
  int round = 1,
}) =>
    ExamWsGuards(
      ExamWsFacts.fromJson({
        'id': 1,
        'title': 'x',
        'status': status,
        'question_count': 5,
        'current_round': round,
        if (starts != null) 'starts_at': iso(starts),
        if (ends != null) 'ends_at': iso(ends),
        if (published) 'results_published_at': iso(const Duration(hours: -1)),
        if (paused) 'paused': {'at': iso(const Duration(minutes: -3))},
        'attempts': {'total': 5, 'by_state': {'in_progress': sitting}},
        'grading': {'ended': ended, 'state': open > 0 ? 'in_progress' : 'corrected', 'submitted': 5, 'answers_open': open, 'has_degrees': degrees, 'results_published': published},
        'settings': {
          if (paper) 'mode': 'offline',
          if (keyAll) 'key_release': {'all': true, 'at': iso(Duration.zero)},
        },
      }),
      now: now,
    );

ExamWsGuards live({bool paper = false, bool paused = false, bool keyAll = false}) => guards(
    starts: const Duration(minutes: -20), ends: const Duration(minutes: 30), ended: false, degrees: false, sitting: 3, paper: paper, paused: paused, keyAll: keyAll);

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  test('key send while the exam runs → exam_not_over («بعد انتهاء الاختبار»)', () {
    final g = live().canSendKey();
    expect(g.allowed, isFalse);
    expect(g.code, 'exam_not_over');
    expect(g.fix, WsFix.waitForEnd);
    expect(g.reasonAr, isNotEmpty);
    expect(g.reasonEn, isNot(g.reasonAr));
    // still somebody answering after the end time
    expect(guards(status: 'closed', sitting: 2).canSendKey().code, 'exam_not_over');
  });

  test('key send to all with marks open → allowed, graded_only (one student: plain)', () {
    final g = guards(status: 'closed', open: 2);
    expect(g.canSendKey().allowed, isTrue);
    expect(g.canSendKey().gradedOnly, isTrue);
    expect(g.canSendKey(toOne: true).gradedOnly, isFalse);
    expect(guards(status: 'closed').canSendKey().gradedOnly, isFalse);
  });

  test('key send to all publishes the results: said only while unpublished', () {
    expect(guards(status: 'closed').keySendPublishes, isTrue);
    expect(guards(status: 'closed', published: true).keySendPublishes, isFalse);
  });

  test('key out → key_released on reopen-continue, retry / unlock, extend, timing, unpublish', () {
    final g = guards(status: 'closed', published: true, keyAll: true);
    const preview = ReopenPreview(status: 'closed', ended: true, canContinue: false, continueBlock: 'key_released', keyReleased: true);
    for (final r in [g.canReopenContinue(preview), g.canUnlockRetry(), g.canUnpublish()]) {
      expect(r.code, 'key_released');
      expect(r.fix, WsFix.withdrawKey);
    }
    final running = live(keyAll: true);
    expect(running.canExtend().code, 'key_released');
    expect(running.canEditTiming().code, 'key_released');
    // the new round stays open
    expect(g.canReopenNewRound(preview).allowed, isTrue);
  });

  test('an earlier round while the current runs → confirm the leak (round_running)', () {
    final g = guards(round: 2, starts: const Duration(minutes: -10), ends: const Duration(minutes: 30), ended: false);
    final r = g.canSendRoundKey(round: 1);
    expect(r.allowed, isTrue);
    expect(r.needsConfirm, isTrue);
    expect(r.code, 'round_running');
    expect(guards(status: 'closed', round: 2).canSendRoundKey(round: 1).needsConfirm, isFalse);
  });

  test('pause / extend a paper exam → paper_exam', () {
    final g = guards(paper: true, starts: const Duration(minutes: -10), ended: false, degrees: false);
    expect(g.canPause().code, 'paper_exam');
    expect(g.canExtend().code, 'paper_exam');
  });

  test('timing while paused → exam_paused («بعد الاستئناف»), resume as the fix', () {
    final g = live(paused: true);
    for (final r in [g.canExtend(), g.canEditTiming(), g.canEditStart()]) {
      expect(r.code, 'exam_paused');
      expect(r.fix, WsFix.resume);
    }
    expect(g.canPause().allowed, isFalse);
    expect(g.canResume().allowed, isTrue);
    expect(live().canResume().allowed, isFalse);
    expect(live().canPause().allowed, isTrue);
  });

  test('pause switched off → hidden reason', () {
    AppConfig.disableList = [kExamPauseFeatureKey];
    expect(live().canPause().code, 'feature_disabled');
  });

  test('start time once open → exam_started; before the start → allowed («افتحه الآن»)', () {
    expect(live().canEditStart().code, 'exam_started');
    expect(guards(starts: const Duration(days: 1), ends: const Duration(days: 1, hours: 1), ended: false, degrees: false).canEditStart().allowed, isTrue);
  });

  test('publish with marks open → review_pending; «انشر المصحَّحين الآن» passes with graded_only', () {
    final g = guards(status: 'closed', open: 3);
    expect(g.canPublish().code, 'review_pending');
    expect(g.canPublish().fix, WsFix.publishGradedOnly);
    final only = g.canPublish(gradedOnly: true);
    expect(only.allowed, isTrue);
    expect(only.gradedOnly, isTrue);
    expect(guards(status: 'closed', published: true).canPublish().allowed, isFalse);
  });

  test('reopen only when closed → exam_published while open', () {
    expect(live().canReopen().code, 'exam_published');
    expect(live().canReopen().fix, WsFix.endExam);
    expect(guards(status: 'closed').canReopen().allowed, isTrue);
    const ok = ReopenPreview(status: 'closed', ended: true);
    expect(guards(status: 'closed').canReopenContinue(ok).allowed, isTrue);
  });

  test('delete only a draft; otherwise archive', () {
    expect(guards(status: 'draft', degrees: false).canDelete().allowed, isTrue);
    final r = guards(status: 'closed').canDelete();
    expect(r.allowed, isFalse);
    expect(r.fix, WsFix.archive);
  });

  test('a refusal that still came back reads the same', () {
    expect(Guard.fromCode('key_released')!.fix, WsFix.withdrawKey);
    expect(Guard.fromCode('round_running')!.needsConfirm, isTrue);
    expect(Guard.fromCode('review_items_open')!.code, 'review_items_open');
    expect(Guard.fromCode('something_else'), isNull);
  });

  test('the stage the guards see', () {
    expect(live().stage, ExamStage.live);
    expect(live(paused: true).stage, ExamStage.paused);
  });

  test('ended by hand before its time: «جارٍ» shows when it was ended, not the planned close', () {
    String? line(String? closedAt) => examSteps(
            ExamWsFacts.fromJson({
              'id': 1,
              'title': 'x',
              'status': 'closed',
              'question_count': 5,
              'starts_at': iso(const Duration(hours: -3)),
              'ends_at': iso(const Duration(hours: 2)),
              'grading': {'ended': true, 'state': 'corrected', 'submitted': 5, 'has_degrees': true},
              'settings': {'closed_at': ?closedAt},
            }),
            now: now)[2]
        .line;
    final planned = line(null), byHand = line(iso(const Duration(hours: -1)));
    expect(planned, isNotNull);
    expect(byHand, isNotNull);
    expect(byHand, isNot(planned));
  });
}
