// Course projects F2 (teacher authoring + teams): every widget at 320×640 and 1400×900, ar + en, text × 1.3, with
// the worst data — long titles and names, many teams, every option on — and the empty states.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/projects/prj_api.dart';
import 'package:flutter_education_app/features/courses/projects/prj_editor_form.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/features/courses/projects/prj_requirement_picker.dart';
import 'package:flutter_education_app/features/courses/projects/prj_rubric_editor.dart';
import 'package:flutter_education_app/features/courses/projects/prj_staff_list.dart';
import 'package:flutter_education_app/features/courses/projects/prj_teams_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';

const _long = 'مشروع نهائي متكامل لبناء تطبيق إدارة مكتبة الكلية بلغة بايثون مع قاعدة بيانات وواجهة رسومية وتقارير شهرية';
const _longName = 'عبد الرحمن محمد عبد الله الشربيني الإسكندراني';
const _unbroken = 'aVeryLongUnbrokenStudentNameWithoutAnySpacesAtAll_x_y_z_0123456789';

final _due = DateTime.utc(2026, 12, 30, 21, 59);

PrjStaffItem _item(int id, PrjStatus s, {String title = _long}) => PrjStaffItem(
      id: id,
      title: title,
      status: s,
      mode: id.isEven ? PrjMode.group : PrjMode.individual,
      dueAt: _due,
      position: id,
      lockedVisibility: id == 2 ? 'hidden' : 'card',
      counts: const PrjCounts(unlocked: 12345, teams: 999, submitted: 888, graded: 7, published: 6),
    );

PrjTeamsBody _teams() => PrjTeamsBody(
      teams: [
        for (var i = 1; i <= 7; i++)
          PrjTeam(
            id: i,
            number: i,
            name: i.isOdd ? '' : _long,
            locked: i == 2,
            dueOverrideAt: i == 3 ? _due : null,
            status: PrjTeamStatus.values[i % PrjTeamStatus.values.length],
            members: [
              for (var m = 0; m < (i % 4) + 1; m++)
                PrjMember(id: i * 10 + m, name: m == 0 ? _longName : (m == 1 ? _unbroken : 'سارة'), role: m == 0 ? 'leader' : 'member'),
            ],
          ),
      ],
      unassigned: [
        const PrjMember(id: 901, name: _longName),
        const PrjMember(id: 902, name: _unbroken, unlocked: false),
        const PrjMember(id: 903, name: ''),
      ],
    );

PrjProject _project() => PrjProject(
      id: 5,
      version: 2,
      title: _long,
      brief: '$_long $_long',
      description: '# عنوان\n\n$_long\n' * 20,
      status: PrjStatus.draft,
      mode: PrjMode.group,
      teamMin: 2,
      teamMax: 10,
      teamFormation: PrjTeamFormation.self,
      teamLockAt: _due,
      workspaceKinds: const ['python', 'cpp', 'document', 'files'],
      starterFiles: [PrjStarterFile(path: 'src/very/long/folder/name/with/many/parts/$_unbroken.py', content: 'print(1)\n' * 40)],
      opensAt: _due,
      dueAt: _due,
      latePolicy: PrjLatePolicy.penalty,
      latePenaltyPct: 12.5,
      lateCutoffAt: _due.add(const Duration(days: 3)),
      gradeModeSame: false,
      lockedVisibility: 'card',
      requirements: const [
        PrjRequirement(kind: PrjRequirementKind.examPassed, refId: 1, labelAr: 'اجتز اختبار «$_long»', labelEn: 'Pass the exam “$_long”'),
        PrjRequirement(kind: PrjRequirementKind.sessionCompleted, refId: 2, through: true, labelAr: 'أنهِ الدروس حتى «$_long»', labelEn: 'Finish lessons up to “$_long”'),
        PrjRequirement(kind: PrjRequirementKind.materialCompleted, refId: 3, labelAr: 'أكمل «$_unbroken»', labelEn: 'Complete “$_unbroken”'),
      ],
      criteria: [
        for (var i = 0; i < 6; i++) PrjCriterion(title: i == 0 ? _long : 'معيار $i', description: i == 0 ? _long : null, points: i == 0 ? 999.5 : 5),
      ],
      attachments: [
        const PrjAttachment(id: 1, name: '$_unbroken.pdf', size: 24 * 1024 * 1024),
        const PrjAttachment(id: 2, name: 'brief.docx', size: 900),
      ],
      canManage: true,
    );

FakePrjContentSource _content({bool empty = false}) => FakePrjContentSource(
      examItems: empty ? const [] : [for (var i = 1; i <= 12; i++) PrjPickItem(id: i, title: i == 1 ? _long : 'اختبار $i')],
      sessionItems: empty ? const [] : [for (var i = 1; i <= 12; i++) PrjPickItem(id: i, title: i == 1 ? _long : 'درس $i', meta: i == 2 ? 'Live session' : '')],
      materialItems: {1: [PrjPickItem(id: 50, title: _unbroken, meta: 'Video')]},
    );

void main() {
  setUp(() => AppConfig.lang = 'ar');

  testWidgets('staff list: worst-case cards and the empty state', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          PrjStaffListView(
            items: [for (final s in PrjStatus.values) _item(s.index + 1, s)],
            onNew: () {},
            onOpen: (_) {},
            onTeams: (_) {},
            onGrading: (_) {},
            onAction: (_, _) {},
          ),
          const PrjStaffListView(items: []),
          PrjStaffListView(items: [_item(9, PrjStatus.published, title: '')], canManage: false),
        ]),
      ),
    );
  });

  testWidgets('staff panel loads through the API', (tester) async {
    final api = FakePrjApi(listAnswer: PrjList(isStaff: true, staff: PrjStaffList(items: [_item(1, PrjStatus.published)], canManage: true)));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: PrjStaffPanel(courseId: 1, api: api, content: _content())));
    expect(api.calls.where((c) => c == 'list(1)'), isNotEmpty);
  });

  testWidgets('teams view: many teams, long names, waiting students; individual too', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          PrjTeamsView(body: _teams(), isGroup: true, teamMax: 3, onNewTeam: () {}, onRandom: () {}, onLockAll: () {}, onTeam: (_) {}, onAssign: (_) {}, onUnlock: (_) {}),
          PrjTeamsView(body: _teams(), isGroup: false, teamMax: 1),
          const PrjTeamsView(body: PrjTeamsBody(), isGroup: true, teamMax: 4),
        ]),
      ),
    );
  });

  testWidgets('teams page and its sheets', (tester) async {
    final api = FakePrjApi(teamsAnswer: _teams());
    await expectNoLayoutErrors(tester, () => PrjTeamsPage(courseId: 1, projectId: 5, api: api, title: _long, teamMax: 3), scaffold: false);
    final team = _teams().teams[1];
    await expectNoLayoutErrors(tester, () => PrjTeamSheet(team: team));
    await expectNoLayoutErrors(tester, () => PrjNewTeamSheet(students: _teams().unassigned, teamMax: 2));
    await expectNoLayoutErrors(tester, () => const PrjRandomSheet(students: 12345, teamMin: 2, teamMax: 10));
  });

  testWidgets('requirements: the list and the picker sheet', (tester) async {
    final items = [for (final r in _project().requirements) PrjReqEdit.fromRequirement(r)!];
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          PrjRequirementList(items: items, onAdd: () {}, onRemove: (_) {}, onThrough: (_, _) {}),
          PrjRequirementList(items: const [], onAdd: () {}, onRemove: (_) {}, onThrough: (_, _) {}),
        ]),
      ),
    );
    await expectNoLayoutErrors(tester, () => PrjRequirementSheet(courseId: 1, source: _content(), taken: items), frames: 4);
    await expectNoLayoutErrors(tester, () => PrjRequirementSheet(courseId: 1, source: _content(empty: true)), frames: 4);
  });

  testWidgets('rubric editor: empty and full', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          PrjRubricEditor(criteria: const [], maxPoints: 100, onChanged: (_) {}, onMaxPoints: (_) {}),
          PrjRubricEditor(criteria: _project().criteria, maxPoints: 0, onChanged: (_) {}, onMaxPoints: (_) {}),
        ]),
      ),
    );
  });

  testWidgets('previews: locked, hidden, unlocked', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          PrjLockedPreview(position: 12, lines: const [_long, _unbroken], opensAt: _due),
          const PrjLockedPreview(position: 1, lines: [], hidden: true),
          PrjUnlockedPreview(title: _long, brief: '$_long $_long', mode: PrjMode.group, dueAt: _due, maxPoints: 999.5, attachments: 10),
          const PrjUnlockedPreview(title: ''),
        ]),
      ),
    );
  });

  for (var step = 0; step < 6; step++) {
    testWidgets('editor step ${step + 1}: worst-case project', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => PrjEditorPage(courseId: 1, api: FakePrjApi(project: _project()), project: _project(), content: _content(), initialStep: step),
        scaffold: false,
      );
    });
  }

  testWidgets('editor: a new project, first step', (tester) async {
    await expectNoLayoutErrors(tester, () => PrjEditorPage(courseId: 1, api: FakePrjApi(), content: _content()), scaffold: false);
  });

  testWidgets('starter file sheet', (tester) async {
    await expectNoLayoutErrors(tester, () => PrjStarterSheet(file: _project().starterFiles.first, kinds: const ['python']));
  });
}
