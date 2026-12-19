// Exams redesign P3: the workspace frame at every stage (header, stepper, now card, tabs, body), the scheduled and the
// questions tabs, and the send sheet, at 320 × 640 and 1400 × 900, Arabic and English, text × 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/publish_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/window_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/frame/ws_page.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/questions/questions_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/exam_ws_samples.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _long = 'اختبار الوحدة الثانية في الدوال الأسية واللوغاريتمية وتطبيقاتها للصف الثالث الثانوي';

Widget _view(ExamStage s, {WsTab? tab, bool paper = false, bool empty = false}) {
  final ws = wsSample(s, paper: paper, title: _long, empty: empty);
  return ExamWorkspaceView(ws: ws, tab: tab ?? examFirstTab(ws.stage), onTab: (_) {}, onAction: (_) {}, onBack: () {});
}

void main() {
  setUpAll(loadXwSidecars);
  tearDown(() => AppConfig.lang = 'ar');

  for (final s in ExamStage.values) {
    final paper = s == ExamStage.printing || s == ExamStage.sat;
    testWidgets('stage ${s.name}', (tester) async {
      expect(wsSample(s, paper: paper).stage, s, reason: 'the sample stands on its stage');
      await expectNoLayoutErrors(tester, () => _view(s, paper: paper));
    });
  }

  testWidgets('a draft without questions, and every other tab of a draft', (tester) async {
    await expectNoLayoutErrors(tester, () => _view(ExamStage.draft, empty: true));
    for (final t in [WsTab.students, WsTab.grading, WsTab.results]) {
      await expectNoLayoutErrors(tester, () => _view(ExamStage.draft, tab: t));
    }
  });

  testWidgets('questions of a sent exam are read-only', (tester) async {
    await expectNoLayoutErrors(tester, () => _view(ExamStage.scheduled, tab: WsTab.questions));
  });

  testWidgets('the send sheet and «غيّر الموعد»', (tester) async {
    final view = wsExamView(wsExam(ExamStage.draft))!;
    await expectNoLayoutErrors(tester, () => WsPublishSheet(view: view, students: 34, now: wsNow, onSend: (_) async => null), act: (t) async {
      final plans = find.byKey(const ValueKey('create.when.scheduled'));
      if (plans.evaluate().isNotEmpty) await t.tap(plans);
    });
    await expectNoLayoutErrors(
        tester,
        () => WsWindowSheet(
            title: 'غيّر الموعد', confirmLabel: 'احفظ الموعد', start: wsNow, end: wsNow.add(const Duration(hours: 2)), now: wsNow, onSave: (_, _) async => null));
  });
}
