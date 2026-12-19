// The workspace page: a refresh asked for during a load reads again, a grading assistant never sees the manager's page,
// and a paper exam is ended from ⋯ (with its confirm).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_page.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart' show openExamWorkspaces;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_actions.dart' show openLiveSheet;
import 'package:flutter_test/flutter_test.dart';

import '../support/exam_ws_samples.dart';
import '../support/fake_api.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _base = '/api/v1/exam/exams/7';

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    mockRequestPlugins();
    AppConfig.disableList = [];
    AppConfig.lang = 'ar';
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Map<String, dynamic> bare(Map<String, dynamic> e) => {...e}..removeWhere((k, _) => const ['attempts', 'grading', 'can_manage', 'proctored'].contains(k));

  testWidgets('a refresh asked for while loading reads the exam again', (tester) async {
    var title = 'قبل';
    final exam = wsExam(ExamStage.draft);
    final fake = FakeApi({
      'GET $_base': (_) => {...exam, 'title': title},
      'GET $_base/board': (_) => const {'items': []},
      'GET /api/v1/exam/exams/mine': (_) => {'items': [exam]},
    })
      ..install();
    addTearDown(fake.uninstall);
    await tester.pumpWidget(layoutHost(const ExamWorkspacePage(examId: 7), scaffold: false));
    await tester.pump(const Duration(milliseconds: 150));     // the exam is read, its roster is on the way
    title = 'بعد';
    unawaited(openExamWorkspaces.single.show(null));
    await settle(tester);
    expect(find.text('بعد'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('no row and no word from the exam: no manager actions, the grading tab', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(tester.view.reset);
    final fake = FakeApi({
      'GET $_base': (_) => bare(wsExam(ExamStage.results)),
      'GET /api/v1/exam/exams/mine': (_) => const {'items': []},
    }, latency: Duration.zero)
      ..install();
    addTearDown(fake.uninstall);
    await tester.pumpWidget(layoutHost(const ExamWorkspacePage(examId: 7), scaffold: false));
    await settle(tester);
    expect(find.byKey(const ValueKey('xw.tab.grading')), findsOneWidget);
    expect(find.text(xw('xw_settings')), findsNothing);
    expect(find.byKey(const ValueKey('xw.header.more')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the exam says who reads it and its counts: the list is not asked, an assistant gets no manager actions', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(tester.view.reset);
    final fake = FakeApi({'GET $_base': (_) => {...wsExam(ExamStage.grading), 'can_manage': false}}, latency: Duration.zero)..install();
    addTearDown(fake.uninstall);
    await tester.pumpWidget(layoutHost(const ExamWorkspacePage(examId: 7), scaffold: false));
    await settle(tester);
    expect(find.byKey(const ValueKey('xw.tab.grading')), findsOneWidget);
    expect(find.byKey(const ValueKey('xw.header.more')), findsNothing);
    expect([for (final c in fake.calls) c.path], isNot(contains('/api/v1/exam/exams/mine')));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a paper exam: ⋯ asks, then closes it; archiving an open one leads there too', (tester) async {
    final log = <String>[];
    final fake = FakeApi({
      'POST $_base/close': (_) => {...wsExam(ExamStage.sat, paper: true), 'close': {'submitted': 0}},
    }, latency: Duration.zero)
      ..install();
    addTearDown(fake.uninstall);
    final ws = wsSample(ExamStage.printing, paper: true, log: log);
    late BuildContext ctx;
    await tester.pumpWidget(layoutHost(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    await runWsAction(ctx, ws, WsAction.archive);
    await runWsAction(ctx, ws, WsAction.end);
    expect(log, ['sheet:end', 'sheet:end']);
    unawaited(openLiveSheet(ctx, ws, WsSheet.end));
    await settle(tester);
    expect(find.text(xw('xw_fix_end_paper_ask')), findsOneWidget);
    expect(fake.calls, isEmpty);
    await tester.tap(find.text(xw('xw_p4_end')).last);
    await settle(tester);
    expect([for (final c in fake.calls) c.key], ['POST $_base/close']);
    expect(log.last, 'refresh');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
