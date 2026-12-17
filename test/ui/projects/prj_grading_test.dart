// The course projects' grading (F5, D-2768): «درجة واحدة للفريق كله» never loses a score either way, the grade
// body sends every member (notes and overrides included), publishing always asks first, and a live event of the
// project reloads the queue (EventOrPoll) while another project's does not.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_grading_page.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_grades_export.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_rubric_panel.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_team_review.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';
import 'prj_grading_data.dart';

int _count(List<String> calls, String prefix) => calls.where((c) => c.startsWith(prefix)).length;

LiveStreamHandle _stream() => LiveStreamHandle(connected: ValueNotifier(true), bind: () {}, release: () {});

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('PrjGradeDraft', () {
    test('the team switch keeps every score both ways', () {
      final d = PrjGradeDraft.of(grReview());
      expect(d.same, isTrue);
      d.setScore('1', 10);
      d.setScore('2', 6);
      expect(d.subtotal(), 16);

      d.setSame(false);
      for (final m in grMembers) {
        expect(d.scoreOf('1', student: m.id), 10);
        expect(d.scoreOf('2', student: m.id), 6);
      }
      d.setScore('1', 5, student: 2);
      expect(d.subtotal(student: 2), 11);

      d.setSame(true);
      expect(d.scoreOf('1'), 10, reason: 'the team score is what it was');
      expect(d.subtotal(), 16);
      d.setScore('2', 7);

      d.setSame(false);
      expect(d.scoreOf('1', student: 2), 5, reason: 'a member typed by hand keeps their own score');
      expect(d.scoreOf('2', student: 2), 6);
      expect(d.scoreOf('2', student: 1), 7, reason: 'an untouched member follows the team again');
    });

    test('scores clamp to the criterion and the body names every member', () {
      final d = PrjGradeDraft.of(grReview());
      d.setScore('1', 99);
      expect(d.scoreOf('1'), 12);
      d.setNote(3, 'غاب عن الاجتماع الثاني');
      expect(d.teamScores, {'1': 12.0, '2': 0.0});
      final m = d.toMembers();
      expect(m.map((x) => x.studentId), [1, 2, 3]);
      expect(m.every((x) => x.scores == null), isTrue);
      expect(m.last.privateNote, 'غاب عن الاجتماع الثاني');
      d.setSame(false);
      expect(d.teamScores, isNull);
      expect(d.toMembers().first.scores, {'1': 12.0, '2': 0.0});
    });

    test('saved grades that differ open per student; an override is sent again with its reason', () {
      final d = PrjGradeDraft.of(grReview(grades: const [
        PrjGradeRow(studentId: 1, scores: {1: 10, 2: 8}, subtotal: 18, penalty: 1, penaltyOverrideReason: 'عذر مقبول', feedback: 'عمل جيد'),
        PrjGradeRow(studentId: 2, scores: {1: 6, 2: 8}, subtotal: 14, penalty: 1, penaltyOverrideReason: 'عذر مقبول'),
        PrjGradeRow(studentId: 3, scores: {1: 10, 2: 8}, subtotal: 18, penalty: 1, penaltyOverrideReason: 'عذر مقبول'),
      ]));
      expect(d.same, isFalse);
      expect(d.feedback, 'عمل جيد');
      expect(d.scoreOf('1', student: 2), 6);
      expect(d.override, 1);
      expect(d.toMembers().first.penaltyOverride, 1);
      expect(d.toMembers().first.reason, 'عذر مقبول');
      expect(d.dirty, isFalse);
    });

    test('the late penalty mirrors the server rule', () {
      expect(prjLatePenalty(20, 10, 2), 4);
      expect(prjLatePenalty(20, 60, 2), 20);
      expect(prjLatePenalty(20, null, 2), 0);
      final d = PrjGradeDraft.of(grReview());
      d.setScore('1', 12);
      d.setScore('2', 8);
      expect(d.finalOf(pct: 10, lateDays: 2), 16);
    });

    test('a project with no criteria grades one total', () {
      final d = PrjGradeDraft.of(grReview(rubric: const PrjRubric(maxPoints: 50)));
      expect(d.keys.single.key, 'total');
      d.setScore('total', 42);
      expect(d.teamScores, {'total': 42.0});
    });
  });

  testWidgets('the switch copies the team grade into the per-member grid and back without losing it', (tester) async {
    final d = PrjGradeDraft.of(grReview());
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: PrjRubricPanel(draft: d, rubric: grRubric, lateDays: 2)), scale: 1));
    await tester.pump();
    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('prj.grade.score.1')), matching: find.byType(EditableText)), '9');
    await tester.pump();
    expect(d.scoreOf('1'), 9);

    await tester.tap(find.byKey(const ValueKey('prj.grade.same')));
    await tester.pump();
    expect(d.same, isFalse);
    expect(find.byKey(const ValueKey('prj.grade.member.2')), findsOneWidget);
    final field = find.descendant(of: find.byKey(const ValueKey('prj.grade.score.2.1')), matching: find.byType(EditableText));
    expect(tester.widget<EditableText>(field).controller.text, '9');

    await tester.enterText(field, '4');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('prj.grade.same')));
    await tester.pump();
    expect(d.scoreOf('1'), 9);
    await tester.tap(find.byKey(const ValueKey('prj.grade.same')));
    await tester.pump();
    expect(tester.widget<EditableText>(find.descendant(of: find.byKey(const ValueKey('prj.grade.score.2.1')), matching: find.byType(EditableText))).controller.text, '4');
  });

  testWidgets('publishing every graded team asks first', (tester) async {
    final api = grApi();
    await tester.pumpWidget(layoutHost(PrjGradingPage(courseId: 3, projectId: 7, api: api, listenLive: false), scale: 1, scaffold: false));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('prj.grading.publishAll')));
    await tester.pumpAndSettle();
    expect(find.textContaining('تُنشر درجات'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_count(api.calls, 'publishGrades'), 0, reason: 'dismissed = nothing published');

    await tester.tap(find.byKey(const ValueKey('prj.grading.publishAll')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('انشر'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('publishGrades(3,7,null)'));
  });

  testWidgets('a team\'s publish asks first, saves unsaved edits, then publishes only that team', (tester) async {
    final api = grApi();
    await tester.binding.setSurfaceSize(const Size(1400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(layoutHost(PrjTeamReview(api: api, courseId: 3, projectId: 7, teamId: 9), scale: 1));
    await tester.pump();
    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('prj.grade.score.1')), matching: find.byType(EditableText)), '11');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('prj.grade.publish')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('prj.grade.publish')));
    await tester.pumpAndSettle();
    expect(find.textContaining('تُحفظ الدرجة ثم تُنشر'), findsOneWidget);
    await tester.tap(find.text('انشر'));
    await tester.pumpAndSettle();
    final save = api.calls.indexWhere((c) => c.startsWith('saveGrade(3,7,9,same,{1: 11.0, 2: 0.0},v4)'));
    final publish = api.calls.indexOf('publishGrades(3,7,[9])');
    expect(save, isNonNegative);
    expect(publish, greaterThan(save));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a live event of this project reloads the queue; another project\'s does not', (tester) async {
    final api = grApi();
    await tester.pumpWidget(layoutHost(
      PrjGradingPage(courseId: 3, projectId: 7, api: api, liveBus: LiveEvents.instance, liveStream: _stream()),
      scale: 1,
      scaffold: false,
    ));
    await tester.pump();
    expect(_count(api.calls, 'grading('), 1);

    LiveEvents.instance.emit(kPrjSubmissionEvent, {'project_id': '8', 'team_id': '9', 'status': 'submitted'});
    await tester.pump();
    expect(_count(api.calls, 'grading('), 1);

    LiveEvents.instance.emit(kPrjSubmissionEvent, {'project_id': '7', 'team_id': '9', 'status': 'submitted'});
    await tester.pump();
    await tester.pump();
    expect(_count(api.calls, 'grading('), 2);

    LiveEvents.instance.emit(kPrjUpdatedEvent, {'course_id': '3', 'project_id': '7'});
    await tester.pump();
    await tester.pump();
    expect(_count(api.calls, 'grading('), 3);
    await tester.pumpWidget(const SizedBox());
  });

  test('the export is one row a student with the state labels in both languages', () {
    final e = prjGradesExport(grQueue.items, title: 'الطقس');
    expect(e.rows.length, 6);
    expect(e.rows.first['state'], 'awaiting');
    expect(e.rows.last['team'], '—');
    expect(e.column('state')!.statusLabels!['graded'], 'صُحِّح');
    expect(prjGradingTeamName(grQueue.items.last.team), 'Omar');
  });
}
