// A6: the exam link chip, the course-exam card and the video prompt hold at 320x640 and 1400x900, ar / en, text x1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_link_parts.dart';
import 'package:flutter_education_app/features/exams/exam_links.dart';
import 'package:flutter_education_app/features/sessions/video/vod_player_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

ExamLink _link(String state, {String title = 'اختبار نهاية الوحدة الأولى في الفيزياء الحديثة والنسبية الخاصة'}) => ExamLink(
  examId: 1,
  title: title,
  scopeKind: 'course',
  passingPercent: 60,
  maxAttempts: 3,
  certificateTitle: 'Physics certificate',
  hasMy: true,
  attempts: 1,
  bestPercentage: 55.5,
  state: ExamLinkState.values.firstWhere((s) => s.name == state),
);

void main() {
  const states = ['notTaken', 'pending', 'passed', 'failed'];

  testWidgets('chip in a narrow row, every state', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SizedBox(
        width: 280,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final s in states) ExamLinkChip(link: _link(s), onTap: () {}),
          ExamLinkChip(link: _link('notTaken', title: ''), onTap: null),
        ]),
      ),
    );
  });

  testWidgets('course exam card, every state', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(children: [for (final s in states) ExamLinkCard(link: _link(s), onOpen: () {})]),
      ),
    );
  });

  testWidgets('video prompt', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => Center(child: VodExamPrompt(link: _link('notTaken'), onOpen: () {}, maxWidth: 280)),
    );
  });
}
