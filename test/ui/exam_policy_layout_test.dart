// The super admin's exam settings (D-1130): the whole body — stat cards, defaults, limits, the three method groups and
// the related pages — with no overflow at 320 and 1400 wide, Arabic and English, text at 130 %.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/admin_exam_policy_page.dart';
import 'package:flutter_education_app/features/exams/exam_policy.dart';
import 'package:flutter_education_app/features/org/org_exam_policy_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _methods = [
  ExamMethod(key: 'exam.auto_create', group: 'create', title: 'AI question generation', about: 'Writes the questions from the course documents.', on: true),
  ExamMethod(key: 'exam.google_forms_import', group: 'create', title: 'Import from Google Forms', about: 'Brings a form in.', on: false),
  ExamMethod(key: 'exam.omr', group: 'create', title: 'Paper exams with bubble sheets', about: '', on: true, partial: true),
  ExamMethod(
      key: 'exam.auto_grade',
      group: 'grade',
      title: 'Automatic grading of written answers, a long name that wraps',
      about: 'Off leaves every one for the teacher.',
      on: true),
  ExamMethod(key: 'exam.results.import', group: 'results', title: 'Import marks from Excel', about: 'Each student total from a file.', on: true),
  ExamMethod(key: 'exam.guest_invites', group: 'invite', title: 'Invite guests without an account by e-mail', about: 'A one-time link by e-mail.', on: true),
];

void main() {
  testWidgets('exam settings body: no overflow anywhere', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: ExamPolicyBody(
          policy: const ExamPolicy(maxDurationMinutes: 180, attemptsCap: 3, maxAttempts: 2, highStakes: true, resultsPolicy: 'when_published'),
          methods: _methods,
          busy: const {'exam.omr'},
          onChanged: (_) {},
          onToggle: (_, _) {},
        ),
      ),
    );
  });

  // D-2900 – D-2902: the student data panel, the guest invites switch and the mail line, set and not set
  for (final mail in [true, false]) {
    testWidgets('exam settings body, mail ${mail ? 'set up' : 'not set up'}: no overflow anywhere', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: ExamPolicyBody(
            policy: const ExamPolicy(allowFullContactExport: true, allowAnswerKeyLink: false, answerKeyLinkDays: 7),
            methods: _methods,
            mailConfigured: mail,
            onChanged: (_) {},
            onToggle: (_, _) {},
          ),
        ),
      );
    });
  }

  testWidgets('the exam settings show the three owner settings and say whether mail can go', (tester) async {
    Widget page(bool? mail) => layoutHost(SingleChildScrollView(
          child: ExamPolicyBody(policy: const ExamPolicy(), methods: _methods, mailConfigured: mail, onChanged: (_) {}, onToggle: (_, _) {}),
        ));
    tester.view.physicalSize = const Size(1400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(page(false));
    expect(find.byKey(const ValueKey('exam.full_contact_export')), findsOneWidget);
    expect(find.byKey(const ValueKey('exam.answer_key_link')), findsOneWidget);
    expect(find.byKey(const ValueKey('l-link-days')), findsOneWidget);
    expect(find.byKey(const ValueKey('exam.method.exam.guest_invites')), findsOneWidget);
    expect(find.text(examMailStatusText(false)), findsOneWidget);
    await tester.pumpWidget(page(true));
    expect(find.text(examMailStatusText(true)), findsOneWidget);
    await tester.pumpWidget(page(null));
    expect(find.byKey(const ValueKey('exam.mail_status')), findsNothing, reason: 'an older server does not say');
  });

  test('a tighter limit pulls the defaults inside it', () {
    final p = fitPolicyDefaults(const ExamPolicy(maxAttempts: 0, resultsView: 'answers_key', durationMinutes: 90)
        .copyWith(allowUnlimitedAttempts: false, allowAnswerKey: false, attemptsCap: 3, maxDurationMinutes: 60));
    expect(p.maxAttempts, 3);
    expect(p.resultsView, 'answers');
    expect(p.durationMinutes, 60);
  });

  testWidgets('organization exam policy body: no overflow anywhere', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: OrgExamPolicyBody(
          platform: const ExamPolicy(maxDurationMinutes: 180, attemptsCap: 3, allowAnswerKey: false),
          limits: const OrgExamLimits(maxDuration: 90, noUnlimited: true, noFullContact: true, keyLinkDays: 7),
          methods: [
            OrgExamMethod(method: _methods[0], platformOn: true, on: true),
            OrgExamMethod(method: _methods[1], platformOn: false, on: true),
            OrgExamMethod(method: _methods[3], platformOn: true, on: false, inheritedOff: true),
            OrgExamMethod(method: _methods[4], platformOn: true, on: false),
          ],
          onLimits: (_) {},
          onMethod: (_, _) {},
        ),
      ),
    );
  });

  test('organization limits: follow the platform = null, the body sends every key', () {
    final l = OrgExamLimits.fromJson(const {'max_attempts': 2, 'allow_answer_key': false});
    expect(l.maxDuration, isNull);
    expect(l.toJson(), {
      'max_duration_minutes': null,
      'max_attempts': 2,
      'max_questions': null,
      'allow_unlimited_attempts': null,
      'allow_answer_key': false,
      'allow_full_contact_export': null,
      'allow_answer_key_link': null,
      'answer_key_link_days': null,
    });
    // D-2900 / D-2901: an organization only says no, and may shorten the link
    final s = OrgExamLimits.fromJson(const {'allow_full_contact_export': false, 'allow_answer_key_link': false, 'answer_key_link_days': 7});
    expect((s.noFullContact, s.noKeyLink, s.keyLinkDays), (true, true, 7));
    expect(s.toJson()['allow_full_contact_export'], isFalse);
    expect(s.copy(keyLinkDays: () => null).toJson()['answer_key_link_days'], isNull);
    expect(l.copy(maxAttempts: () => null).maxAttempts, isNull);
    const m = OrgExamMethod(method: ExamMethod(key: 'exam.omr', group: 'create', title: 'x', about: '', on: true), platformOn: false, on: true);
    expect(m.editable, isFalse);
  });
}
