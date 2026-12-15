import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/courses/entry_exam/entry_exam.dart';
import 'package:flutter_education_app/features/courses/entry_exam/entry_exam_card.dart';
import 'package:flutter_education_app/features/exams/exam_result_screen.dart' show ExamResultBody;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  const long = 'A very long entry exam title that goes on and on to make sure it wraps instead of overflowing the card';
  for (final s in EntryState.values) {
    testWidgets('EntryExamCard ${s.name}', (tester) async {
      await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(
                child: EntryExamCard(
                    exam: EntryExam(examId: 1, title: long, passingPercent: 60, maxAttempts: 3, state: s, attemptsUsed: s == EntryState.failed ? 1 : 0),
                    onAction: () {}),
              ));
    });
  }

  testWidgets('EntryExamCard failed, no attempt left', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
            child: EntryExamCard(exam: const EntryExam(examId: 1, title: 'Placement', maxAttempts: 2, state: EntryState.failed, attemptsUsed: 2))));
  });

  testWidgets('result cards', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
                child: Column(children: [
              const ResultCertificateCard(certificateTitle: long),
              const ResultCertificateCard(),
              ResultQualifiedCard(onEnroll: () {}),
              const ResultQualifiedCard(),
            ])));
  });

  testWidgets('result page of a passed exam with a certificate and an entry exam', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ExamResultBody(
              examTitle: 'Placement',
              onDone: () {},
              onEnroll: () {},
              result: const {
                'visible': true,
                'state': 'graded',
                'passed': true,
                'percentage': 80.0,
                'score': 8,
                'max_score': 10,
                'role': 'entry',
                'course_id': 3,
                'certificate': {'id': 2, 'title': 'Algebra level one'},
              },
            ));
  });
}
