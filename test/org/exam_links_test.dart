// A6: the exam links of a course (exam_links.dart): parsing the frozen `exam-links` payload, grouping by lesson /
// live / video / course, the state texts in both languages, and the store's ONE call per course.
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/exam_links.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';

Map<String, dynamic> _item(
  int id,
  String kind, {
  int? session,
  int? material,
  String role = 'regular',
  Map<String, dynamic>? my = const {'attempts': 0, 'best_percentage': null, 'state': 'not_taken'},
  Map<String, dynamic>? certificate,
  int maxAttempts = 1,
}) => {
  'exam_id': id,
  'title': 'Exam $id',
  'scope_kind': kind,
  'session_id': session,
  'material_id': material,
  'role': role,
  'passing_percent': 60,
  'max_attempts': maxAttempts,
  'certificate': certificate,
  if (my != null) 'my': my,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    AppConfig.lang = 'en';
    ExamLinksStore.instance.reset();
  });

  test('shared items: the count, the courses the person may see, and the switch hides the chip', () {
    final links = ExamLinks.parse({
      'items': [
        {..._item(1, 'course'), 'shared': true, 'shared_count': 3, 'home': true, 'courses': [{'id': 7, 'title': 'Math'}, {'id': 8, 'title': 'Physics'}]},
        _item(2, 'course'),
      ],
    });
    final a = links.items[0], b = links.items[1];
    expect(a.sharing.shared, isTrue);
    expect(a.sharing.total, 3);
    expect([for (final c in a.sharing.courses) c.title], ['Math', 'Physics']);
    expect(a.sharing.hidden, 1);   // a student sees only their own courses, plus the count
    expect(a.showShared, isTrue);
    expect(b.sharing.shared, isFalse);
    expect(b.showShared, isFalse);
    AppConfig.disableList = ['exam.shared_courses'];
    addTearDown(() => AppConfig.disableList = []);
    expect(a.showShared, isFalse);
  });

  test('parses the frozen payload', () {
    final links = ExamLinks.parse({
      'items': [
        _item(1, 'session', session: 10, certificate: {'id': 3, 'title': 'Cert'}, my: {'attempts': 1, 'best_percentage': 72.5, 'state': 'passed'}),
      ],
    });
    final l = links.items.single;
    expect(l.examId, 1);
    expect(l.sessionId, 10);
    expect(l.materialId, isNull);
    expect(l.certificateTitle, 'Cert');
    expect(l.state, ExamLinkState.passed);
    expect(l.bestPercentage, 72.5);
    expect(l.hasMy, isTrue);
  });

  test('junk, empty and missing bodies give no links', () {
    expect(ExamLinks.parse(null).items, isEmpty);
    expect(ExamLinks.parse({'items': 'x'}).items, isEmpty);
    expect(ExamLinks.parse({'items': [{'title': 'no id'}]}).items, isEmpty);
  });

  test('groups by lesson, live, video and course; the entry exam and staff rows are not shown', () {
    final links = ExamLinks.parse({
      'items': [
        _item(1, 'session', session: 10),
        _item(2, 'live', session: 11),
        _item(3, 'material', material: 99, session: 10),
        _item(4, 'course'),
        _item(5, 'course', role: 'entry'),
        _item(6, 'session', session: 10, my: null), // staff view: no `my`
      ],
    });
    expect(links.forSession(10).map((l) => l.examId), [1]);
    expect(links.forSession(11).map((l) => l.examId), [2]);
    expect(links.forMaterial(99).map((l) => l.examId), [3]);
    expect(links.course.map((l) => l.examId), [4]);
    expect(links.linksFor(sessionId: 10).map((l) => l.examId), [1]);
    expect(links.linksFor(materialId: 99).map((l) => l.examId), [3]);
    expect(links.linksFor().map((l) => l.examId), [4]);
    expect(links.forSession(404), isEmpty);
  });

  test('states decide whether the exam can be opened', () {
    ExamLink of(String state, {int attempts = 0, int max = 2}) =>
        ExamLink.parse(_item(1, 'course', maxAttempts: max, my: {'attempts': attempts, 'state': state}))!;
    expect(of('not_taken').canOpen, isTrue);
    expect(of('failed', attempts: 1).canOpen, isTrue);
    expect(of('failed', attempts: 2).canOpen, isFalse);
    expect(of('failed', attempts: 2).exhausted, isTrue);
    expect(of('pending').canOpen, isFalse);
    expect(of('passed').canOpen, isFalse);
    expect(of('whatever').state, ExamLinkState.notTaken);
  });

  test('texts in both languages', () {
    final failed = ExamLink.parse(_item(1, 'course', my: {'attempts': 1, 'best_percentage': 40, 'state': 'failed'}, maxAttempts: 3))!;
    AppConfig.lang = 'en';
    expect(examLinkStateText(failed), 'Not passed yet');
    expect(examLinkActionText(failed), 'Try again');
    expect(examLinkFacts(failed), 'Pass at 60% · 2 of 3 attempts left · Best 40%');
    AppConfig.lang = 'ar';
    expect(examLinkStateText(failed), 'لم تنجح بعد');
    expect(examLinkActionText(failed), 'حاول مرة أخرى');
    expect(examLinkFacts(failed), contains('٪'));
    final pending = ExamLink.parse(_item(2, 'course', my: {'attempts': 1, 'state': 'pending'}))!;
    expect(examLinkStateText(pending), 'قيد المراجعة');
  });

  test('the store makes one call per course for any number of readers', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final api = FakeApi({
      'GET /api/v1/courses/7/exam-links': (_) => {
        'items': [_item(1, 'session', session: 10), _item(2, 'material', material: 5)],
      },
    }, latency: const Duration(milliseconds: 1));
    api.install();
    addTearDown(api.uninstall);
    await ApiClient().primeSession();

    final store = ExamLinksStore.instance..reset();
    final all = await Future.wait([store.load(7), store.load(7), store.load(7)]);
    await store.load(7);
    expect(api.calls.where((c) => c.path.endsWith('/exam-links')).length, 1);
    expect(all.first.forSession(10).length, 1);
    expect(store.peek(7).forMaterial(5).length, 1);

    await store.load(7, force: true);
    expect(api.calls.where((c) => c.path.endsWith('/courses/7/exam-links')).length, 2);
  });
}
