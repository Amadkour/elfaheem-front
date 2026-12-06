// VISUAL review renders of the teacher's Data Lab (Tea2Analysis lab / ask / col): 390x844 and 1360x900, Arabic and
// English, light, CAST demo data (the maths 3 group A sheet). Compared by eye with
// D:/platform/redesign-ref/ref/teacher/057_* … 059_*. Not a CI suite.
//
//   flutter test test/visual/redesign/t2/t5_lab_golden_test.dart --update-goldens [--plain-name lab]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_column_sheet.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_provider.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_requests.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../../../support/redesign/t2_fakes.dart';
import '../kit_golden_harness.dart';

Map<String, dynamic> _col(int id, String key, String label, {String kind = 'builtin', String? source, bool locked = false, String type = 'number'}) =>
    {'id': id, 'key': key, 'label': label, 'kind': kind, 'data_type': type, 'source': source, 'is_locked': locked, 'position': id, 'max_value': 100};

Map<String, dynamic> _grid() {
  const people = [
    ('فيصل العنزي', 96, 88), ('راكان الحربي', 100, 94), ('عبدالله الدوسري', 58, 41), ('سعد المطيري', 92, 80),
    ('نواف القحطاني', 75, 62), ('لؤي الزهراني', 88, 76), ('تركي السبيعي', 44, 35), ('جواد الغامدي', 97, 90),
  ];
  return {
    'course': {'id': 41, 'title': 'الرياضيات ٣ ثانوي، مجموعة أ'},
    'columns': [
      _col(1, 'attendance', 'الحضور', source: 'attendance'),
      _col(2, 'progress', 'التقدّم', source: 'progress'),
      _col(3, 'final', 'الدرجة النهائية', kind: 'calculated', locked: true),
    ],
    'rows': [
      for (var i = 0; i < people.length; i++)
        {
          'row_id': i + 1,
          'student_id': 100 + i,
          'name': people[i].$1,
          'values': {'attendance': people[i].$2, 'progress': people[i].$3, 'final': (people[i].$2 + people[i].$3) / 2},
        },
    ],
    'total': people.length,
    'students_total': people.length,
    'summary': {
      'attendance': {'avg': 88, 'filled': 8, 'buckets': [0, 0, 2, 2, 4]},
      'progress': {'avg': 71, 'filled': 8, 'buckets': [0, 1, 1, 3, 3]},
    },
    'config': {'enabled': true},
  };
}

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  Future<void> setUp() => t2SetUp(t2Api(extra: {
        'GET /api/v1/data-lab/config': (_) => <String, dynamic>{},
        'GET /api/v1/data-lab/courses/41/grid': (_) => _grid(),
        'GET /api/v1/data-lab/courses/41/requests': (_) => {
              'items': [
                {'id': 1, 'title': 'أكثر جزئية صعبة عليك في الدوال؟', 'input_type': 'dropdown', 'is_active': true, 'answered': 7, 'total': 8, 'form_key': 'f1', 'form_title': 'استبيان قبل الاختبار', 'position': 0, 'column_label': 'صعوبة الدوال', 'options': ['الرسم البياني', 'حل المعادلات', 'التطبيقات'], 'created_at': '2026-11-23T10:00:00Z'},
                {'id': 2, 'title': 'كم ساعة تذاكر رياضيات في الأسبوع؟', 'input_type': 'number', 'is_active': true, 'answered': 6, 'total': 8, 'form_key': 'f1', 'form_title': 'استبيان قبل الاختبار', 'position': 1, 'column_label': 'ساعات المذاكرة', 'created_at': '2026-11-23T10:00:00Z'},
                {'id': 3, 'title': 'على ماذا تود أن نركز في المراجعة؟', 'input_type': 'text', 'is_active': false, 'answered': 5, 'total': 8, 'form_key': 'f1', 'form_title': 'استبيان قبل الاختبار', 'position': 2, 'column_label': 'ملاحظات المراجعة', 'created_at': '2026-11-23T10:00:00Z'},
              ],
            },
        'GET /api/v1/data-lab/courses/41/*': (_) => <String, dynamic>{'items': <dynamic>[]},
      }));

  Widget lab() => const DataLabScreen(courseId: 41, courseTitle: 'الرياضيات ٣ ثانوي، مجموعة أ');

  testWidgets('lab', (tester) async {
    await setUp();
    await kitRender(tester, 't5_lab', lab, storage: storage, modes: const [false], grow: false);
  });

  Future<void> open(WidgetTester tester, Future<void> Function(BuildContext, DataLabProvider) show) async {
    final ctx = tester.element(find.byType(TextField).first);
    unawaited(show(ctx, Provider.of<DataLabProvider>(ctx, listen: false)));
  }

  testWidgets('ask', (tester) async {
    await setUp();
    await kitRender(tester, 't5_ask', lab,
        storage: storage, modes: const [false], langs: const ['ar'], grow: false, root: true, act: (t) => open(t, showRequestsSheet));
  });

  testWidgets('column', (tester) async {
    await setUp();
    await kitRender(tester, 't5_col', lab,
        storage: storage, modes: const [false], langs: const ['ar'], grow: false, root: true,
        act: (t) => open(t, (c, p) => showColumnEditor(c, p)));
  });
}

void unawaited(Future<void> f) {}
