// Exams redesign P0: the workspace's stage, steps, tabs and actions (ws_state.dart) for every stage, online and
// paper, plus the board payload (ws_api.dart) and the tab contract's fake context (ws_tab.dart).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_page.dart' show wsFactsOf;
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_strings.dart';

final now = DateTime.utc(2026, 12, 18, 10);
String iso(Duration d) => now.add(d).toIso8601String().replaceAll('Z', '');

Map<String, dynamic> exam({
  String status = 'published',
  bool paper = false,
  Duration? starts,
  Duration? ends,
  Map<String, dynamic>? grading,
  bool published = false,
  Map<String, dynamic>? keyRelease,
  Map<String, dynamic>? paused,
  int questions = 10,
  int inProgress = 0,
  int total = 0,
}) =>
    {
      'id': 7,
      'title': 'الدوال الأسية',
      'status': status,
      'question_count': questions,
      if (starts != null) 'starts_at': iso(starts),
      if (ends != null) 'ends_at': iso(ends),
      'grading': ?grading,
      if (published) 'results_published_at': iso(const Duration(hours: -1)),
      'paused': ?paused,
      'attempts': {'total': total, 'by_state': {'in_progress': inProgress}},
      'settings': {
        if (paper) 'mode': 'offline',
        'key_release': ?keyRelease,
      },
    };

Map<String, dynamic> g({bool ended = true, String state = 'waiting', int submitted = 5, int open = 0, int papers = 0, bool degrees = false, bool pub = false}) => {
      'ended': ended,
      'state': state,
      'submitted': submitted,
      'answers_open': open,
      'papers': papers,
      'has_degrees': degrees,
      'results_published': pub,
    };

ExamWsFacts f(Map<String, dynamic> raw, {bool printed = false}) => ExamWsFacts.fromJson(raw, printed: printed);
ExamStage st(Map<String, dynamic> raw, {bool printed = false}) => examStageOf(f(raw, printed: printed), now: now);

/// «ملف جاهز»: the exam is a file; [paper] = written on paper, else answered in the app.
Map<String, dynamic> fileExam({bool paper = false, List<String>? modes}) => {
      ...exam(starts: const Duration(hours: -1), ends: const Duration(hours: 1)),
      'settings': {'mode': paper ? 'offline' : 'online', 'paper_file': {'name': 'f.pdf'}},
      if (modes != null) 'sections': [for (final m in modes) {'id': 1, 'mode': m, 'questions': const []}],
    };

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    AppConfig.lang = 'ar';
    AppConfig.disableList = [];
  });

  group('online stages', () {
    test('draft: send is the primary, questions open first, delete in ⋯', () {
      final x = f(exam(status: 'draft'));
      expect(examStageOf(x, now: now), ExamStage.draft);
      expect(examPrimary(x, now: now), WsAction.publish);
      expect(examSecondary(x, now: now), isNull);
      expect(examFirstTab(ExamStage.draft), WsTab.questions);
      expect(examStateButton(ExamStage.draft), WsAction.preview);
      expect(examMenu(x), [WsAction.duplicate, WsAction.printPaper, WsAction.preview, WsAction.delete]);
      expect(examFirstTab(ExamStage.draft), WsTab.questions);
      expect(examTabDimmed(WsTab.grading, ExamStage.draft), isTrue);
      expect(examTabDimmed(WsTab.questions, ExamStage.draft), isFalse);
    });

    test('a draft without questions asks for questions first', () {
      expect(examPrimary(f(exam(status: 'draft', questions: 0)), now: now), WsAction.addQuestions);
      expect(examNowText(f(exam(status: 'draft', questions: 0)), now: now), xw('xw_now_draft_empty'));
    });

    test('scheduled: preview, copy link, the students tab, the opening time on step 2', () {
      final raw = exam(starts: const Duration(days: 1), ends: const Duration(days: 1, hours: 1), grading: g(ended: false));
      final x = f(raw);
      expect(examStageOf(x, now: now), ExamStage.scheduled);
      expect(examPrimary(x, now: now), WsAction.preview);
      expect(examStateButton(ExamStage.scheduled), WsAction.copyLink);
      expect(examFirstTab(ExamStage.scheduled), WsTab.students);
      final s = examSteps(x, now: now);
      expect(s.map((e) => e.state), [WsStepState.done, WsStepState.current, WsStepState.todo, WsStepState.todo, WsStepState.todo]);
      expect(s[1].line, startsWith('يفتح'));
      expect(examMenu(x), contains(WsAction.archive));
      expect(examMenu(x), isNot(contains(WsAction.delete)));
    });

    test('live: no primary (the control bar), step 3 says how long it has run', () {
      final x = f(exam(starts: const Duration(minutes: -23), ends: const Duration(minutes: 22), grading: g(ended: false), inProgress: 24));
      expect(examStageOf(x, now: now), ExamStage.live);
      expect(examPrimary(x, now: now), isNull);
      expect(examSecondary(x, now: now), isNull);
      expect(examStateButton(ExamStage.live), isNull);
      final s = examSteps(x, now: now);
      expect(s[2].state, WsStepState.current);
      expect(s[2].line, 'منذ ٢٣ دقيقة');
      expect(examTabDimmed(WsTab.results, ExamStage.live), isTrue);
      expect(examTabHint(WsTab.grading, ExamStage.live), xw('xw_hint_grading_after_end'));
    });

    test('an exam without a start time skips «مجدول» as done, with no line', () {
      final s = examSteps(f(exam(ends: const Duration(hours: 1), grading: g(ended: false))), now: now);
      expect(s[1].state, WsStepState.done);
      expect(s[1].line, isNull);
    });

    test('paused: stays on جارٍ with «متوقف مؤقتًا», resume is the one control', () {
      final x = f(exam(starts: const Duration(minutes: -10), ends: const Duration(minutes: 30), grading: g(ended: false), paused: {'at': iso(const Duration(minutes: -3))}));
      expect(examStageOf(x, now: now), ExamStage.paused);
      expect(examPrimary(x, now: now), WsAction.resume);
      final s = examSteps(x, now: now);
      expect(s[2].label, xw('xw_step_live'));
      expect(s[2].line, xw('xw_line_paused'));
    });

    test('grading: answers waiting → review; the grading tab opens first', () {
      final x = f(exam(status: 'closed', grading: g(open: 12)));
      expect(examStageOf(x, now: now), ExamStage.grading);
      expect(examPrimary(x, now: now), WsAction.reviewAnswers);
      expect(examFirstTab(ExamStage.grading), WsTab.grading);
      expect(examSteps(x, now: now)[3].line, contains('١٢'));
    });

    test('results, not published: publish + send the model answer', () {
      final x = f(exam(status: 'closed', grading: g(state: 'corrected', degrees: true)));
      expect(examStageOf(x, now: now), ExamStage.results);
      expect(examPrimary(x, now: now), WsAction.publishResults);
      expect(examSecondary(x, now: now), WsAction.sendKey);
      expect(examStateButton(ExamStage.results), WsAction.export);
      expect(examFirstTab(ExamStage.results), WsTab.results);
    });

    test('results published, key not sent: the key becomes the primary, no secondary', () {
      final x = f(exam(status: 'closed', published: true, grading: g(state: 'corrected', degrees: true, pub: true)));
      expect(examStageOf(x, now: now), ExamStage.results);
      expect(examPrimary(x, now: now), WsAction.sendKey);
      expect(examSecondary(x, now: now), isNull);
    });

    test('finished: key sent → reopen is the secondary only; every step done', () {
      final x = f(exam(status: 'closed', published: true, grading: g(state: 'corrected', degrees: true, pub: true), keyRelease: {'all': true, 'at': iso(Duration.zero)}));
      expect(examStageOf(x, now: now), ExamStage.finished);
      expect(examPrimary(x, now: now), isNull);
      expect(examSecondary(x, now: now), WsAction.reopen);
      expect(examSteps(x, now: now).every((s) => s.state == WsStepState.done), isTrue);
    });

    test('a send to all published the results: finished, never back to «انشر»', () {
      final x = f(exam(status: 'closed', grading: g(state: 'corrected', degrees: true), keyRelease: {'all': true, 'at': iso(Duration.zero)}));
      expect(x.resultsVisible, isTrue);
      expect(examStageOf(x, now: now), ExamStage.finished);
    });

    test('with key sending switched off, published results are finished', () {
      AppConfig.disableList = [kExamKeySendFeatureKey];
      expect(st(exam(status: 'closed', published: true, grading: g(state: 'corrected', degrees: true, pub: true))), ExamStage.finished);
    });

    test('nobody answered: finished', () {
      expect(st(exam(status: 'closed', grading: g(submitted: 0))), ExamStage.finished);
    });

    test('an older server without grading: results until published', () {
      expect(st(exam(status: 'closed', total: 3)), ExamStage.results);
      expect(st(exam(status: 'closed', total: 0, published: true)), ExamStage.finished);
    });

    test('archived: finished, ⋯ offers neither archive nor delete', () {
      final x = f(exam(status: 'archived', grading: g(state: 'corrected', degrees: true, pub: true)));
      expect(examStageOf(x, now: now), ExamStage.finished);
      expect(examMenu(x), isNot(anyOf(contains(WsAction.archive), contains(WsAction.delete))));
      expect(examSecondary(x, now: now), isNull);
    });
  });

  group('paper stages', () {
    test('draft paper: «جهّزه للطباعة»', () {
      expect(examPrimary(f(exam(status: 'draft', paper: true)), now: now), WsAction.preparePrint);
    });

    test('not printed → print; printed before the date → scan; both on step 2', () {
      final raw = exam(paper: true, starts: const Duration(days: 2), grading: g(ended: false, submitted: 0));
      expect(st(raw), ExamStage.printing);
      expect(examPrimary(f(raw), now: now), WsAction.print);
      expect(examPrimary(f(raw, printed: true), now: now), WsAction.scanPapers);
      expect(examStepIndex(ExamStage.printing), 1);
      expect(examStateButton(ExamStage.printing), WsAction.print);
      expect(examSteps(f(raw), now: now)[1].label, xw('xw_step_print'));
    });

    test('printed and the date passed, nothing scanned → sat (أُدّي)', () {
      final raw = exam(paper: true, starts: const Duration(hours: -2), grading: g(ended: false, submitted: 0));
      expect(st(raw, printed: true), ExamStage.sat);
      expect(examPrimary(f(raw, printed: true), now: now), WsAction.scanPapers);
      expect(examTabHint(WsTab.grading, ExamStage.sat), isNull);
      expect(examTabDimmed(WsTab.results, ExamStage.sat), isTrue);
      expect(st(exam(paper: true, status: 'closed', grading: g(submitted: 0))), ExamStage.sat);
    });

    test('papers scanned → grading, even before the end', () {
      expect(st(exam(paper: true, grading: g(ended: false, papers: 30, state: 'in_progress', submitted: 0))), ExamStage.grading);
    });

    test('graded paper: results, then finished (no key step for paper)', () {
      expect(st(exam(paper: true, status: 'closed', grading: g(state: 'corrected', degrees: true, papers: 30))), ExamStage.results);
      expect(st(exam(paper: true, status: 'closed', published: true, grading: g(state: 'corrected', degrees: true, papers: 30, pub: true))),
          ExamStage.finished);
    });

    test('the five labels never change with the state', () {
      final online = examStepLabels(paper: false);
      for (final raw in [exam(status: 'draft'), exam(status: 'closed', grading: g(open: 2)), exam(status: 'closed', grading: g(state: 'corrected', degrees: true))]) {
        expect(examSteps(f(raw), now: now).map((s) => s.label), online);
      }
      expect(examStepLabels(paper: true)[2], xw('xw_step_sat'));
    });
  });

  group('board payload', () {
    final board = ExamBoard.fromJson({
      'exam_id': 7,
      'round': 1,
      'items': [
        {'student_id': 1, 'name': 'ليلى', 'state': 'not_started', 'ready': null},
        {'student_id': 2, 'name': 'سارة', 'state': 'locked', 'attempt_id': 11, 'answered': 7, 'total': 20, 'flags_count': 2, 'lock_reason': 'left'},
        {'student_id': 3, 'name': 'يوسف', 'state': 'sitting', 'attempt_id': 12, 'answered': 16, 'total': 20, 'ready': true},
        {'student_id': 4, 'name': 'مريم', 'state': 'submitted', 'attempt_id': 13, 'answered': 20, 'total': 20, 'ready': false, 'key_sent_at': '2026-12-18T09:00:00'},
        {'student_id': 5, 'name': 'عمر', 'state': 'graded', 'attempt_id': 14, 'answered': 20, 'total': 20},
      ],
      'counts': {'all': 5},
    });

    test('rows parse; counts add up', () {
      final c = board.counts;
      expect(c.all, 5);
      expect(c.sitting + c.paused + c.handedIn + c.notStarted + c.locked, c.all);
      expect(c.ready + c.notReady + c.notChecked, c.all);
      expect(c.locked, 1);
      expect(c.flagged, 1);
      expect(board.rows[2].progress, closeTo(.8, 1e-9));
      expect(board.rows[3].keySentAt, isNotNull);
      expect(board.serverCounts['all'], 5);
    });

    test('locked students first', () {
      expect(board.ordered.first.studentId, 2);
      expect(board.ordered.last.state, BoardState.notStarted);
    });

    test('remind body', () {
      expect(remindBody(RemindWho.notReady), {'who': 'not_ready'});
      expect(remindBody(RemindWho.notStarted, studentIds: [1, 2]), {'who': 'not_started', 'student_ids': [1, 2]});
    });

    test("P1's recorded board payload parses and matches the server's counts", () {
      final j = jsonDecode(File('test/fixtures/payloads/exam_board.json').readAsStringSync()) as Map<String, dynamic>;
      final b = ExamBoard.fromJson(j['payload'] as Map<String, dynamic>);
      expect(b.rows, isNotEmpty);
      final c = b.counts;
      expect(c.all, b.serverCounts['total']);
      expect(c.sitting, b.serverCounts['sitting']);
      expect(c.locked, b.serverCounts['locked']);
      expect(c.notStarted, b.serverCounts['not_started']);
      expect(c.graded, b.serverCounts['graded']);
      expect(c.notChecked, b.serverCounts['unchecked']);
      expect(c.sitting + c.paused + c.handedIn + c.notStarted + c.locked, c.all);
      expect(b.ordered.first.state, BoardState.locked);
      expect(b.totalQuestions, greaterThan(0));
    });

    test("P1's recorded student exams list parses", () {
      final j = jsonDecode(File('test/fixtures/payloads/student_exams_all.json').readAsStringSync()) as Map<String, dynamic>;
      expect(StudentExamsAll.fromJson(j['payload'] as Map<String, dynamic>).items, isNotEmpty);
      expect(RemindOutcome.fromJson({'who': 'not_ready', 'sent': 3, 'capped': true}).capped, isTrue);
    });
  });

  test('the fake tab context records what a tab asks for', () async {
    final ws = ExamWsContext.fake(raw: exam(status: 'closed', grading: g(open: 3)), now: now);
    expect(ws.stage, ExamStage.grading);
    expect(ws.paperMode, isFalse);
    await ws.openSheet(WsSheet.sendKey);
    ws.openStudent(12);
    ws.openTab!(WsTab.results);
    await ws.refresh();
    expect(ws.log, ['sheet:sendKey', 'student:12', 'tab:results', 'refresh']);
  });

  group('review fixes', () {
    setUpAll(loadXwSidecars);
    test('an exam file taken in the app is live, with its controls; on paper it prints', () {
      final app = f(fileExam());
      expect(app.paper, isFalse);
      expect(examStageOf(app, now: now), ExamStage.live);
      final g = ExamWsGuards(app, now: now);
      expect([g.canPause().allowed, g.canExtend().allowed], [true, true]);
      expect(examMenu(app), isNot(contains(WsAction.end)), reason: 'its control bar ends it');
      expect(st(fileExam(paper: true)), ExamStage.printing);
    });
    test('the sections decide like the server: all on paper, or not', () {
      expect(f(fileExam(modes: ['paper'])).paper, isTrue);
      expect(f(fileExam(paper: true, modes: ['paper', 'online'])).paper, isFalse);
    });
    test('a paper exam without an end can be ended', () {
      final x = f(exam(paper: true));
      expect(examMenu(x), contains(WsAction.end));
      expect(ExamWsGuards(x, now: now).canEnd().allowed, isTrue);
      expect(examMenu(f(exam(paper: true, status: 'closed'))), isNot(contains(WsAction.end)));
    });
    test('who manages: the exam says it, else the row, else nobody is taken for the manager', () {
      final closed = {...exam(status: 'closed'), 'course_id': 3}..remove('grading');
      final unknown = wsFactsOf(closed, null)!;
      expect(unknown.exam.canManage, isFalse);
      expect(examStageOf(unknown, now: now), ExamStage.grading);
      expect(examFirstTab(examStageOf(unknown, now: now)), WsTab.grading);
      expect(wsFactsOf({...closed, 'can_manage': true, 'grading': g()}, null)!.exam.canManage, isTrue);
      expect(wsFactsOf({...closed, 'can_manage': false, 'grading': g()}, {...closed, 'can_manage': true})!.exam.canManage, isFalse);
      expect(wsFactsOf(closed, {...closed, 'can_manage': true, 'grading': g()})!.unsure, isFalse);
      expect(wsFactsOf({...closed, 'status': 'draft'}, null)!.exam.canManage, isTrue, reason: 'only a manager reads a draft');
    });
  });
}
