// The student's project pages (lib/features/courses/projects/prj_course_section, prj_locked_card, prj_student_page,
// prj_submit_sheet, prj_grade_card, prj_team_join_sheet): a locked payload draws NO project text; layout at 320x640 and
// 1400x900, ar / en, text scale 1.3, with worst-case values; the section's own load; the sheets' refusals.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/projects/prj_api.dart';
import 'package:flutter_education_app/features/courses/projects/prj_course_section.dart';
import 'package:flutter_education_app/features/courses/projects/prj_grade_card.dart';
import 'package:flutter_education_app/features/courses/projects/prj_locked_card.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';
import 'package:flutter_education_app/features/courses/projects/prj_student_page.dart';
import 'package:flutter_education_app/features/courses/projects/prj_submit_sheet.dart';
import 'package:flutter_education_app/features/courses/projects/prj_team_join_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

import '../layout_harness.dart';

const _long = 'مشروع تخرج طويل جدًا جدًا بعنوان لا ينتهي أبدًا ويتجاوز عرض الشاشة Extremely_long_unbreakable_project_title_without_any_spaces_at_all_1234567890';

Map<String, dynamic> _lockedJson({bool smuggle = false}) => {
      'id': 5,
      'position': 1,
      'locked': true,
      if (smuggle) ...{'title': 'SECRET-TITLE', 'brief': 'SECRET-BRIEF', 'due_at': '2026-12-24T17:00:00Z', 'mode': 'group', 'description': 'SECRET-DESC'},
      'requirements': [
        {
          'kind': 'exam_passed',
          'ref_id': 812,
          'done': false,
          'label_ar': 'اجتز اختبار «الوحدة الأولى»',
          'label_en': 'Pass the exam “Unit 1”',
          'target': {'type': 'exam', 'exam_id': 812},
        },
        {'kind': 'session_completed', 'ref_id': 7, 'done': true, 'label_ar': 'أنهِ الدروس حتى «المتغيرات»', 'label_en': 'Finish the lessons up to “Variables”', 'target': {'type': 'session', 'session_id': 7}},
        {'kind': 'opens_at', 'ref_id': null, 'done': false, 'label_ar': 'يفتح في ٢٠ ديسمبر', 'label_en': 'Opens 20 Dec', 'at': '2026-12-20T18:00:00Z', 'target': null},
      ],
      'unlocked_count': 1,
      'total_count': 3,
    };

PrjLockedCard _locked({bool smuggle = false}) => PrjCard.fromJson(_lockedJson(smuggle: smuggle)) as PrjLockedCard;

PrjUnlockedCard _card({String title = 'Project', PrjState state = PrjState.notSubmitted, PrjMode mode = PrjMode.individual, PrjCardGrade? grade, DateTime? due}) =>
    PrjUnlockedCard(
      id: 6,
      position: 2,
      title: title,
      brief: title,
      mode: mode,
      status: PrjStatus.published,
      dueAt: due ?? DateTime.now().toUtc().add(const Duration(hours: 5)),
      dueEffective: due ?? DateTime.now().toUtc().add(const Duration(hours: 5)),
      state: state,
      grade: grade,
      team: mode == PrjMode.group ? const PrjCardTeam(id: 9, number: 2, name: _long) : null,
    );

PrjMeUnlocked _me({
  PrjMode mode = PrjMode.group,
  PrjTeam? team,
  bool withGrade = false,
  bool returned = false,
  String title = _long,
  PrjTeamFormation formation = PrjTeamFormation.self,
}) {
  final project = PrjProject(
    id: 6,
    courseId: 1,
    title: title,
    brief: _long,
    description: List.filled(12, _long).join('\n\n'),
    status: PrjStatus.published,
    mode: mode,
    teamMin: 2,
    teamMax: 4,
    teamFormation: formation,
    dueAt: DateTime.now().toUtc().add(const Duration(hours: 5)),
    latePolicy: PrjLatePolicy.penalty,
    latePenaltyPct: 10,
    lateCutoffAt: DateTime.now().toUtc().add(const Duration(days: 3)),
    maxPoints: 20,
    showRubric: true,
    criteria: [
      for (var i = 1; i <= 6; i++) PrjCriterion(id: i, title: '$_long $i', description: _long, points: 5, position: i),
    ],
    attachments: [for (var i = 0; i < 4; i++) PrjAttachment(id: i + 1, name: '$_long$i.pdf', size: 3 << 20)],
  );
  return PrjMeUnlocked(
    project: project,
    team: team,
    files: [for (var i = 0; i < 3; i++) PrjWorkspaceFile(path: 'f$i.py')],
    submissions: [
      PrjSubmission(
        id: 2,
        number: 2,
        submittedAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
        lateDays: 2,
        status: returned ? 'returned' : 'submitted',
        note: _long,
        returnNote: returned ? _long : null,
      ),
      PrjSubmission(id: 1, number: 1, submittedAt: DateTime.now().toUtc().subtract(const Duration(days: 2))),
    ],
    grade: withGrade
        ? PrjMyGrade(scores: {for (var i = 1; i <= 6; i++) i: 4.5}, subtotal: 27, penalty: 2.7, finalPoints: 18.5, maxPoints: 20, feedback: List.filled(8, _long).join(' '), publishedAt: DateTime.now().toUtc())
        : null,
    canSubmit: true,
    dueEffective: DateTime.now().toUtc().add(const Duration(hours: 5)),
    state: withGrade ? PrjState.graded : (returned ? PrjState.returned : PrjState.submitted),
  );
}

PrjTeam _team({bool solo = false}) => PrjTeam(
      id: 9,
      number: 2,
      name: _long,
      solo: solo,
      joinCode: 'K7Q2MX',
      members: [for (var i = 0; i < 6; i++) PrjMember(id: i + 1, name: i == 0 ? _long : 'عضو $i', role: i == 0 ? 'leader' : 'member')],
    );

Widget _body(PrjMeUnlocked me) => SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: PrjStudentBody(
        me: me,
        onOpenWorkspace: () {},
        onSubmit: () {},
        onOpenAttachment: (_) {},
        onCreateTeam: () {},
        onJoinTeam: () {},
        onLeaveTeam: () {},
      ),
    );

void main() {
  setUp(() => AppConfig.lang = 'en');

  group('locked: no project text', () {
    testWidgets('a locked payload that smuggles project fields draws none of them', (tester) async {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        final json = _lockedJson(smuggle: true);
        final items = PrjStudentList.fromJson({'items': [json], 'can_manage': false}).items;
        await tester.pumpWidget(layoutHost(SingleChildScrollView(child: PrjCourseSectionView(items: items))));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.textContaining('SECRET'), findsNothing);
        expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
        // the checklist: two lines open, one done, and «1 of 3»
        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
        expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNWidgets(2));
        expect(find.textContaining(lang == 'ar' ? '١ من ٣' : '1 of 3'), findsOneWidget);
        expect(find.textContaining(lang == 'ar' ? 'مشروع الدورة ١ — مقفل' : 'Course project 1 — locked'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a locked /me answer opens the card page with nothing of the project', (tester) async {
      AppConfig.lang = 'en';
      final api = FakePrjApi(meAnswer: PrjMe.fromJson(_lockedJson(smuggle: true)));
      await tester.pumpWidget(layoutHost(PrjStudentPage(courseId: 1, projectId: 5, api: api), scaffold: false));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(api.calls, ['me(1,5)']);
      expect(find.textContaining('SECRET'), findsNothing);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(find.textContaining('Open the workspace'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a line with a target opens it; a done line and a line without one do not', (tester) async {
      AppConfig.lang = 'en';
      final opened = <PrjTarget>[];
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: PrjLockedCardView(card: _locked(), onOpenTarget: opened.add))));
      await tester.tap(find.textContaining('Pass the exam'));
      await tester.tap(find.textContaining('Finish the lessons'));
      await tester.tap(find.textContaining('Opens 20 Dec'));
      expect(opened.map((t) => t.examId), [812]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('layout', (tester) async {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(padding: const EdgeInsets.all(12), child: PrjLockedCardView(card: _locked(), onOpenTarget: (_) {})));
    });
  });

  group('course section', () {
    test('countdown: only inside 48 h, hours then minutes', () {
      final now = DateTime.utc(2026, 12, 17, 12);
      AppConfig.lang = 'en';
      expect(prjCountdown(now.add(const Duration(hours: 47)), now), '47 hours left');
      expect(prjCountdown(now.add(const Duration(hours: 1)), now), '1 hour left');
      expect(prjCountdown(now.add(const Duration(minutes: 20)), now), '20 minutes left');
      expect(prjCountdown(now.add(const Duration(hours: 49)), now), isNull);
      expect(prjCountdown(now.subtract(const Duration(hours: 1)), now), isNull);
    });

    testWidgets('loads the list; open and workspace callbacks fire; a staff answer draws nothing', (tester) async {
      AppConfig.lang = 'en';
      final api = FakePrjApi(listAnswer: PrjList(student: PrjStudentList(items: [_locked(), _card(title: 'Calculator')])));
      final opened = <int>[], work = <int>[];
      await tester.pumpWidget(layoutHost(SingleChildScrollView(
          child: PrjCourseSection(courseId: 1, api: api, onOpen: opened.add, onOpenWorkspace: work.add))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(api.calls, ['list(1)']);
      expect(find.text('Calculator'), findsWidgets);
      await tester.tap(find.text('Open the workspace'));
      expect(work, [6]);
      await tester.tap(find.text('Calculator').first);
      expect(opened, [6]);
      await tester.pumpWidget(const SizedBox());

      final staff = FakePrjApi(listAnswer: const PrjList(isStaff: true));
      await tester.pumpWidget(layoutHost(PrjCourseSection(courseId: 1, api: staff)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(PrjLockedCardView), findsNothing);
      expect(find.byType(PrjUnlockedCardView), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a failed load shows the error with a retry', (tester) async {
      AppConfig.lang = 'en';
      final api = FakePrjApi()
        ..error = const ApiException(statusCode: 403, type: ApiErrorType.forbidden, message: 'x', code: 'feature_disabled')
        ..failOnce = true;
      await tester.pumpWidget(layoutHost(PrjCourseSection(courseId: 1, api: api)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(AppErrorState), findsOneWidget);
      expect(api.calls, ['list(1)']);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('layout: locked + open cards, worst case', (tester) async {
      final items = <PrjCard>[
        _locked(),
        _card(title: _long, state: PrjState.graded, mode: PrjMode.group, grade: const PrjCardGrade(finalPoints: 18.5, maxPoints: 20)),
        _card(title: 'x', state: PrjState.returned, due: DateTime.now().toUtc().subtract(const Duration(days: 3))),
      ];
      await expectNoLayoutErrors(
          tester, () => SingleChildScrollView(padding: const EdgeInsets.all(12), child: PrjCourseSectionView(items: items, onOpen: (_) {}, onOpenWorkspace: (_) {}, onOpenTarget: (_) {})));
    });
  });

  group('project page', () {
    testWidgets('layout: group, team, returned, with a grade', (tester) async {
      await expectNoLayoutErrors(tester, () => _body(_me(team: _team(), returned: true, withGrade: true)), scaffold: true);
    });

    testWidgets('layout: group without a team, formation self / teacher', (tester) async {
      await expectNoLayoutErrors(tester, () => _body(_me()));
      await expectNoLayoutErrors(tester, () => _body(_me(formation: PrjTeamFormation.teacher)));
    });

    testWidgets('layout: individual, one-letter title', (tester) async {
      await expectNoLayoutErrors(tester, () => _body(_me(mode: PrjMode.individual, title: 'x')));
    });

    testWidgets('the page loads /me and shows the workspace button; tap calls onOpenWorkspace', (tester) async {
      AppConfig.lang = 'en';
      final api = FakePrjApi(meAnswer: _me(mode: PrjMode.individual, title: 'Calculator'));
      PrjMeUnlocked? opened;
      await tester.pumpWidget(layoutHost(PrjStudentPage(courseId: 1, projectId: 6, api: api, onOpenWorkspace: (m) => opened = m), scaffold: false));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Calculator'), findsWidgets);
      await tester.tap(find.text('Open the workspace'));
      expect(opened?.project.id, 6);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('descriptionBuilder replaces the plain description', (tester) async {
      AppConfig.lang = 'en';
      await tester.pumpWidget(layoutHost(SingleChildScrollView(
          child: PrjStudentBody(me: _me(mode: PrjMode.individual, title: 'T'), descriptionBuilder: (c, md) => const Text('MD-VIEW')))));
      expect(find.text('MD-VIEW'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a group student without a team cannot open the workspace', (tester) async {
      AppConfig.lang = 'en';
      await tester.pumpWidget(layoutHost(SingleChildScrollView(child: PrjStudentBody(me: _me(title: 'T'), onOpenWorkspace: () {}, onSubmit: () {}))));
      final btn = tester.widget<AppButton>(find.widgetWithText(AppButton, 'Open the workspace'));
      expect(btn.onPressed, isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('grade card', () {
    testWidgets('layout', (tester) async {
      final g = _me(withGrade: true, team: _team());
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(padding: const EdgeInsets.all(12), child: PrjGradeCard(grade: g.grade!, criteria: g.project.criteria, lateDays: 2)));
    });

    testWidgets('no rubric scores: no breakdown, penalty line named', (tester) async {
      AppConfig.lang = 'en';
      await tester.pumpWidget(layoutHost(PrjGradeCard(
          grade: const PrjMyGrade(subtotal: 20, penalty: 2, finalPoints: 18, maxPoints: 20), criteria: const [PrjCriterion(id: 1, title: 'Style', points: 5)], lateDays: 1)));
      expect(find.text('Style'), findsNothing);
      expect(find.textContaining('Late penalty: 2'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('sheets', () {
    testWidgets('layout: submit, join, create', (tester) async {
      await expectNoLayoutErrors(tester, () => PrjSubmitSheet(me: _me(team: _team()), submit: (_) async {}));
      await expectNoLayoutErrors(tester, () => PrjTeamJoinSheet(join: (_) async {}));
      await expectNoLayoutErrors(tester, () => PrjTeamCreateSheet(create: (_) async {}));
    });

    testWidgets('submit: passes the note; a refusal stays in the sheet in its own sentence', (tester) async {
      AppConfig.lang = 'en';
      String? sent;
      var fail = true;
      await tester.pumpWidget(layoutHost(PrjSubmitSheet(
          me: _me(team: _team()),
          submit: (n) async {
            sent = n;
            if (fail) throw const ApiException(statusCode: 409, type: ApiErrorType.conflict, message: 'x', code: 'team_too_small');
          })));
      await tester.enterText(find.byType(TextField), 'done');
      await tester.tap(find.text('Submit again').last);
      await tester.pump(const Duration(milliseconds: 100));
      expect(sent, 'done');
      expect(find.textContaining('smaller than the minimum'), findsOneWidget);
      fail = false;
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('join: a short code is refused without a call; a wrong code shows the server sentence', (tester) async {
      AppConfig.lang = 'en';
      final codes = <String>[];
      await tester.pumpWidget(layoutHost(PrjTeamJoinSheet(join: (c) async {
        codes.add(c);
        throw const ApiException(statusCode: 409, type: ApiErrorType.conflict, message: 'x', code: 'join_code_invalid');
      })));
      await tester.enterText(find.byType(TextField), 'ab');
      await tester.tap(find.text('Join').last);
      await tester.pump();
      expect(codes, isEmpty);
      await tester.enterText(find.byType(TextField), 'k7q2mx');
      await tester.tap(find.text('Join').last);
      await tester.pump(const Duration(milliseconds: 100));
      expect(codes, ['K7Q2MX']);
      expect(find.textContaining('not right'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}

