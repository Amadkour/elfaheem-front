// A6: the exam link chip, the course-exam card and the video prompt hold at 320x640 and 1400x900, ar / en, text x1.3.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_link_parts.dart';
import 'package:flutter_education_app/features/exams/exam_links.dart';
import 'package:flutter_education_app/features/exams/engine_exams_section.dart' show EngineExamCard;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse, SharedInfo;
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show SharedExamChip;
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

  testWidgets('a shared exam: the chip on the course card and on the student engine card', (tester) async {
    final shared = ExamLink(
      examId: 1,
      title: 'اختبار نهاية الوحدة الأولى في الفيزياء الحديثة والنسبية الخاصة',
      hasMy: true,
      sharing: SharedInfo(shared: true, sharedCount: 4, courses: [for (var i = 0; i < 3; i++) SharedCourse(id: i, title: 'دورة الفيزياء المتقدمة للصف الثالث الثانوي $i', home: i == 0)]),
    );
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: Column(children: [ExamLinkCard(link: shared, onOpen: () {}), ExamLinkCard(link: _link('passed'), onOpen: () {})])), act: (t) async {
      expect(find.byType(SharedExamChip), findsOneWidget);
    });
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: EngineExamCard(exam: const {'id': 1, 'title': 'Midterm with a title that is long enough to wrap onto a second line', 'shared': true, 'shared_count': 3, 'can_start': true, 'attempts_allowed': 2, 'attempts_used': 0, 'duration_minutes': 45}, onOpen: () {})), act: (t) async {
      expect(find.byType(SharedExamChip), findsOneWidget);
    });
  });

  testWidgets('video prompt', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => Center(child: VodExamPrompt(link: _link('notTaken'), onOpen: () {}, maxWidth: 280)),
    );
  });
}
