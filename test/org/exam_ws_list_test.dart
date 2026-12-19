// Exams redesign P2: the list's rows, filters and «يحتاجك الآن» cards.
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/workspace/list/exams_list_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_strings.dart';

final now = DateTime.utc(2026, 12, 18, 10);
String iso(int min) => now.add(Duration(minutes: min)).toIso8601String().replaceAll('Z', '');

Map<String, dynamic> e(int id, String status, int s, int en, {Map<String, dynamic>? g}) => {
      'id': id,
      'title': 'e$id',
      'status': status,
      'question_count': 5,
      'starts_at': iso(s),
      'ends_at': iso(en),
      'grading': g ?? {'ended': en < 0, 'state': 'waiting', 'submitted': 1, 'answers_open': en < 0 ? 4 : 0},
    };

void main() {
  setUpAll(loadXwSidecars);
  final d = AllExamsData(exams: [
    AllExam(e(1, 'draft', 0, 60)),
    AllExam(e(2, 'published', -10, 20)),
    AllExam(e(3, 'published', 1000, 1100)),
    AllExam(e(4, 'published', -500, -400)),
    AllExam(e(5, 'archived', -900, -800, g: {'ended': true, 'state': 'corrected', 'has_degrees': true, 'results_published': true})),
  ]);
  final rows = buildExamsListRows(d, now: now);
  ExamsListRow row(int id) => rows.firstWhere((r) => r.id == id);

  test('stages and chips', () {
    expect(row(1).stage, ExamStage.draft);
    expect(row(2).stage, ExamStage.live);
    expect(row(3).stage, ExamStage.scheduled);
    expect(row(4).stage, ExamStage.grading);
    expect(row(2).tab, WsTab.students);
    expect(row(4).tab, WsTab.grading);
  });

  test('the all chip leaves the archive out; finished holds it', () {
    expect(filterExamsListRows(rows).map((r) => r.id), isNot(contains(5)));
    expect(filterExamsListRows(rows, chip: ExamsListChip.finished).map((r) => r.id), contains(5));
    expect(filterExamsListRows(rows, chip: ExamsListChip.live).map((r) => r.id), [2]);
    expect(filterExamsListRows(rows, query: 'e3').map((r) => r.id), [3]);
  });

  test('attention: live first, then grading, at most 3', () {
    final a = examsListAttention(rows);
    expect(a.cards.map((r) => r.id), [2, 4]);
    expect(a.total, 2);
  });

  test('live row has a progress bar only with an expected count', () {
    expect(row(2).progress, isNull);
  });
}
