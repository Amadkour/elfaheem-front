// The stop / open control and its sheets (EXAMROUNDS_PLAN.md F2) under the layout harness: 320x640 and 1400x900,
// Arabic and English, textScaler 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/exam_run_control.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _preview = ReopenPreview.fromJson({
  'status': 'closed',
  'current_round': 3,
  'round': {
    'no': 3,
    'label': 'A very long round name that the teacher typed in full',
    'attempts': 132,
    'students': 128,
    'unfinished': {'in_progress': 12, 'locked': 2},
    'key_released': true,
    'published': false,
    'unpublished_graded': 40,
  },
  'can_continue': false,
  'continue_block': 'key_released',
  'suggest': 'new_round',
  'suggest_reason': 'key_released',
  'needs_end': true,
});

void main() {
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  testWidgets('the control in every state and the paused banner', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final s in ExamRunState.values) ExamRunControlView(state: s, onPressed: () {}),
                ExamRunControlView(state: ExamRunState.running, paperOnly: true, busy: true, onPressed: () {}),
                PausedExamBanner(
                    at: DateTime.utc(2026, 12, 18, 9, 48), now: DateTime.utc(2026, 12, 18, 10), waiting: 118, note: 'A technical fault in the hall', onResume: () {}, onFinish: () {}),
                const PausedExamBanner(busy: true),
              ]),
            ));
  });

  testWidgets('the stop sheet: pause picked, and finish alone', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => const SingleChildScrollView(
              child: Column(children: [ExamStopSheet(title: 'Mid-term exam of the long-named course', sitting: 118, canPause: true, canExtend: true), ExamStopSheet(sitting: 5)]),
            ),
        act: (t) async {
          await t.ensureVisible(find.byKey(const ValueKey('stop.pause')));
          await t.pump();
          await t.tap(find.byKey(const ValueKey('stop.pause')));
          await t.pump();
        });
  });

  testWidgets('the reopen sheet with a new round and every option open', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
              child: ExamReopenSheet(title: 'Final exam', preview: _preview, onSubmit: (_) async => EngineResult.ok(const {})),
            ),
        act: (t) async {
          await t.ensureVisible(find.byKey(const ValueKey('reopen.new')));
          await t.pump();
          await t.tap(find.byKey(const ValueKey('reopen.new')));
          await t.pump();
          await t.ensureVisible(find.byKey(const ValueKey('reopen.options')));
          await t.tap(find.byKey(const ValueKey('reopen.options')));
          await t.pump();
        });
  });
}
