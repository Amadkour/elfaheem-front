// VISUAL review renders of the student's exam sitting pieces (Stu2Exams take, q0 and the hand-in sheet): the real
// question card, the question panel, the timer and the hand-in sheet composed like the screen, 390x844 and 1360x900.
// Compared by eye with D:/platform/redesign-ref/ref/student/071_* and 092_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sc/sc_exams_take_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/exams/exam_taking.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart';
import 'package:flutter_education_app/features/exams/stu_exam_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

Map<String, dynamic> _paper() => {
      'sections': [
        {
          'section_id': 1, 'title': 'الأساسيات', 'mode': 'online', 'navigation': 'free', 'time_box_minutes': null,
          'questions': [
            {'question_id': 1, 'type': 'mcq_single', 'points': 2,
              'body': {'prompt': 'إذا كانت د(س) = ٢^س، فما قيمة د(٣)؟', 'options': [{'id': 'a', 'text': '٦'}, {'id': 'b', 'text': '٨'}, {'id': 'c', 'text': '٩'}, {'id': 'd', 'text': '١٦'}]},
              'answer': {'option': 'b'}, 'save_seq': 1},
          ],
        },
      ],
    };

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  testWidgets('take', (tester) async {
    final p = Paper.fromJson(_paper());
    final ids = List.generate(20, (i) => i + 1);
    await kitRender(tester, 'sc_exams_take_q0', () => AppAreaScope(
          area: AppArea.exam,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.md),
            child: LayoutBuilder(builder: (context, box) {
              final card = ExamQuestionCard(
                  question: p.all.first, section: p.sections.first, enabled: true, onAnswer: (_) {}, number: 1, onFlag: () {});
              final panel = ExamQuestionPanel(
                  answered: {for (final i in ids) i: i != 19}, questionIds: ids, current: 0, onJump: (_) {}, flagged: const {4, 15}, onSubmit: () {});
              final timer = const Align(alignment: AlignmentDirectional.centerStart, child: ExamTimerChip(remainingSeconds: 1934, timed: true));
              if (box.maxWidth > 900) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  timer,
                  AppSpace.gapMd,
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 300, child: panel),
                    AppSpace.gapMd,
                    Expanded(child: SizedBox(height: 640, child: card)),
                  ]),
                ]);
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [timer, AppSpace.gapMd, SizedBox(height: 640, child: card)]);
            }),
          ),
        ), storage: storage, modes: const [false]);
  });

  testWidgets('submit sheet', (tester) async {
    await kitRender(tester, 'sc_exams_take_submit', () => const AppAreaScope(
          area: AppArea.exam,
          child: Padding(padding: EdgeInsets.all(AppSpace.md), child: ExamSubmitSheet(answered: 18, left: 1, firstLeft: 19, remainingSeconds: 1934, saved: 2)),
        ), storage: storage, modes: const [false], langs: const ['ar']);
  });
}
