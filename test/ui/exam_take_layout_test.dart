// The editorial exam-taking pieces (D-610 – D-629) never overflow at 320 x 640 / 1400 x 900, ar / en, text x 1.3:
// the score block in each outcome, the option wells, the marked answers in every verdict, the timer in each stage,
// the progress strip (segments and the long-paper bar) and the nav bar on a middle question.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_grading.dart' show ResultAnswer;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_overlays.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_words.dart' show capturePillLine;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_result_parts.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_result_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_strings.dart';
import '../support/xw_strings.dart';
import 'layout_harness.dart';

ResultAnswer _answer(double? score, {double max = 2, String? voided}) => ResultAnswer(
    questionId: 1, position: 1, type: 'mcq_single', prompt: 'Which gas does photosynthesis release into the air around the leaf? ' * 2,
    yourAnswer: 'Carbon dioxide', score: score, max: max, voided: voided, correctAnswer: 'Oxygen', hasCorrect: true);

void main() {
  setUpAll(loadXwSidecars);
  setUp(() => AppConfig.lang = 'en');

  test('a verdict follows the marks', () {
    expect(examVerdictOf(score: 2, max: 2), ExamVerdict.correct);
    expect(examVerdictOf(score: 0, max: 2), ExamVerdict.wrong);
    expect(examVerdictOf(score: 1, max: 2), ExamVerdict.partial);
    expect(examVerdictOf(score: null, max: 2), ExamVerdict.pending);
    expect(examVerdictOf(score: 2, max: 2, voided: true), ExamVerdict.cancelled);
    expect(examOptionMark(0), 'A');
    AppConfig.lang = 'ar';
    expect(examOptionMark(1), 'ب');
  });

  testWidgets('score block: top mark, pass, not passed, no figure', (tester) async {
    for (final (pct, passed) in const [(96.5, true), (75.0, true), (40.0, false), (null, null)]) {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(
          child: StuResultTop(title: 'Organic chemistry, unit three: alkanes, alkenes and alkynes', visible: pct != null, kicker: 'Graded',
              percentage: pct, score: pct == null ? null : '${pct / 10}', maxScore: '10', passed: passed, note: 'Some answers are still with the teacher')));
    }
  });

  testWidgets('a wrong answer carries a cross, the key a check, and the mark says it in words', (tester) async {
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: ResultAnswerCard(answer: _answer(0)))));
    await tester.pump();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget, reason: 'the mark; the answer chip says it in words');
    expect(find.bySemanticsLabel(RegExp('exam_verdict_wrong|Incorrect')), findsOneWidget);
  });

  testWidgets('marked answers in every verdict', (tester) async {
    for (final a in [_answer(2), _answer(0), _answer(1), _answer(null), _answer(0, voided: 'remove')]) {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ResultAnswerCard(answer: a)));
    }
  });

  testWidgets('option wells, timer stages, progress and nav', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: Column(children: [
          ExamOptionTile(text: 'Benzene, C6H6, a liquid at room temperature that smells sweet ' * 2, mark: 'D', selected: true, onTap: () {}),
          const ExamOptionTile(text: 'True', markIcon: Icons.check_rounded, selected: false),
          ExamOptionTile(text: '2', mark: 'A', selected: true, multi: true, onTap: () {}),
        ])));
    for (final s in const [3600, 240, 30]) {
      await expectNoLayoutErrors(tester, () => Row(children: [const Expanded(child: SizedBox()), ExamTimerChip(remainingSeconds: s, timed: true)]));
    }
    await expectNoLayoutErrors(tester, () => ExamProgressBar(index: 3, total: 12, answered: 5, locked: false, pendingSaves: 0,
        answeredFlags: [for (var i = 0; i < 12; i++) i.isEven]));
    await expectNoLayoutErrors(tester, () => const ExamProgressBar(index: 3, total: 80, answered: 50, locked: false, pendingSaves: 3,
        warning: 'Warning: switching windows was recorded'));
    await expectNoLayoutErrors(tester, () => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          ExamNavBar(index: 2, total: 7, canBack: true, submitting: false, onBack: () {}, onNext: () {}, onJump: (_) {},
              answered: const {}, questionIds: const [1, 2, 3, 4, 5, 6, 7], onSubmit: () {}),
        ]));
  });

  // C4: the sitting's top with the camera pill, a face warning and a stopped camera still fits a 320 x 640 phone
  testWidgets('the hall notes with the camera pill over progress, question room and nav', (tester) async {
    const view = ColoredBox(color: Color(0xFF14565F), child: SizedBox.expand());
    for (final open in [true, false]) {
      await expectNoLayoutErrors(tester, () => Column(children: [
            Flexible(child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ProctorStatusPill(camera: PillSensor.on, mic: PillSensor.on, selfView: view, expanded: open, onToggle: () {}),
                ),
                AppSpace.gapXs,
                CameraLostOverlay(onRetry: () {}),
                AppSpace.gapXs,
                LookAwayWarning(count: 1, max: 2, onClose: () {}),
              ]),
            )),
            ExamProgressBar(index: 3, total: 12, answered: 5, locked: false, pendingSaves: 0, answeredFlags: [for (var i = 0; i < 12; i++) i.isEven]),
            const Expanded(child: SizedBox()),
            ExamNavBar(index: 2, total: 7, canBack: true, submitting: false, onBack: () {}, onNext: () {}, onJump: (_) {},
                answered: const {}, questionIds: const [1, 2, 3, 4, 5, 6, 7], onSubmit: () {}),
          ]));
    }
  });
  // K11: the phone as the camera and the microphone, dropped (the server's countdown) and gone (link another phone),
  // above the paper on a 320 x 640 phone: the pill and the bars never push the question out
  testWidgets('the hall notes with the phone: pill v2, a drop with the server countdown, an ended link', (tester) async {
    const view = ColoredBox(color: Color(0xFF14565F), child: SizedBox.expand());
    for (final ended in [false, true]) {
      await expectNoLayoutErrors(tester, () => Column(children: [
            Flexible(child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ProctorStatusPill(
                    camera: ended ? PillSensor.lost : PillSensor.reconnecting,
                    mic: ended ? PillSensor.lost : PillSensor.reconnecting,
                    cameraFromPhone: true,
                    micFromPhone: true,
                    line: capturePillLine(known: true, photos: true),
                    selfView: ended ? null : view,
                    onToggle: () {},
                    onInfo: () {},
                  ),
                ),
                AppSpace.gapXs,
                CompanionLostOverlay(ended: ended, graceLeft: ended ? null : 8, graceTotal: 20, onRePair: () {}),
              ]),
            )),
            ExamProgressBar(index: 3, total: 12, answered: 5, locked: false, pendingSaves: 0, answeredFlags: [for (var i = 0; i < 12; i++) i.isEven]),
            const Expanded(child: SizedBox()),
            ExamNavBar(index: 2, total: 7, canBack: true, submitting: false, onBack: () {}, onNext: () {}, onJump: (_) {},
                answered: const {}, questionIds: const [1, 2, 3, 4, 5, 6, 7], onSubmit: () {}),
          ]));
    }
  });
}
