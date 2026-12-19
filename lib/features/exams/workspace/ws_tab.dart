// The tab slot contract of the exam workspace (exams redesign P0): P3 – P8 build their tabs and sheets against
// [ExamWsContext] without the frame; P3's `frame/ws_page.dart` makes the real context and P9 mounts the bodies.
//
//   class MyTab extends WsTabBody {
//     const MyTab();
//     @override WsTab get tab => WsTab.grading;
//     @override Widget build(BuildContext context, ExamWsContext ws) => …   // ws.facts, ws.stage, ws.guards,
//   }                                                                       // ws.refresh(), ws.openStudent(aid),
//                                                                           // ws.openSheet(WsSheet.sendKey), ws.openTab(…)
//
//   tests:  final ws = ExamWsContext.fake(raw: {...}, now: …);  pump MyTab().build(ctx, ws);  expect(ws.log, ['sheet:sendKey'])
//
// Rules for a tab body: it reads no provider and owns its own loading (an `AppListSkeleton` in the tab's shape, an
// `AppErrorState` with «أعد المحاولة», `EngineResult.unavailable` → the legacy entry); it never pushes a full page
// except the question editor, the paper designer and one student's paper (DESIGN §1.1); after a change it calls
// `refresh()` so the header, stepper and now card follow. [paperMode] is the flag P5 reads to put the scan queue first.
library;

import 'package:flutter/widgets.dart';

import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show KeyReleaseState;
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';

/// The sheets and pushed pages a tab may ask the frame to open (the frame owns them, so two tabs never open the same
/// flow two ways).
enum WsSheet {
  publish, // draft «أرسله للطلاب»: الآن / في موعد (P3)
  publishResults, // «انشر النتائج» + notify parents (P6)
  sendKey, // T09 (P6)
  withdrawKey, // P6
  reopen, // T11 (P6)
  pause, // T05 control bar (P4)
  resume, // T05b (P4)
  end, // «إنهاء الاختبار» (P4)
  extend, // «مدّ الوقت» for everyone (P4)
  settings, // T14, pushed (P3)
  proctorReport, // T12, pushed (P4)
  preview, // «معاينة كطالب»
  print, // the print / deliver flow (P7)
  scan, // «صوّر الأوراق» (P5 / P7)
  export, // the Export Studio over what the results table shows (P6)
  gradeOtherWays, // «طرق أخرى لإدخال الدرجات» (P5)
}

/// What a tab body gets from the workspace.
class ExamWsContext {
  ExamWsContext({
    required this.facts,
    required this.refresh,
    required this.openStudent,
    required this.openSheet,
    this.openTab,
    this.round,
    this.now,
  })  : stage = examStageOf(facts, now: now),
        guards = ExamWsGuards(facts, now: now);

  /// A context for tests: every callback is recorded in [log] (`refresh`, `student:<aid>`, `sheet:<name>`, `tab:<name>`).
  factory ExamWsContext.fake({
    Map<String, dynamic>? raw,
    ExamWsFacts? facts,
    KeyReleaseState? key,
    bool printed = false,
    int? missingAnswers,
    int? round,
    DateTime? now,
    List<String>? log,
  }) {
    final l = log ?? <String>[];
    final f = facts ??
        ExamWsFacts(AllExam(raw ?? const {'id': 1, 'title': 'Exam', 'status': 'draft'}),
            key: key, printed: printed, missingAnswers: missingAnswers);
    return ExamWsContext(
      facts: f,
      round: round,
      now: now,
      refresh: () async => l.add('refresh'),
      openStudent: (aid) => l.add('student:$aid'),
      openSheet: (s) async => l.add('sheet:${s.name}'),
      openTab: (t) => l.add('tab:${t.name}'),
    ).._log = l;
  }

  final ExamWsFacts facts;
  final ExamStage stage;
  final ExamWsGuards guards;

  /// Re-read the exam (and the open tab's data): call after any change.
  final Future<void> Function() refresh;

  /// Push one student's paper (T08) for attempt [attemptId].
  final void Function(int attemptId) openStudent;

  /// Open a sheet / pushed page the frame owns; completes when it closes.
  final Future<void> Function(WsSheet sheet) openSheet;

  /// Switch to another tab (e.g. the live note «راجع وافتح» → التصحيح); null in a context without tabs.
  final void Function(WsTab tab)? openTab;

  /// The round the results / board show; null = the current one.
  final int? round;

  /// The clock decisions use (tests pin it); null = now.
  final DateTime? now;

  List<String> _log = const [];

  /// The recorded calls of a [ExamWsContext.fake] context (empty otherwise).
  List<String> get log => _log;

  int get examId => facts.id;

  /// Paper or an exam file: the scan queue leads the grading tab, no pause / extend.
  bool get paperMode => facts.paper;
}

/// One tab's body. Plain: everything comes from [ExamWsContext]; the frame decides when it is built (lazily).
abstract class WsTabBody {
  const WsTabBody();

  /// The tab this body fills.
  WsTab get tab;

  /// The tab's count beside its label (e.g. students 62); null = none.
  int? badge(ExamWsContext ws) => null;

  Widget build(BuildContext context, ExamWsContext ws);

  /// The now card this tab's package owns, drawn above the tabs while the exam is in this tab's stage; null = the
  /// frame's default sentence (`examNowText`).
  Widget? nowCard(BuildContext context, ExamWsContext ws) => null;
}
