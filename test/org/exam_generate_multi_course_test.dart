// D-2463: «توليد بالذكاء» on an exam of several courses — the Sources step lists every course's documents and
// materials under its name, one job runs per course with picked content (one after another, the question counts
// shared out), and the ready questions of every job come back as one result, each item with its own job.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/exams/exam_gen_api.dart';
import 'package:flutter_education_app/features/exams/exam_generate.dart';
import 'package:flutter_education_app/features/exams/exam_generate_wizard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart';

Map<String, dynamic> _q(int course, int n) => {
      'n': n,
      'type': 'mcq_single',
      'prompt': 'Question $n of course $course about the chosen chapter?',
      'options': [
        {'id': 'a', 'text': 'One'},
        {'id': 'b', 'text': 'Two'},
      ],
      'answer': 'a',
      'points': 1,
      'difficulty': 'easy',
      'state': 'ok',
    };

Map<String, dynamic> _job(int course, int count) => {
      'id': 50 + course,
      'course_id': course,
      'state': 'done',
      'progress': {'done': count, 'total': count, 'phase': 'done', 'percent': 100, 'ready': count, 'failed': 0},
      'params': {'v': 2},
      'questions': [for (var i = 0; i < count; i++) _q(course, i)],
      'warnings': <Map<String, dynamic>>[],
      'cancelled': false,
      'claimed': false,
      'mode': 'sections',
    };

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
  });
  setUp(() => AppConfig.lang = 'en');

  test('the counts are shared out between the courses, the remainder going round', () {
    final rows = [GenTypeRow('mcq_single', enabled: true, count: 5), GenTypeRow('true_false', enabled: true, count: 1), GenTypeRow('essay', count: 4)];
    final a = genSplitRows(rows, 2, 0), b = genSplitRows(rows, 2, 1);
    expect([for (final r in a) r.effectiveCount], [3, 0, 0]);
    expect([for (final r in b) r.effectiveCount], [2, 1, 0]);   // the one true / false goes to the second course
    expect(genSplitRows(rows, 1, 0), same(rows));
  });

  testWidgets('two courses: both listed, one job each, the questions merged', (tester) async {
    final created = <Map<String, dynamic>>[];
    final claimed = <int>[];
    final api = FakeApi({
      'GET /api/v1/rag/documents': (o) {
        final c = int.parse(o.uri.queryParameters['course_id']!);
        return {
          'items': [
            {'id': c == 7 ? 3 : 4, 'course_id': c, 'scope': 'course', 'status': 'ready', 'title': c == 7 ? 'Biology notes' : 'Chemistry notes'}
          ]
        };
      },
      'GET /api/v1/rag/courses/7/materials': (_) => {'items': []},
      'GET /api/v1/rag/courses/8/materials': (_) => {
            'items': [
              {'id': 21, 'title': 'Lab sheet', 'file_name': 'lab.pdf', 'size': 2048}
            ]
          },
      'GET /api/v1/rag/courses/7/outline': (_) => {
            'documents': [
              {'id': 3, 'title': 'Biology notes', 'pages': 4}
            ],
            'sections': [
              {'id': 9, 'document_id': 3, 'title': 'Plants'}
            ],
          },
      'GET /api/v1/rag/courses/8/outline': (_) => {
            'documents': [
              {'id': 4, 'title': 'Chemistry notes', 'pages': 3}
            ],
            'sections': [
              {'id': 10, 'document_id': 4, 'title': 'Acids'}
            ],
          },
      'POST /api/v1/rag/exam-gen': (o) {
        final body = Map<String, dynamic>.from(o.data as Map);
        created.add(body);
        final c = body['course_id'] as int;
        return _job(c, 5);
      },
      'GET /api/v1/rag/exam-gen/57': (_) => _job(7, 5),
      'GET /api/v1/rag/exam-gen/58': (_) => _job(8, 5),
      'POST /api/v1/rag/exam-gen/57/claim': (_) {
        claimed.add(57);
        return _job(7, 5);
      },
      'POST /api/v1/rag/exam-gen/58/claim': (_) {
        claimed.add(58);
        return _job(8, 5);
      },
    }, latency: const Duration(milliseconds: 1))
      ..install();
    addTearDown(api.uninstall);
    await ApiClient().primeSession();
    tester.view
      ..physicalSize = const Size(1200, 2000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    ExamGenResult? got;
    await tester.pumpWidget(layoutHost(Builder(
        builder: (c) => Center(
              child: TextButton(
                  onPressed: () async => got = await Navigator.push<ExamGenResult>(
                      c,
                      MaterialPageRoute(
                          builder: (_) => Scaffold(
                              body: ExamGenWizard(
                                      courseId: 7, courses: const [(7, 'Biology'), (8, 'Chemistry')], pollEvery: const Duration(milliseconds: 20))))),
                  child: const Text('open')),
            ))));
    await tester.tap(find.text('open'));
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    await settle();
    // every course's content, under its name
    for (final s in ['Biology', 'Chemistry', 'Biology notes', 'Chemistry notes', 'Lab sheet']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    await tester.tap(find.text('Next'));
    await settle();
    // both courses' outlines, merged in one Chapters step
    expect(find.textContaining('Plants'), findsOneWidget);
    expect(find.textContaining('Acids'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Next'));
      await settle();
    }
    await tester.tap(find.textContaining('Generate 10'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    expect([for (final b in created) b['course_id']], [7, 8]);
    expect([for (final b in created) b['document_ids']], [
      [3],
      [4]
    ]);
    expect(claimed..sort(), [57, 58]);
    expect(got?.items.length, 10);
    expect(got!.questions.where((q) => q.prompt.contains('course 8')).length, 5);
    expect([got!.draftOf(0), got!.draftOf(9)], [57, 58]);
    await tester.pump(const Duration(seconds: 4));   // the toast's timer
  });

  testWidgets('layout: the grouped Sources step and the per-course progress line', (tester) async {
    Widget pad(Widget w) => SingleChildScrollView(padding: const EdgeInsets.all(16), child: w);
    const rows = [
      GenSourceRow(id: 3, title: 'A very long biology document title that keeps going past the edge of a phone', state: 'ready', selected: true),
      GenSourceRow(id: 5, title: 'Scanned chapter', state: 'processing', selected: false),
    ];
    await expectNoLayoutErrors(
        tester,
        () => pad(GenSourcesStep(
              loading: false,
              documents: const [],
              materials: const [],
              onToggle: (_) {},
              onUseMaterial: (_) {},
              onUpload: () {},
              onUploadTo: (_) {},
              onAll: () {},
              groups: const [
                GenSourceGroup(courseId: 7, name: 'Biology for the second secondary year, first term, with a long name', documents: rows),
                GenSourceGroup(courseId: 8, name: 'Chemistry', materials: [GenMaterial(id: 21, title: 'Lab sheet', size: 2048, sessionTitle: 'Week 3')]),
              ],
            )));
    await expectNoLayoutErrors(
        tester,
        () => pad(const GenSourcesStep(
              loading: false,
              documents: [],
              materials: [],
              onToggle: _noInt,
              onUseMaterial: _noMat,
              onUpload: _no,
              groups: [GenSourceGroup(courseId: 7, name: 'Biology'), GenSourceGroup(courseId: 8, name: 'Chemistry')],
            )));
    await expectNoLayoutErrors(
        tester,
        () => pad(GenProgressView(
              progress: const GenProgress(done: 2, total: 5, percent: 40, phase: 'writing', ready: 2),
              status: GenJobStatus.writing,
              courseLine: 'Course 2 of 3 · Biology for the second secondary year, first term, with a long name',
              readyBefore: 5,
              onUseReady: () {},
              onStop: () {},
            )));
  });
}

void _no() {}
void _noInt(int _) {}
void _noMat(GenMaterial _) {}
