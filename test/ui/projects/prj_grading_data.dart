// Plain-value data for the course projects' grading tests (F5): a group of three with long names, a two-criterion
// rubric with a late penalty, a submission two days late with code, a document and an upload, contribution numbers,
// and a queue with a team in every state.
import 'package:flutter_education_app/features/courses/projects/prj_api.dart';
import 'package:flutter_education_app/features/courses/projects/prj_models.dart';

const grMembers = [
  PrjMember(id: 1, name: 'عبد الرحمن محمد السيد الشربيني', role: 'leader'),
  PrjMember(id: 2, name: 'Mariam Abdelrahman Khalil'),
  PrjMember(id: 3, name: 'يوسف'),
];

const grRubric = PrjRubric(
  criteria: [
    PrjCriterion(id: 1, title: 'صحة البرنامج ومعالجة الحالات الحدّية في كل الدوال', description: 'يعمل على كل المدخلات', points: 12, position: 0),
    PrjCriterion(id: 2, title: 'التوثيق', points: 8, position: 1),
  ],
  maxPoints: 20,
  gradeModeSame: true,
  latePolicy: PrjLatePolicy.penalty,
  latePenaltyPct: 10,
);

final grSubmission = PrjSubmission(id: 21, number: 2, submittedAt: DateTime.utc(2026, 12, 18, 9), lateDays: 2, note: 'أضفنا اختبارات للحالات الحدية');

PrjReview grReview({
  List<PrjMember> members = grMembers,
  List<PrjGradeRow> grades = const [],
  bool submitted = true,
  PrjRubric rubric = grRubric,
}) =>
    PrjReview(
      rubric: rubric,
      team: PrjTeam(id: 9, number: 2, name: members.length > 1 ? 'الفريق الأزرق لتحليل بيانات الطقس' : '', solo: members.length == 1, members: members, status: PrjTeamStatus.submitted),
      submission: submitted ? grSubmission : null,
      files: const [
        PrjReviewFile(path: 'main.py', language: 'python', size: 40, content: 'def mean(xs):\n    return sum(xs) / len(xs)\n\nprint(mean([10, 15]))\n'),
        PrjReviewFile(path: 'report.md', kind: 'doc', language: 'markdown', size: 60, content: '# التقرير\n\nحسبنا **المتوسط** لكل محافظة.\n\n- القاهرة\n- Alexandria\n'),
        PrjReviewFile(path: 'data/weather_2015_2025_all_governorates.csv', kind: 'upload', size: 120000, link: 'https://example.test/f.csv'),
      ],
      history: submitted ? [grSubmission, PrjSubmission(id: 20, number: 1, submittedAt: DateTime.utc(2026, 12, 16, 9), status: 'superseded')] : const [],
      contribution: [
        for (final m in members)
          PrjContribution(studentId: m.id, name: m.name, saves: 12 * m.id, runs: 3 + m.id, files: m.id, versions: 1, submissions: 1, lastAt: DateTime.utc(2026, 12, 18, 8)),
      ],
      grades: grades,
      suggestedPenalty: 2,
      version: 4,
    );

final grQueue = PrjQueue(
  counts: const PrjQueueCounts(awaiting: 1, returned: 1, graded: 2, published: 1, notSubmitted: 1),
  items: [
    PrjQueueItem(team: const PrjTeam(id: 9, number: 2, name: 'الفريق الأزرق لتحليل بيانات الطقس', members: grMembers), latest: grSubmission, state: PrjGradeState.awaiting),
    PrjQueueItem(
      team: const PrjTeam(id: 10, number: 3, members: [PrjMember(id: 4, name: 'Nour'), PrjMember(id: 5, name: 'سارة أحمد')]),
      latest: PrjSubmission(id: 22, submittedAt: DateTime.utc(2026, 12, 17, 9)),
      state: PrjGradeState.graded,
    ),
    const PrjQueueItem(team: PrjTeam(id: 11, number: 4, solo: true, members: [PrjMember(id: 6, name: 'Omar')]), state: PrjGradeState.notSubmitted),
  ],
  nextCursor: 'c2',
);

FakePrjApi grApi({PrjReview? review}) => FakePrjApi(queueAnswer: grQueue, reviewAnswer: review ?? grReview());
