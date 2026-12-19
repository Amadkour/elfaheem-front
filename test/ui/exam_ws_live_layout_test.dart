// Exams redesign P4: the live control bar, the live Students tab and their sheets lay out at 320 × 640 and 1400 × 900,
// Arabic and English, text × 1.3 — 62 students, nobody sitting, all locked, paused, the key out, read-only, empty.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/attempt_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_bar.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_board.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_student_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_live_sample.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

const _keyOut = Guard.no('key_released', 'xw_why_key_released', fix: WsFix.withdrawKey);
const _paused = Guard.no('exam_paused', 'xw_why_paused', fix: WsFix.resume);

Widget _page(ExamBoard b, {ExamStage stage = ExamStage.live, Guard guard = const Guard.ok(), bool readOnly = false, LiveFilter filter = LiveFilter.all, DateTime? ends}) {
  final paused = stage == ExamStage.paused;
  return ListView(padding: const EdgeInsets.all(16), children: [
    LiveControlBarView(
      counts: b.counts,
      endsAt: ends ?? xwNow.add(const Duration(minutes: 22, seconds: 14)),
      paused: paused,
      pausedAt: paused ? xwNow.subtract(const Duration(minutes: 3)) : null,
      now: () => xwNow,
      canExtend: paused ? _paused : const Guard.ok(),
      readOnly: readOnly,
      onPause: () async {},
      onResume: () async {},
      onExtend: () async {},
      onEnd: () async {},
    ),
    const SizedBox(height: 16),
    LiveStudentsView(
      board: b,
      stage: stage,
      endsAt: xwNow.add(const Duration(minutes: 22)),
      filter: filter,
      onFilter: (_) {},
      guard: guard,
      onRow: (_) {},
      onUnlock: readOnly ? null : (_) async {},
      onReport: readOnly ? null : () {},
      onPick: () {},
      onGrade: () {},
      onSettings: readOnly ? null : () {},
      onWithdraw: () {},
    ),
  ]);
}

void main() {
  setUpAll(loadXwSidecars);
  tearDown(() => AppConfig.lang = 'ar');

  final full = ExamBoard.fromJson(xwBoard());
  testWidgets('62 students', (t) => expectNoLayoutErrors(t, () => _page(full)));
  testWidgets('paused', (t) => expectNoLayoutErrors(t, () => _page(ExamBoard.fromJson(xwBoard(paused: true)), stage: ExamStage.paused)));
  testWidgets('nobody sitting, days left',
      (t) => expectNoLayoutErrors(t, () => _page(ExamBoard.fromJson(xwBoard(rows: [for (var i = 1; i < 9; i++) xwRow(i, 'عبد الرحمن محمد عبد العزيز السيد', 'not_started')])), ends: xwNow.add(const Duration(days: 12)))));
  testWidgets('all locked, the key out',
      (t) => expectNoLayoutErrors(t, () => _page(ExamBoard.fromJson(xwBoard(rows: [for (var i = 1; i < 14; i++) xwRow(i, 'عبد الرحمن محمد عبد العزيز السيد', 'locked', answered: i, lock: 'policy:multiple_faces')])), guard: _keyOut)));
  testWidgets('read-only, an empty filter', (t) => expectNoLayoutErrors(t, () => _page(ExamBoard.fromJson(xwBoard(rows: [xwRow(1, 'سارة', 'locked', lock: 'leave_timeout')])), readOnly: true, filter: LiveFilter.done)));
  testWidgets('no students', (t) => expectNoLayoutErrors(t, () => _page(ExamBoard.fromJson(xwBoard(rows: const [])))));
  testWidgets('after the exam', (t) => expectNoLayoutErrors(t, () => _page(full, stage: ExamStage.grading)));

  Widget sheet(Widget w) => Align(alignment: Alignment.bottomCenter, child: w);
  testWidgets('the student sheet: locked, key out, handed in, not started', (t) async {
    for (final r in [full.rows[0], full.rows[26], full.rows.last]) {
      await expectNoLayoutErrors(t, () => sheet(LiveStudentSheet(row: r, guard: const Guard.ok(), canRemind: true)));
      await expectNoLayoutErrors(t, () => sheet(LiveStudentSheet(row: r, guard: _keyOut)));
    }
  });
  testWidgets('pick, pause, end, extend, and the four attempt sheets', (t) async {
    await expectNoLayoutErrors(t, () => sheet(LivePickSheet(rows: full.ordered)));
    await expectNoLayoutErrors(t, () => sheet(const LivePauseSheet(title: 'الدوال الأسية')));
    await expectNoLayoutErrors(t, () => sheet(const LiveEndSheet(title: 'الدوال الأسية', sitting: 24)));
    await expectNoLayoutErrors(t, () => sheet(LiveExtendSheet(onSubmit: (_) async => null)));
    for (final a in AttemptAction.values) {
      await expectNoLayoutErrors(t, () => sheet(AttemptActionSheet(action: a, name: 'سارة محمود', onSubmit: (_, _) async => null)));
    }
  });
}
