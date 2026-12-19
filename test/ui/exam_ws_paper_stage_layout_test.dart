// Exams redesign P7: the paper stage (T13) and the new-exam step 1 (T02) lay out at 320 × 640 and 1400 × 900, Arabic and
// English, text × 1.3; the roster and now-card logic stay as specified.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_versions.dart' show PrintPlanItem;
import 'package:flutter_education_app/features/exams/exam_paper_bands.dart' show PaperPrintedId;
import 'package:flutter_education_app/features/exams/hub/create/create_other_ways.dart';
import 'package:flutter_education_app/features/exams/hub/create/answer_format.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_parts.dart' show CreateAnswerBody;
import 'package:flutter_education_app/features/exams/workspace/paper/paper_roster.dart';
import 'package:flutter_education_app/features/exams/workspace/paper/paper_stage_widgets.dart';
import 'package:flutter_education_app/features/exams/workspace/paper/paper_students_tab.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/xw_strings.dart';
import 'layout_harness.dart';

final now = DateTime.utc(2026, 12, 18, 10);
String iso(Duration d) => now.add(d).toIso8601String().replaceAll('Z', '');

ExamWsFacts facts({required bool printed, Duration start = const Duration(days: 2)}) => ExamWsFacts.fromJson({
      'id': 7,
      'title': 'اختبار الكهرباء الساكنة',
      'status': 'published',
      'starts_at': iso(start),
      'ends_at': iso(start + const Duration(hours: 1)),
      'settings': {'mode': 'offline'},
    }, printed: printed);

const rows = [
  PaperRosterRow(name: 'يوسف أحمد محمد عبد الرحمن الشافعي', studentId: 1, seat: '1403', version: 'أ'),
  PaperRosterRow(name: 'مريم خالد', studentId: 2, seat: '1503', version: 'ب', scanned: true),
  PaperRosterRow(name: 'ليلى نبيل', studentId: 3),
];

void main() {
  setUpAll(loadXwSidecars);

  test('now card: three sub-states', () {
    expect(paperNowSpec(facts(printed: false), now: now).kind, PaperNowKind.notPrinted);
    expect(paperNowSpec(facts(printed: true), now: now).kind, PaperNowKind.printedBeforeDate);
    expect(paperNowSpec(facts(printed: true, start: const Duration(days: -1)), now: now).kind, PaperNowKind.afterDate);
  });

  test('roster: seat from the printed identifiers, scanned from the board', () {
    final plan = [
      const PrintPlanItem(copyNo: 1, form: 'أ', studentId: 1, studentName: 'يوسف', identifiers: [PaperPrintedId(labelAr: 'رقم الجلوس', labelEn: 'Seat number', value: '1403')]),
      const PrintPlanItem(copyNo: 2, form: 'ب', studentId: 2, studentName: 'مريم'),
    ];
    final out = paperRosterRows(plan, const [BoardRow(studentId: 2, attemptId: 9)]);
    expect(out[0].seat, '1403');
    expect(out[0].scanned, isFalse);
    expect(out[1].needsSeat, isTrue);
    expect(out[1].scanned, isTrue);
    final c = PaperRosterCounts.of(out);
    expect((c.named, c.scanned, c.noSeat), (2, 1, 1));
  });

  testWidgets('now cards', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: [
              PaperNowCard(spec: paperNowSpec(facts(printed: false), now: now), onPrint: () {}),
              PaperNowCard(spec: paperNowSpec(facts(printed: true), now: now), onScan: () {}),
              PaperNowCard(spec: paperNowSpec(facts(printed: true, start: const Duration(days: -1)), now: now), onScan: () {}),
            ]));
  });

  testWidgets('roster, side card and the note', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: [
              PaperRosterView(rows: rows, onSetSeat: (_) {}),
              const SizedBox(height: 16),
              PaperRosterView(rows: const []),
              const SizedBox(height: 16),
              PaperSideCard(onPrint: () {}, onStudio: () {}, onMail: () {}, onOffline: () {}, printLine: 'نسختان (أ، ب) · كلاسيكي'),
              const SizedBox(height: 16),
              const PaperNoPauseNote(),
            ]));
  });

  testWidgets('the students tab loads its roster and says there is no pause', (tester) async {
    final ws = ExamWsContext.fake(facts: facts(printed: true), now: now);
    await expectNoLayoutErrors(
        tester,
        () => ListView(children: [Padding(padding: const EdgeInsets.all(16), child: Builder(builder: (c) => PaperStudentsTab(loader: (_) async => rows).build(c, ws)))]));
  });

  testWidgets('T02 step 1: four choices and the quiet row', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ListView(padding: const EdgeInsets.all(16), children: [
              CreateAnswerBody(
                formats: AnswerFormat.values,
                value: AnswerFormat.online,
                onPick: (_) {},
                onFile: () {},
                onMarks: () {},
                onCopy: () {},
                below: const Text('bubble form'),
              ),
              const SizedBox(height: 16),
              const CreateOtherWays(onCopy: null),
            ]));
  });
}
