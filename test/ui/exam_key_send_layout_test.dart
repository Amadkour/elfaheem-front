// The model-answer send widgets (F4) under the layout harness: 320x640 and 1400x900, Arabic and English, textScaler 1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/exam_grading.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  testWidgets('the status card, in every state', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                KeyStatusCard(state: const KeyReleaseState(), waiting: 12, onSendAll: () {}, onPreview: () {}),
                const SizedBox(height: 8),
                KeyStatusCard(state: const KeyReleaseState(sentCount: 12, total: 30), examOver: false, mailFailed: true, onSendAll: () {}, onWithdraw: () {}, onCloseNow: () {}, onResend: () {}, onPreview: () {}),
                const SizedBox(height: 8),
                KeyStatusCard(state: const KeyReleaseState(all: true, sentAt: '2026-12-17T10:00:00'), busy: true, onWithdraw: () {}),
              ]),
            ));
  });

  testWidgets('the confirm sheet, one student and everyone', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
              child: Column(children: [
                KeySendSheet(title: 'A very long student name that keeps going and going', count: 1, single: true, onPreview: () {}),
                const KeySendSheet(title: 'Exam', count: 124, waiting: 9),
              ]),
            ));
  });

  testWidgets('the exam-not-over sheet and the preview of what the student gets', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
              child: Column(children: [
                KeyNotOverSheet(notOver: ExamNotOver(openAttempts: 2)),
                KeyNotOverSheet(notOver: ExamNotOver(openAttempts: 1), canClose: false),
                KeyViewSheet(title: 'Sara', answers: [
                  ResultAnswer(questionId: 1, position: 1, type: 'essay', prompt: 'Explain the second law of thermodynamics in your own words', score: 2, max: 3, modelAnswer: 'Entropy rises.', explanation: 'Because', comment: 'Good'),
                  ResultAnswer(questionId: 2, position: 2, type: 'mcq_single', prompt: 'Pick', yourAnswerDisplay: 'B', correctDisplay: 'C', score: 0, max: 2),
                ]),
              ]),
            ));
  });
}
