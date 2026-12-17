// F6 (integration): the page block's `projects` parses and adds no request; the Projects tab shows for a staff member
// whenever the block exists and for a student only when something shows; the overview card lays out; the grades
// export carries each member's final score (a draft marked); the live event names live in LiveEvents; the error codes
// reach apiErrorText; a project grade row has no exam and no pass / fail.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/entities/entity_models.dart';
import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show gradeIcon;
import 'package:flutter_education_app/features/courses/course_profile/course_page_models.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_grades_export.dart';
import 'package:flutter_education_app/features/courses/projects/grading/prj_grading_page.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/features/courses/projects/prj_overview_card.dart';
import 'package:flutter_education_app/features/courses/projects/prj_texts.dart';
import 'package:flutter_education_app/features/courses/projects/workspace/prj_workspace_page.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';

const _long = 'مشروع تخرج طويل جدًا جدًا بعنوان لا ينتهي أبدًا Extremely_long_unbreakable_project_title_1234567890';

Map<String, dynamic> _staffBlock() => {
      'can_manage': true,
      'items': [
        {'id': 1, 'title': _long, 'status': 'published', 'mode': 'group', 'due_at': null, 'position': 1, 'locked_visibility': 'card', 'counts': {'unlocked': 5, 'teams': 2, 'submitted': 3, 'graded': 1, 'published': 0}},
        {'id': 2, 'title': 'ب', 'status': 'draft', 'mode': 'individual', 'position': 2, 'counts': {}},
      ],
    };

Map<String, dynamic> _studentBlock() => {
      'can_manage': false,
      'items': [
        {'id': 1, 'position': 1, 'locked': true, 'requirements': [], 'unlocked_count': 0, 'total_count': 1},
        {'id': 2, 'position': 2, 'locked': false, 'title': _long, 'brief': 'x', 'mode': 'individual', 'status': 'published', 'state': 'submitted'},
      ],
    };

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('page.projects parses both shapes and is null when absent', () {
    expect(CoursePage.fromJson({}).projects, isNull);
    final s = CoursePage.fromJson({'projects': _staffBlock()}).projects!;
    expect(s.isStaff, isTrue);
    expect(s.staff.items.length, 2);
    final st = CoursePage.fromJson({'projects': _studentBlock()}).projects!;
    expect(st.isStaff, isFalse);
    expect(st.student.items.length, 2);
    expect(CoursePage.fromJson({'projects': {'items': [], 'can_manage': true}}).projects!.isStaff, isTrue);
  });

  test('the tab maps and the live events are LiveEvents names', () {
    expect(cpMergedTab('projects', staff: true), kCpTabProjects);
    expect(cpMergedTab('projects', staff: false), kCpTabProjects);
    expect(kPrjSubmissionEvent, LiveEvents.projectSubmission);
    expect(kPrjUpdatedEvent, LiveEvents.projectUpdated);
    expect(kPrjWorkspaceEvent, LiveEvents.projectWorkspaceChanged);
    for (final e in [LiveEvents.projectSubmission, LiveEvents.projectUpdated, LiveEvents.projectWorkspaceChanged]) {
      expect(LiveEvents.serverTypes, contains(e));
    }
  });

  testWidgets('the overview card lays out (staff and student, worst-case values)', (tester) async {
    await expectNoLayoutErrors(tester, () => PrjOverviewCard(projects: PrjList.fromJson(_staffBlock()), staff: true, onOpen: () {}));
    await expectNoLayoutErrors(tester, () => PrjOverviewCard(projects: PrjList.fromJson(_studentBlock()), staff: false, onOpen: () {}));
    await expectNoLayoutErrors(tester, () => PrjOverviewCard(projects: PrjList.fromJson({'items': [], 'can_manage': true}), staff: true));
  });

  test('the grades export carries each final score, a draft marked', () {
    final q = PrjQueue.fromJson({
      'max_points': 20,
      'counts': {},
      'items': [
        {
          'team': {'id': 1, 'number': 1, 'name': 'A', 'solo': false, 'members': [{'id': 7, 'name': 'سارة'}, {'id': 8, 'name': 'Nour'}]},
          'latest_submission': {'id': 3, 'number': 1, 'at': '2026-12-17T09:00:00Z', 'late_days': 0, 'status': 'submitted'},
          'grade_state': 'graded',
          'final_scores': [
            {'student_id': 7, 'final': 16.5, 'published': false},
            {'student_id': 8, 'final': 14, 'published': true},
          ],
        },
      ],
    });
    expect(q.maxPoints, 20);
    final e = prjGradesExport(q.items, maxPoints: q.maxPoints);
    expect(e.rows.map((r) => r['final']), [16.5, 14.0]);
    expect(e.rows.map((r) => r['score_state']), ['draft', 'published']);
    expect(e.rows.first['out_of'], 20);
    expect(e.column('score_state')!.statusLabels!['draft'], contains('مسودة'));
    // an older server: no scores, the columns stay empty
    final old = prjGradesExport(PrjQueue.fromJson({'items': [{'team': {'id': 1, 'members': [{'id': 1, 'name': 'x'}]}, 'grade_state': 'awaiting'}]}).items);
    expect(old.rows.first['final'], isNull);
  });

  test('project error codes reach apiErrorText; shared codes keep the generic text', () {
    final locked = ApiException(statusCode: 403, message: 'x', code: 'project_locked', type: ApiErrorType.forbidden);
    expect(apiErrorText(locked), prjErrorText('project_locked'));
    final tooSmall = ApiException(statusCode: 409, message: 'x', code: 'team_too_small', type: ApiErrorType.conflict);
    expect(apiErrorText(tooSmall), prjErrorText('team_too_small'));
    final shared = ApiException(statusCode: 404, message: 'plain', code: 'not_found', type: ApiErrorType.notFound);
    expect(apiErrorText(shared), isNot(prjErrorText('not_found')));
  });

  test('a project grade row has no exam and no pass / fail', () {
    final g = GradeRow.fromJson({'id': 4, 'source': 'project', 'title': 'مشروع', 'percentage': 80, 'score': 16, 'max_score': 20, 'passed': null, 'exam_id': null, 'held': false, 'needs_review': false});
    expect(g.passed, isNull);
    expect(g.percentage, 80);
    expect(gradeIcon('project'), Icons.rocket_launch_outlined);
  });
}
