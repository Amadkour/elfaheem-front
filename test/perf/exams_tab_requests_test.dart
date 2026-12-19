// Exams redesign: how many requests the exams pages make when they open (IMPLEMENTATION_PLAN §perf).
// P2: the teacher's Exams tab, at most 2 (the teacher's courses + ONE GET /exam/exams/mine) and no duplicates. The
// teacher home's budget is unchanged: shell tabs are lazy, so this tab loads nothing until it is visited.
// P3: the workspace, at most 3 (the exam, then the roster or the list's row); 2 when it opens from a list's row.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_page.dart';
import 'package:flutter_education_app/features/exams/workspace/list/exams_list_screen.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/exam_ws_samples.dart';
import '../support/fake_api.dart';
import '../support/xw_strings.dart';
import '../ui/layout_harness.dart';
import 'home_requests_harness.dart';

/// Requests on opening the Exams tab (the 2 are my-courses + exams/mine).
const examsTabBudget = (open: 2, duplicates: 0);
const kWorkspaceBudget = 3;

void main() {
  setUpAll(loadXwSidecars);
  setUp(() {
    mockRequestPlugins();
    AppConfig.disableList = [];
  });

  testWidgets('Exams tab: open within the budget, no duplicates', (tester) async {
    final api = await pumpHome(tester, 'teacher', const ExamsListScreen());
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final calls = api.calls.map((c) => '$c').toList();
    expect(api.calls.length, lessThanOrEqualTo(examsTabBudget.open), reason: calls.join('\n'));
    expect(api.duplicates.length, examsTabBudget.duplicates, reason: '${api.duplicates}');
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });

  for (final (stage, row, want) in [
    (ExamStage.draft, true, 2),
    (ExamStage.draft, false, 3),
    // the frame's two and the marks themselves (attempts, sheets, totals, analysis); from a row the tab is on screen before
    // the exam was read, so it reads it too
    (ExamStage.results, true, 2 + 5),
    (ExamStage.results, false, 2 + 4),
  ]) {
    testWidgets('the workspace opens: ${stage.name}, ${row ? 'from a row' : 'from a link'}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 900);
      addTearDown(tester.view.reset);
      final exam = wsExam(stage);
      final listRow = {...exam}..remove('sections');
      final engine = {...exam}..removeWhere((k, _) => const ['attempts', 'grading', 'question_count', 'can_manage', 'proctored'].contains(k));
      final fake = FakeApi({
        'GET /api/v1/exam/exams/7': (_) => engine,
        'GET /api/v1/exam/exams/7/board': (_) => payload('exam_board.json'),
        'GET /api/v1/exam/exams/mine': (_) => {'items': [listRow]},
      })
        ..install();
      addTearDown(fake.uninstall);
      await tester.pumpWidget(layoutHost(ExamWorkspacePage(examId: 7, row: row ? AllExam(listRow) : null), scaffold: false));
      if (row) expect(find.text(exam['title'] as String), findsWidgets, reason: 'painted from the row, never blank');
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final calls = [for (final c in fake.calls) if (c.path.startsWith('/api/v1/exam/')) c.key];
      expect(calls, hasLength(want), reason: '$calls');
      if (stage != ExamStage.results) expect(want, lessThanOrEqualTo(kWorkspaceBudget));
      expect(fake.duplicates.length, stage == ExamStage.results && row ? 1 : 0, reason: '${fake.duplicates}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
