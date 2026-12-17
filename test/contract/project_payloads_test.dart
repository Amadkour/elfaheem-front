// The course projects parsers (lib/features/courses/projects/prj_models.dart) against REAL server answers —
// test/fixtures/payloads/project_*.json, written by ../back/tests/contract/dump_payloads.py course_projects from
// tests/org_v2/e2e_course_projects.py (FRONT_DIR=<this checkout> when it is not ../nextbrain-front). Every key a parser
// reads must be in the payload and the parsed values must equal the JSON.
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'payload_shapes_test.dart' show fixture, hasKeys, m, ms;

const _lockedKeys = ['id', 'position', 'locked', 'requirements', 'unlocked_count', 'total_count'];
const _projectKeys = ['id', 'course_id', 'title', 'brief', 'description', 'status', 'mode', 'team_min', 'team_max', 'team_formation',
  'team_lock_at', 'workspace_kinds', 'opens_at', 'due_at', 'late_policy', 'late_penalty_pct', 'late_cutoff_at', 'max_points',
  'grade_mode', 'show_rubric', 'position', 'criteria', 'attachments'];
const _subKeys = ['id', 'number', 'submitted_at', 'submitted_by', 'late_days', 'status', 'note', 'return_note', 'reopen_until'];

void _sameProject(PrjProject p, Map<String, dynamic> j, String where) {
  hasKeys(j, _projectKeys, where);
  expect(p.id, j['id'], reason: where);
  expect(p.title, j['title'], reason: where);
  expect(p.description, j['description'], reason: where);
  expect(p.mode.name, j['mode'], reason: where);
  expect(p.status.name, j['status'], reason: where);
  expect(p.workspaceKinds, [for (final k in j['workspace_kinds'] as List) '$k'], reason: where);
  expect(p.dueAt, prjTime(j['due_at']), reason: where);
  expect(p.maxPoints, (j['max_points'] as num).toDouble(), reason: where);
  expect(p.criteria.map((c) => c.id), [for (final c in ms(j['criteria'])) c['id']], reason: where);
  expect(p.criteria.map((c) => c.points), [for (final c in ms(j['criteria'])) (c['points'] as num).toDouble()], reason: where);
  expect(p.attachments.map((a) => a.name), [for (final a in ms(j['attachments'])) a['name']], reason: where);
}

void _sameSub(PrjSubmission s, Map<String, dynamic> j, String where) {
  hasKeys(j, _subKeys, where);
  expect((s.id, s.number, s.status, s.lateDays), (j['id'], j['number'], j['status'], j['late_days']), reason: where);
  expect(s.submittedAt, prjTime(j['submitted_at']), reason: where);
}

void main() {
  test('student list: locked cards carry no project fields, unlocked ones parse', () {
    final j = fixture('project_list_student');
    final l = PrjList.fromJson(j);
    expect(l.isStaff, isFalse);
    final rows = ms(j['items']);
    expect(l.student.items, hasLength(rows.length));
    expect(l.student.canManage, j['can_manage']);
    expect({for (final c in l.student.items) c.locked}, {true, false}, reason: 'the fixture holds both kinds');
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i], c = l.student.items[i];
      expect(c.id, r['id']);
      if (r['locked'] == true) {
        // EXACTLY these keys: the server leaks nothing before the unlock
        expect(r.keys.toSet(), _lockedKeys.toSet(), reason: 'locked card ${r['id']}');
        c as PrjLockedCard;
        expect((c.unlockedCount, c.totalCount), (r['unlocked_count'], r['total_count']));
        expect(c.requirements.length, (r['requirements'] as List).length);
        for (final q in ms(r['requirements'])) {
          hasKeys(q, const ['kind', 'ref_id', 'done', 'label_ar', 'label_en', 'target'], 'requirement');
        }
      } else {
        hasKeys(r, const ['id', 'position', 'locked', 'title', 'brief', 'mode', 'status', 'due_at', 'due_effective', 'state', 'grade', 'team'], 'unlocked card');
        c as PrjUnlockedCard;
        expect(c.title, r['title']);
        expect(c.state.wire, r['state']);
        expect(c.dueEffective, prjTime(r['due_effective']));
      }
    }
  });

  test('staff list', () {
    final j = fixture('project_list_staff');
    final l = PrjList.fromJson(j);
    expect(l.isStaff, isTrue);
    final rows = ms(j['items']);
    expect(l.staff.items.map((p) => p.id), [for (final r in rows) r['id']]);
    for (var i = 0; i < rows.length; i++) {
      hasKeys(rows[i], const ['id', 'title', 'status', 'mode', 'due_at', 'position', 'locked_visibility', 'counts'], 'staff row');
      hasKeys(m(rows[i]['counts']), const ['unlocked', 'teams', 'submitted', 'graded', 'published'], 'staff counts');
      expect(l.staff.items[i].counts.submitted, m(rows[i]['counts'])['submitted']);
    }
    expect(l.staff.canManage, j['can_manage']);
  });

  test('staff project object', () {
    final j = fixture('project_detail');
    final p = PrjProject.fromJson(j);
    _sameProject(p, j, 'project_detail');
    hasKeys(j, const ['starter_files', 'locked_visibility', 'version', 'published_at', 'requirements', 'counts', 'can_manage', 'can_grade'], 'project_detail');
    expect(p.version, j['version']);
    expect(p.requirements, hasLength((j['requirements'] as List).length));
    expect(p.requirements.first.target, isNotNull);
    expect((p.canManage, p.canGrade), (j['can_manage'], j['can_grade']));
    // a PUT built from what was read sends the same rubric back
    final body = PrjDraft.from(p).toBody(version: p.version);
    expect((body['criteria'] as List), hasLength(p.criteria.length));
    expect(body['version'], j['version']);
  });

  test('student /me: locked', () {
    final j = fixture('project_me_locked');
    final me = PrjMe.fromJson(j);
    expect(me, isA<PrjMeLocked>());
    hasKeys(j, ['locked', ..._lockedKeys.where((k) => k != 'locked')], 'project_me_locked');
    for (final k in ['title', 'brief', 'project', 'team', 'workspace', 'submissions', 'grade', 'due_at', 'files']) {
      expect(j.containsKey(k), isFalse, reason: 'a locked /me must not carry "$k"');
    }
  });

  test('student /me: unlocked, with a published grade and submissions', () {
    final j = fixture('project_me');
    final me = PrjMe.fromJson(j) as PrjMeUnlocked;
    hasKeys(j, const ['locked', 'project', 'team', 'workspace', 'submissions', 'grade', 'can_submit', 'submit_block', 'due_effective', 'state'], 'project_me');
    _sameProject(me.project, m(j['project']), 'project_me.project');
    final ws = m(j['workspace']);
    expect(me.files.map((f) => f.path), [for (final f in ms(ws['files'])) f['path']]);
    for (final f in ms(ws['files'])) {
      hasKeys(f, const ['path', 'kind', 'language', 'rev', 'size', 'updated_by', 'updated_at'], 'workspace file');
    }
    final subs = ms(j['submissions']);
    expect(me.submissions, hasLength(subs.length));
    for (var i = 0; i < subs.length; i++) {
      _sameSub(me.submissions[i], subs[i], 'submission $i');
    }
    final g = m(j['grade']);
    hasKeys(g, const ['scores', 'subtotal', 'penalty', 'final', 'max_points', 'feedback', 'published_at'], 'grade');
    expect(me.grade?.finalPoints, (g['final'] as num).toDouble());
    expect(me.grade?.scores?.length, (g['scores'] as Map).length);
    expect(me.state.wire, j['state']);
    expect(me.dueEffective, prjTime(j['due_effective']));
    expect(me.team?.members.map((x) => x.id), [for (final x in ms(m(j['team'])['members'])) x['id']]);
  });

  test('student /me: a self-formed team shows its join code and why submit is blocked', () {
    final j = fixture('project_me_team');
    final me = PrjMe.fromJson(j) as PrjMeUnlocked;
    expect(me.team?.joinCode, m(j['team'])['join_code']);
    expect(me.team?.joinCode, isNotEmpty);
    expect(me.canSubmit, j['can_submit']);
    expect(me.submitBlock, j['submit_block']);
    expect(me.submitBlock, isNotNull);
  });

  test('teams page', () {
    final j = fixture('project_teams');
    final t = PrjTeamsBody.fromJson(j);
    final rows = ms(j['teams']);
    expect(t.teams.map((x) => x.id), [for (final r in rows) r['id']]);
    for (var i = 0; i < rows.length; i++) {
      hasKeys(rows[i], const ['id', 'number', 'name', 'solo', 'locked', 'due_override_at', 'reopen_until', 'status', 'members'], 'team');
      expect(t.teams[i].status.wire, rows[i]['status']);
      expect(t.teams[i].members.map((x) => x.id), [for (final x in ms(rows[i]['members'])) x['id']]);
      for (final x in ms(rows[i]['members'])) {
        hasKeys(x, const ['id', 'name', 'avatar', 'unlocked', 'role'], 'team member');
      }
    }
    expect(t.unassigned.map((x) => x.id), [for (final x in ms(j['unassigned'])) x['id']]);
    expect(t.unassigned.every((x) => !x.isLeader), isTrue);
  });

  test('grading queue', () {
    final j = fixture('project_grading');
    final q = PrjQueue.fromJson(j);
    hasKeys(j, const ['counts', 'items', 'next_cursor'], 'project_grading');
    hasKeys(m(j['counts']), const ['awaiting', 'returned', 'graded', 'published', 'not_submitted'], 'queue counts');
    expect(q.counts.awaiting, m(j['counts'])['awaiting']);
    final rows = ms(j['items']);
    expect(q.items, hasLength(rows.length));
    for (var i = 0; i < rows.length; i++) {
      hasKeys(rows[i], const ['team', 'latest_submission', 'grade_state'], 'queue item');
      expect(q.items[i].state.wire, rows[i]['grade_state']);
      expect(q.items[i].team.id, m(rows[i]['team'])['id']);
      final ls = rows[i]['latest_submission'];
      expect(q.items[i].latest == null, ls == null);
      if (ls != null) expect(q.items[i].latest?.submittedAt, prjTime(m(ls)['at']));
    }
    expect(q.nextCursor, j['next_cursor']);
  });

  for (final name in ['project_review', 'project_grade']) {
    test('review body: $name', () {
      final j = fixture(name);
      final r = PrjReview.fromJson(j);
      hasKeys(j, const ['project_rubric', 'team', 'submission', 'files', 'history', 'contribution', 'grades', 'suggested_penalty', 'version'], name);
      hasKeys(m(j['project_rubric']), const ['criteria', 'max_points', 'grade_mode', 'show_rubric', 'late_policy', 'late_penalty_pct'], 'rubric');
      expect(r.rubric.criteria, hasLength((m(j['project_rubric'])['criteria'] as List).length));
      expect(r.version, j['version']);
      expect(r.team.id, m(j['team'])['id']);
      expect(r.files.map((f) => f.path), [for (final f in ms(j['files'])) f['path']]);
      expect(r.files.first.content, ms(j['files']).first['content']);
      expect(r.history, hasLength((j['history'] as List).length));
      expect(r.suggestedPenalty, (j['suggested_penalty'] as num).toDouble());
      for (final c in ms(j['contribution'])) {
        hasKeys(c, const ['student', 'saves', 'runs', 'files', 'versions', 'submissions', 'last_at'], 'contribution');
      }
      expect(r.contribution.map((c) => c.studentId), [for (final c in ms(j['contribution'])) m(c['student'])['id']]);
      final grades = ms(j['grades']);
      expect(r.grades, hasLength(grades.length));
      for (final g in grades) {
        hasKeys(g, const ['student_id', 'scores', 'subtotal', 'penalty_auto', 'penalty', 'penalty_override_reason', 'final', 'feedback',
          'private_note', 'graded_by', 'graded_at', 'published_at'], 'grade row');
        final p = r.gradeOf(g['student_id'] as int)!;
        expect(p.finalPoints, (g['final'] as num).toDouble());
        expect(p.privateNote, g['private_note'] ?? '');
      }
    });
  }

  test('the saved grade is a graded review with scores', () {
    final r = PrjReview.fromJson(fixture('project_grade'));
    expect(r.grades, isNotEmpty);
    expect(r.grades.first.scores, isNotEmpty);
    expect(r.team.status, PrjTeamStatus.graded);
  });

  test('submit answers the submission and the refreshed /me', () {
    final j = fixture('project_submit');
    final r = PrjSubmitResult.fromJson(j);
    hasKeys(j, const ['submission', 'me'], 'project_submit');
    _sameSub(r.submission, m(j['submission']), 'submission');
    expect(r.me, isA<PrjMeUnlocked>());
    expect((r.me as PrjMeUnlocked).submissions, isNotEmpty);
  });
}
