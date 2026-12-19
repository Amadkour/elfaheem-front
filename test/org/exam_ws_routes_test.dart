// Exams redesign: every way in leads to the exam's one page (ws_open.dart) while `exam.workspace` is on and to today's
// screens while it is off, and the page has a body, and an opener for every sheet (frame/ws_registry.dart).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_notice.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart' show HubAction;
import 'package:flutter_education_app/features/exams/workspace/frame/ws_registry.dart';
import 'package:flutter_education_app/features/exams/workspace/paper/paper_students_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/scheduled_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_education_app/utils/web_entry_route.dart';
import 'package:flutter_test/flutter_test.dart';

class _Pushed extends NavigatorObserver {
  final names = <String?>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => names.add(route.settings.name);
}

class _Open implements OpenExamWorkspace {
  _Open(this.openExamId, this.openRoute);
  @override
  final int openExamId;
  @override
  final Route<dynamic>? openRoute;
  WsTab? shown;
  @override
  Future<void> show(WsTab? tab) async => shown = tab;
}

final now = DateTime.utc(2026, 12, 18, 10);

ExamWsContext ws({bool paper = false, bool printed = false, bool draft = false, int startsIn = -1}) => ExamWsContext.fake(now: now, printed: printed, raw: {
      'id': 7,
      'title': 'x',
      'status': draft ? 'draft' : 'published',
      'question_count': 3,
      'starts_at': now.add(Duration(hours: startsIn)).toIso8601String(),
      'ends_at': now.add(const Duration(hours: 3)).toIso8601String(),
      'settings': {if (paper) 'mode': 'offline'},
    });

void main() {
  setUp(() => AppConfig.disableList = []);
  tearDown(() => AppConfig.disableList = []);

  test('the address of an exam says its tab and round, and reads back', () {
    expect(examWorkspacePath(7), '/exams/7');
    expect(examWorkspacePath(7, tab: WsTab.grading, round: 2), '/exams/7?tab=grading&round=2');
    for (final tab in WsTab.values) {
      expect(examLinkTab(examWorkspacePath(7, tab: tab)), tab);
    }
    expect(examLinkTab('/exams/7?tab=nope'), isNull);
    expect(examLinkRound('/exams/7?tab=results&round=3'), 3);
    expect(examLinkRound('/exams/7'), isNull);
    expect(kWebTabPages['/exams'], 'exams');
  });

  test('the hub steps have their tab', () {
    expect(wsTabForStep(HubAction.publish), WsTab.questions);
    expect(wsTabForStep(HubAction.correct), WsTab.grading);
    expect(wsTabForStep(HubAction.getResult), WsTab.results);
  });

  test('every sheet a tab may ask for has an opener', () {
    expect(WsSheet.values.where((s) => !wsSheets.containsKey(s)), isEmpty);
  });

  test('the students tab draws the body of its stage', () {
    expect(wsBodyOf(WsTab.students, ws(draft: true)), isA<WsScheduledTab>());
    expect(wsBodyOf(WsTab.students, ws(startsIn: 1)), isA<WsScheduledTab>());
    expect(wsBodyOf(WsTab.students, ws()), isA<LiveStudentsTab>());
    expect(wsBodyOf(WsTab.students, ws(paper: true)), isA<PaperStudentsTab>());
    for (final t in const [WsTab.questions, WsTab.grading, WsTab.results]) {
      expect(wsBodyOf(t, ws()).tab, t);
    }
  });

  group('a tapped notice', () {
    final nav = GlobalKey<NavigatorState>();
    Future<String?> tap(WidgetTester t, Future<void> Function(NavigatorState) open) async {
      final seen = _Pushed();
      await t.pumpWidget(MaterialApp(navigatorKey: nav, navigatorObservers: [seen], home: const SizedBox()));
      open(nav.currentState!).ignore();
      final name = seen.names.last;
      await t.pumpWidget(const SizedBox()); // the pushed page is never built
      return name;
    }

    testWidgets('a finished scan opens the grading tab', (t) async {
      expect(await tap(t, (n) => examNoticeBatchDone(n, ExamNotice(kind: 'x', examId: 7))), '/exams/7?tab=grading');
    });

    testWidgets('a finished grade review opens the results tab', (t) async {
      expect(await tap(t, (n) => examNoticeMarkSession(n, ExamNotice(kind: 'x', examId: 7))), '/exams/7?tab=results');
    });

    testWidgets("with the switch off it opens today's results page", (t) async {
      AppConfig.disableList = ['exam.workspace'];
      expect(await tap(t, (n) => examNoticeMarkSession(n, ExamNotice(kind: 'x', examId: 7))), '/exam-results');
    });
  });

  testWidgets('a flow that ends goes back to the open page of its exam', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, home: const SizedBox()));
    final page = MaterialPageRoute<void>(builder: (_) => const Text('page'));
    nav.currentState!.push(page).ignore();
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Text('flow'))).ignore();
    await t.pumpAndSettle();
    final open = _Open(7, page);
    openExamWorkspaces.add(open);
    addTearDown(() => openExamWorkspaces.remove(open));
    await openExamWorkspace(t.element(find.text('flow')), examId: 7, tab: WsTab.results, reuse: true);
    await t.pumpAndSettle();
    expect(find.text('page'), findsOneWidget);
    expect(open.shown, WsTab.results);
  });
}
