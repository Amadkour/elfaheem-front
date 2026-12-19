// Exams redesign P2: the teacher's exams list (T01) lays out at 320 × 640 and 1400 × 900, Arabic and English, text × 1.3:
// worst-case titles, an empty account, loading, an error and 300 exams.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/workspace/list/exams_list_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_strings.dart';
import 'layout_harness.dart';

final now = DateTime.utc(2026, 12, 18, 10);
String iso(Duration d) => now.add(d).toIso8601String().replaceAll('Z', '');

const longTitle = 'اختبار الوحدة الثانية في الدوال الأسية واللوغاريتمية والمتتاليات للصف الثالث الثانوي العلمي — الدور الأول';

Map<String, dynamic> exam(int i) {
  final k = i % 6;
  return {
    'id': i + 1,
    'title': i % 7 == 0 ? longTitle : 'اختبار $i',
    'status': k == 0 ? 'draft' : 'published',
    'question_count': 20,
    'course_id': 1 + i % 3,
    'starts_at': iso(Duration(minutes: switch (k) { 1 => -23, 2 => 3000, _ => -5000 })),
    'ends_at': iso(Duration(minutes: switch (k) { 1 => 22, 2 => 3045, _ => -4955 })),
    'grading': {'ended': k >= 3, 'state': k == 3 ? 'waiting' : 'corrected', 'submitted': 28, 'expected': 40, 'graded': 12, 'answers_open': k == 3 ? 12 : 0, 'has_degrees': k >= 4, 'results_published': k == 5},
    'settings': {if (i % 5 == 0) 'mode': 'offline'},
  };
}

AllExamsData data(int n) => AllExamsData(
      exams: [for (var i = 0; i < n; i++) AllExam(exam(i))],
      courseNames: {1: 'الرياضيات ٣ ثانوي (أ، ب، ج) — مجموعة التميّز المسائية', 2: 'الفيزياء', 3: 'الكيمياء'},
    );

Widget view(AllExamsData d, {bool loading = false, String? error, ExamsListChip chip = ExamsListChip.all}) {
  final rows = buildExamsListRows(d, now: now);
  final att = examsListAttention(rows);
  return ExamsListView(
    rows: filterExamsListRows(rows, chip: chip),
    attention: att.cards,
    attentionTotal: att.total,
    counts: examsListCounts(rows),
    chip: chip,
    onChip: (_) {},
    courses: d.coursesWithExams,
    course: null,
    onCourse: (_) {},
    searchController: TextEditingController(),
    onQuery: (_) {},
    onOpen: (_) {},
    onNew: () {},
    onGradePapers: () {},
    loading: loading,
    error: error,
    empty: d.exams.isEmpty,
  );
}

void main() {
  setUpAll(loadXwSidecars);

  testWidgets('a few exams with worst-case titles', (tester) async {
    await expectNoLayoutErrors(tester, () => view(data(8)));
  });

  testWidgets('no exams, loading, error', (tester) async {
    await expectNoLayoutErrors(tester, () => view(data(0)));
    await expectNoLayoutErrors(tester, () => view(data(0), loading: true));
    await expectNoLayoutErrors(tester, () => view(data(3), error: 'تعذّر الاتصال بالخادم'));
  });

  testWidgets('300 exams', (tester) async {
    await expectNoLayoutErrors(tester, () => view(data(300)), frames: 1);
  });

  testWidgets('a filter with nothing in it', (tester) async {
    await expectNoLayoutErrors(tester, () => view(AllExamsData(exams: [AllExam(exam(1))]), chip: ExamsListChip.draft));
  });
}
