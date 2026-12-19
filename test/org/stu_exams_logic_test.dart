// The student's exams sorted into open / upcoming / finished (P8), the organization's timetable laid over them, and how
// often the page asks the server.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/student_v2/stu_exams_logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/stu_exams_samples.dart';
import '../support/xw_strings.dart';

void main() {
  setUpAll(loadXwSidecars);
  setUp(() => AppConfig.lang = 'en');

  StuExam one(Map<String, dynamic> more) => StuExam(raw: stuItem(1, 'x', more));

  test('the mockup list: one open, two upcoming, two finished; the newest result first', () {
    final g = StuExamGroups.of(mergeStuExams(stuListItems(), ExamSlot.parse(stuSlots())), stuNow);
    expect([for (final e in g.open) e.id], [1]);
    expect([for (final e in g.upcoming) e.id], [2, 3]);
    expect([for (final e in g.finished) e.id], [4, 5]);
    expect(g.withinWeek(stuNow), 2);
    expect(g.upcoming.last.slot!.rooms, 'القاعة ٣');
    expect(g.finished.first.keyOut, isTrue);
    expect(g.finished.last.keyOut, isFalse);
  });

  test('an exam moves group with the clock, never by being handed in twice', () {
    final later = stuNow.add(const Duration(minutes: 5)).toIso8601String().replaceAll('Z', '');
    final gone = stuNow.subtract(const Duration(minutes: 5)).toIso8601String().replaceAll('Z', '');
    expect(one({'can_start': true}).group(stuNow), StuExamGroup.open);
    expect(one({'can_start': true, 'results': [stuResultRow()], 'attempts_allowed': 2}).group(stuNow), StuExamGroup.finished);
    expect(one({'open_attempt_id': 5, 'results': [stuResultRow()]}).group(stuNow), StuExamGroup.open);
    expect(one({'opens_at': later, 'start_block': {'code': 'exam_not_started'}}).group(stuNow), StuExamGroup.upcoming);
    expect(one({'ends_at': gone}).group(stuNow), StuExamGroup.finished);
    expect(one({'paper_only': true, 'open_attempt_id': 5}).sitting, isFalse);
    expect(one({'status': 'closed'}).group(stuNow), StuExamGroup.finished);
  });

  test('an exam left open comes first, then the one that closes first; one course alone', () {
    String at(int m) => stuNow.add(Duration(minutes: m)).toIso8601String().replaceAll('Z', '');
    final all = mergeStuExams([
      stuItem(1, 'a', {'can_start': true}),
      stuItem(2, 'b', {'can_start': true, 'ends_at': at(90)}),
      stuItem(3, 'c', {'can_start': true, 'ends_at': at(20), 'my_course_id': 7}),
      stuItem(4, 'd', {'open_attempt_id': 9}),
    ]);
    expect([for (final e in StuExamGroups.of(all, stuNow).open) e.id], [4, 3, 2, 1]);
    expect([for (final e in StuExamGroups.of(all, stuNow, courseId: 7).open) e.id], [3]);
  });

  test('a timetable slot with its engine exam is one row; a slot alone is its own', () {
    final slots = ExamSlot.parse(stuSlots());
    expect(mergeStuExams(stuListItems(), slots).length, 5);
    final alone = mergeStuExams(const [], slots).single;
    expect(alone.engine, isFalse);
    expect(alone.title('en'), 'Physics');
    expect(alone.group(stuNow), StuExamGroup.upcoming);
    expect(alone.group(stuNow.add(const Duration(days: 8))), StuExamGroup.finished);
  });

  test('when it closes is a span in the last day', () {
    expect(stuClosesLine(null, stuNow), '');
    expect(stuClosesLine(stuNow, stuNow), '');
    expect(stuClosesLine(stuNow.add(const Duration(minutes: 22)), stuNow), contains('22'));
    expect(stuClosesLine(stuNow.add(const Duration(hours: 5)), stuNow), contains('5'));
    expect(stuClosesLine(stuNow.add(const Duration(days: 2)), stuNow), isNot(contains('xw_p8')));
  });

  test('a real server answer parses into exams', () {
    final f = jsonDecode(File('test/fixtures/payloads/student_exams_all.json').readAsStringSync()) as Map<String, dynamic>;
    final items = ((f['payload'] as Map)['items'] as List).cast<Map<String, dynamic>>();
    final all = mergeStuExams(items);
    expect(all.length, items.length);
    expect(all.map((e) => e.key).toSet().length, items.length);
    final g = StuExamGroups.of(all, DateTime.utc(2026, 12, 19));
    expect(g.open.length + g.upcoming.length + g.finished.length, items.length);
    expect(g.open, isNotEmpty);
    final e = all.firstWhere((e) => e.seat.isNotEmpty);
    expect((e.courseName('ar'), e.courseName('en'), e.teacher, e.seat, e.rooms), ('الرياضيات', 'Maths', 'Mona', '15', 'القاعة 4'));
  });

  test('the place comes from the timetable slot when the row has none', () {
    final slot = ExamSlot({'id': 1, 'starts_at': '2026-12-20T09:00:00', 'seat': 4, 'rooms': [{'name': 'B'}]});
    expect((StuExam(raw: const {'id': 1, 'rooms': [], 'seat': null}, slot: slot).rooms, StuExam(raw: const {'id': 1}, slot: slot).seat), ('B', '4'));
    expect(const StuExam(raw: {'id': 1}).courseName('ar'), '');
  });
}
