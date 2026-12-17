// Course projects F2: the editor's draft. The create / PUT body carries EVERY field of the contract whatever step it
// is sent from, a PUT sends the version last read, and the draft survives moving between the wizard's steps.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/projects/prj_api.dart';
import 'package:flutter_education_app/features/courses/projects/prj_editor_form.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/features/courses/projects/prj_requirement_picker.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';

/// Records the draft of every create / PUT.
class _RecordingApi extends FakePrjApi {
  final created = <PrjDraft>[];
  final updated = <(PrjDraft, int)>[];

  @override
  Future<PrjProject> create(int courseId, PrjDraft draft) {
    created.add(draft);
    return super.create(courseId, draft);
  }

  @override
  Future<PrjProject> update(int courseId, int projectId, PrjDraft draft, {required int version}) {
    updated.add((draft, version));
    return super.update(courseId, projectId, draft, version: version);
  }
}

/// The contract's create / PUT keys (D:/platform/PROJECTS_CONTRACT.md «Writes»).
const _bodyKeys = <String>{
  'title', 'brief', 'description', 'mode', 'team_min', 'team_max', 'team_formation', 'team_lock_at', 'workspace_kinds',
  'starter_files', 'requirements', 'opens_at', 'due_at', 'late_policy', 'late_penalty_pct', 'late_cutoff_at', 'criteria',
  'max_points', 'grade_mode', 'show_rubric', 'locked_visibility',
};

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('PrjEditorState', () {
    test('the body has every field, from any step, and the PUT carries the version', () async {
      final api = _RecordingApi()..project = const PrjProject(id: 7, version: 3, status: PrjStatus.draft);
      final s = PrjEditorState();
      s.edit((x) => x.title = 'Calculator');
      await s.save(api, 1);
      expect(api.created, hasLength(1));
      expect(s.projectId, 7);
      expect(s.version, 3);
      expect(s.dirty, isFalse);

      // a change on the last steps only: the PUT still sends the title and everything else
      s.goTo(4);
      s.edit((x) => x
        ..criteria = const [PrjCriterion(title: 'Works', points: 8), PrjCriterion(title: 'Style', points: 2)]
        ..showRubric = false);
      expect(s.dirty, isTrue);
      await s.save(api, 1);
      expect(api.updated, hasLength(1));
      final (draft, version) = api.updated.single;
      expect(version, 3);
      final body = draft.toBody(version: version);
      expect(body.keys.toSet(), containsAll(_bodyKeys));
      expect(body['version'], 3);
      expect(body['title'], 'Calculator');
      expect(body['show_rubric'], false);
      expect(body['max_points'], 10.0);
      expect((body['criteria'] as List).length, 2);
    });

    test('a group project with requirements, starter files and a penalty sends them all', () {
      final due = DateTime.utc(2026, 12, 30, 21);
      final s = PrjEditorState(position: 2)
        ..edit((x) => x
          ..title = 'Team app'
          ..mode = PrjMode.group
          ..teamMin = 2
          ..teamMax = 5
          ..formation = PrjTeamFormation.self
          ..teamLockAt = DateTime.utc(2026, 12, 25)
          ..kinds = ['python', 'document']
          ..starters = [const PrjStarterFile(path: 'main.py', language: 'python', content: 'print(1)')]
          ..requirements = [
            const PrjReqEdit(kind: PrjRequirementKind.examPassed, refId: 812, title: 'Unit 1'),
            const PrjReqEdit(kind: PrjRequirementKind.sessionCompleted, refId: 40, through: true, title: 'Lesson 4'),
            const PrjReqEdit(kind: PrjRequirementKind.materialCompleted, refId: 77, through: true, title: 'Video'),
          ]
          ..opensAt = DateTime.utc(2026, 12, 20)
          ..dueAt = due
          ..latePolicy = PrjLatePolicy.penalty
          ..penaltyPct = 10
          ..lateCutoffAt = due.add(const Duration(days: 3))
          ..gradeSame = false
          ..lockedVisibility = 'hidden');
      for (var i = 0; i < 5; i++) {
        expect(s.validate(i), isNull, reason: 'step $i');
      }
      final b = s.toDraft().toBody();
      expect(b.keys.toSet(), containsAll(_bodyKeys));
      expect(b['mode'], 'group');
      expect(b['team_min'], 2);
      expect(b['team_max'], 5);
      expect(b['team_formation'], 'self');
      expect(b['team_lock_at'], isNotNull);
      expect(b['workspace_kinds'], ['python', 'document']);
      expect(b['starter_files'], [
        {'path': 'main.py', 'language': 'python', 'content': 'print(1)'}
      ]);
      expect(b['requirements'], [
        {'kind': 'exam_passed', 'ref_id': 812, 'through': false},
        {'kind': 'session_completed', 'ref_id': 40, 'through': true},
        {'kind': 'material_completed', 'ref_id': 77, 'through': false},
      ]);
      expect(b['late_policy'], 'penalty');
      expect(b['late_penalty_pct'], 10.0);
      expect(b['late_cutoff_at'], isNotNull);
      expect(b['grade_mode'], 'individual');
      expect(b['locked_visibility'], 'hidden');
      expect(b['max_points'], 100.0);
    });

    test('a saved project reopens with its fields; the steps check what they own', () {
      final p = PrjProject(
        id: 4,
        version: 9,
        title: 'Old',
        mode: PrjMode.group,
        teamMin: 3,
        teamMax: 6,
        status: PrjStatus.published,
        lockedVisibility: 'hidden',
        requirements: const [
          PrjRequirement(kind: PrjRequirementKind.examPassed, refId: 5, labelEn: 'Pass the exam “A”'),
          PrjRequirement(kind: PrjRequirementKind.opensAt),
        ],
      );
      final s = PrjEditorState(project: p);
      expect(s.reached, 5);
      expect(s.requirements, hasLength(1));
      expect(s.requirements.single.sentence, 'Pass the exam “A”');
      expect(s.toDraft().toBody(version: s.version)['version'], 9);
      expect(s.dirty, isFalse);

      s.edit((x) => x.title = ' ');
      expect(s.validate(0), isNotNull);
      s.edit((x) => x
        ..teamMin = 7
        ..teamMax = 3);
      expect(s.validate(2), isNotNull);
      s.edit((x) => x.kinds = []);
      expect(s.validate(3), isNotNull);
      s.edit((x) => x
        ..criteria = const [PrjCriterion(title: '', points: 3)]);
      expect(s.validate(4), isNotNull);
      expect(prjPathError('../x.py'), isNotNull);
      expect(prjPathError('src/main.py'), isNull);
    });
  });

  testWidgets('the draft survives step changes and the next save sends it whole', (tester) async {
    final api = _RecordingApi()..project = const PrjProject(id: 3, version: 1);
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(layoutHost(PrjEditorPage(courseId: 1, api: api, content: FakePrjContentSource()), scale: 1, scaffold: false));
    await tester.pump();

    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('prj.editor.title')), matching: find.byType(EditableText)), 'Calculator');
    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('prj.editor.brief')), matching: find.byType(EditableText)), 'Build it');
    await tester.tap(find.byKey(const ValueKey('prj.editor.next')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(api.created, hasLength(1));
    expect(api.created.single.title, 'Calculator');

    // step 2 → step 3: group
    await tester.tap(find.byKey(const ValueKey('prj.editor.next')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Group'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('prj.editor.formation.self')), findsOneWidget);

    // back to step 1: the fields kept what was typed
    await tester.tap(find.byKey(const ValueKey('prj.editor.back')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey('prj.editor.back')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Calculator'), findsOneWidget);
    expect(find.text('Build it'), findsOneWidget);

    // forward again: the save is a PUT with the server's version and every field
    await tester.tap(find.byKey(const ValueKey('prj.editor.next')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(api.updated, hasLength(1));
    final (draft, version) = api.updated.single;
    expect(version, 1);
    expect(draft.title, 'Calculator');
    expect(draft.brief, 'Build it');
    expect(draft.mode, PrjMode.group);
    expect(draft.toBody(version: version).keys.toSet(), containsAll(_bodyKeys));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
