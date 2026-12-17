// Finding the proctoring report (D-2494, D-2495): the locked count and `proctored` from the exam list, the hub's
// «طلاب ينتظرون فتح الامتحان» card, «تقرير المراقبة» on an exam's page with its badge, and the lock e-mail's link.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/hub/hub_widgets.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_link.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

AllExam _e(int id, {int locked = 0, bool proctored = true, String status = 'published', Map<String, dynamic>? settings}) => AllExam({
      'id': id,
      'title': 'Exam $id',
      'status': status,
      'course_id': 10,
      'settings': settings,
      'question_count': 5,
      'attempts': {
        'total': 12,
        'by_state': {'in_progress': 3, 'locked': locked},
      },
      'proctored': proctored,
    });

void main() {
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
  });

  group('the list payload', () {
    test('locked attempts and proctored are read; an older server reads as 0 / false', () {
      final e = _e(1, locked: 4);
      expect(e.lockedAttempts, 4);
      expect(e.proctored, isTrue);
      final old = AllExam({'id': 2, 'title': 'x', 'status': 'published', 'attempts': {'total': 3}});
      expect(old.lockedAttempts, 0);
      expect(old.proctored, isFalse);
    });
  });

  group('needs you now', () {
    test('the locked card counts students across exams and comes first, only when there are any', () {
      final a = hubAttention(AllExamsData(exams: [_e(1, locked: 2), _e(2, locked: 1), _e(3)]));
      expect(a.first.kind, HubAttentionKind.locked);
      expect(a.first.count, 3);
      expect(hubAttention(AllExamsData(exams: [_e(1), _e(2)])).where((x) => x.kind == HubAttentionKind.locked), isEmpty);
      expect([for (final e in [_e(1, locked: 2), _e(3)]) hubInFocus(e, HubAttentionKind.locked)], [true, false]);
    });
    test('its sentence in both languages', () {
      expect(hubAttentionText(const HubAttention(HubAttentionKind.locked, 3)), '3 students were locked out for a rule break and need you to unlock the exam');
      AppConfig.lang = 'ar';
      expect(hubAttentionText(const HubAttention(HubAttentionKind.locked, 1)), 'طالب واحد أُغلق اختباره لمخالفة قاعدة، ويحتاج أن تفتحه له');
    });
  });

  group('the report button', () {
    test('an online hall exam or one with a locked student; never a draft, a paper exam or with the switch off', () {
      expect(hubShowsProctorReport(_e(1)), isTrue);
      expect(hubShowsProctorReport(_e(1, proctored: false)), isFalse);
      expect(hubShowsProctorReport(_e(1, proctored: false, locked: 1)), isTrue);
      expect(hubShowsProctorReport(_e(1, status: 'draft')), isFalse);
      expect(hubShowsProctorReport(_e(1, settings: {'mode': 'offline'})), isFalse);
      AppConfig.disableList = ['exam.proctor.report'];
      expect(hubShowsProctorReport(_e(1, locked: 2)), isFalse);
    });
  });

  group('the lock e-mail link', () {
    test('parses with and without /app/ and the student; anything else is null', () {
      final l = proctorLinkFromRoute('/app/exams/7/attempts/9/proctor?student=21')!;
      expect((l.examId, l.attemptId, l.studentId), (7, 9, 21));
      final b = proctorLinkFromRoute('/exams/7/attempts/9/proctor')!;
      expect((b.examId, b.attemptId, b.studentId), (7, 9, null));
      for (final bad in ['/exams/7', '/exams/7/attempts/9', '/exams/x/attempts/9/proctor', '/exams/7/attempts/0/proctor', '', null]) {
        expect(proctorLinkFromRoute(bad), isNull, reason: '$bad');
      }
    });
  });

  group('layouts', () {
    testWidgets('the locked card with others, the exam page with and without a badge', (t) async {
      final d = AllExamsData(exams: [_e(1, locked: 12), _e(2, status: 'draft')]);
      await expectNoLayoutErrors(t, () => SingleChildScrollView(child: HubAttentionCards(items: hubAttention(d), active: HubAttentionKind.locked, onTap: (_) {})));
      for (final e in [_e(1, locked: 3), _e(2, locked: 120), _e(3)]) {
        await expectNoLayoutErrors(t, () => SingleChildScrollView(child: HubExamDetail(exam: e, onAction: (_) {}, onProctorReport: () {})));
      }
    });
    testWidgets('the button opens the report', (t) async {
      var opened = 0;
      await t.pumpWidget(layoutHost(
          SingleChildScrollView(child: HubExamDetail(exam: _e(1, locked: 2), onAction: (_) {}, onProctorReport: () => opened++)),
          scale: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.text('2'), findsWidgets);
      await t.ensureVisible(find.byKey(const ValueKey('exam.hub.detail.proctor')));
      await t.tap(find.byKey(const ValueKey('exam.hub.detail.proctor')));
      expect(opened, 1);
    });
  });
}
