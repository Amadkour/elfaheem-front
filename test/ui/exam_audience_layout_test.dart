import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_audience.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_audience_step.dart';
import 'package:flutter_education_app/features/exams/guest/exam_invite_page.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _courses = [
  for (var i = 1; i <= 6; i++)
    SharedCourse(id: i, title: 'دورة طويلة جدًا في أساسيات الرياضيات المتقدمة والفيزياء الحديثة رقم $i / A very long course title $i', home: i == 1),
];

ExamAudience _students() => ExamAudience()
  ..kind = AudienceKind.students
  ..students.addAll([for (var i = 1; i <= 6; i++) AudienceStudent(id: i, name: 'طالب باسم طويل جدًا جدًا رقم $i Student $i', hint: '@student_$i')])
  ..emails.add('a.very.long.email.address.for.a.guest@example-school.com');

void main() {
  inviteTests();
  testWidgets('visibility step lays out, every choice', (tester) async {
    for (final v in ExamVisibility.values) {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: CreateVisibilityBody(courses: _courses, value: v, shownIds: const {2}, onChanged: (_) {}, onShown: (_) {})));
    }
  });

  testWidgets('audience picker lays out: students and guests, a group, one course', (tester) async {
    Future<List<AudienceStudent>> none(String q) async => const [];
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: AudiencePicker(audience: _students(), courses: _courses, onChanged: () {}, search: none, guestsOn: true)));
    final g = ExamAudience()
      ..kind = AudienceKind.group
      ..courseId = 2
      ..groupNo = 1;
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: AudiencePicker(audience: g, courses: _courses, onChanged: () {}, search: none, groups: [for (var i = 1; i <= 8; i++) (i, 'سكشن $i · مجموعة طويلة الاسم')])));
    final c = ExamAudience()
      ..kind = AudienceKind.course
      ..courseId = 3;
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: AudiencePicker(audience: c, courses: _courses, onChanged: () {}, search: none)));
  });

  testWidgets('purpose and start pickers lay out', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
              child: Column(children: [
                PurposePicker(value: ExamPurpose.finalExam, shared: true, giveCertificate: true, onChanged: (_) {}, onGiveCertificate: (_) {}, certificatePicker: const Text('certificate')),
                PurposePicker(value: ExamPurpose.entry, shared: true, onChanged: (_) {}),
                PurposePicker(value: ExamPurpose.none, shared: false, entryReason: 'An entry exam is taken online', onChanged: (_) {}),
                StartWhenPicker(scheduled: true, onChanged: (_) {}),
                StartWhenPicker(scheduled: false, onChanged: (_) {}),
              ]),
            ));
  });
}

void inviteTests() {
  test('invite links: the token after #, the web folder, other paths', () {
    expect(examInviteTokenFromRoute('/exam-invite#abcdefabcdefabcdef'), 'abcdefabcdefabcdef');
    expect(examInviteTokenFromRoute('/app/exam-invite#tok'), 'tok');
    expect(examInviteTokenFromRoute('/exams/12'), isNull);
    expect(examLinkIdFromRoute('/exams/12'), 12);
    expect(examLinkIdFromRoute('/app/exams/7'), 7);
    expect(examLinkIdFromRoute('/exams/x'), isNull);
  });

  testWidgets('the invite card lays out: code, consent, an error; and once used', (tester) async {
    final name = TextEditingController(), code = TextEditingController();
    addTearDown(name.dispose);
    addTearDown(code.dispose);
    final info = ExamInviteInfo(
      title: 'اختبار نهاية الوحدة الأولى في الرياضيات المتقدمة بعنوان طويل جدًا / A very long exam title',
      description: 'وصف قصير',
      startsAt: DateTime(2026, 12, 20, 9),
      endsAt: DateTime(2026, 12, 20, 11),
      minutes: 60,
      questions: 25,
      needsCode: true,
      consentTitle: 'إقرار',
      consentBody: 'أقر بأنني سأؤدي الاختبار بنفسي دون مساعدة. ' * 6,
      consentHash: 'h',
    );
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ExamInviteView(info: info, name: name, code: code, agreed: false, onAgree: (_) {}, onStart: () {}, error: 'رمز الدخول غير صحيح')));
    await expectNoLayoutErrors(tester, () => ExamInviteView(info: const ExamInviteInfo(title: 'x', used: true), name: name, code: code, agreed: true, onAgree: (_) {}, onStart: () {}));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ExamInviteView(info: info.withInfoFields(const [ExamInfoField(key: 'email', label: 'البريد الأكاديمي / Academic e-mail', kind: InfoKind.email, required: true), ExamInfoField(key: 'sec', label: 'الشعبة', kind: InfoKind.text)]), name: name, code: code, agreed: false, onAgree: (_) {}, onStart: () {}, showInfoErrors: true, error: 'أكمل البيانات المطلوبة')));
  });
}
