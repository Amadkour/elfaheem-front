// Grade Cam screens (D-2341): behaviour of the plain-value bodies. The layout side is test/ui/grade_cam_layout_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_entry.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_entry_row.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_session.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_sheet.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_mapping.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_problem_dialogs.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_setup.dart';
import 'package:flutter_test/flutter_test.dart';

import 'gc_strings.dart';

import '../ui/layout_harness.dart';

Future<void> _pump(WidgetTester tester, Widget w, {bool scaffold = true}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1400);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(layoutHost(w, scale: 1, scaffold: scaffold));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  gcLoadStrings();
  setUp(() => AppConfig.lang = 'en');

  group('column mapping', () {
    final headers = ['H0', 'H1', 'H2', 'H3', 'H4'];
    Widget body(void Function(GcColumnMap) on) => GcColumnMappingBody(
          headers: headers,
          previewRows: const [['1', '2', '3', '4', '5']],
          guess: const GcColumnMap(code: 0, written: 1),
          duplicateCodes: const ['77'],
          onConfirm: on,
        );

    testWidgets('a picked column leaves the other lists', (tester) async {
      await _pump(tester, body((_) {}));
      final before = [for (final h in headers) find.text(h).evaluate().length];
      await tester.tap(find.byKey(const ValueKey('gc.map.coursework')));
      await tester.pumpAndSettle();
      final after = [for (final h in headers) find.text(h).evaluate().length];
      expect(after[0], before[0], reason: 'H0 is the seat column: not offered again');
      expect(after[1], before[1], reason: 'H1 is the written column: not offered again');
      expect(after[2], greaterThan(before[2]), reason: 'H2 is free: offered');
      expect(after[4], greaterThan(before[4]));
    });

    testWidgets('Confirm needs the code and one mark column, and shows the duplicates', (tester) async {
      GcColumnMap? got;
      await _pump(tester, body((m) => got = m));
      expect(find.byKey(const ValueKey('gc.map.dups')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('gc.map.confirm')));
      await tester.pump();
      expect(got?.code, 0);
      expect(got?.written, 1);
    });

    testWidgets('no mark column: Confirm does nothing', (tester) async {
      GcColumnMap? got;
      await _pump(tester, GcColumnMappingBody(headers: headers, previewRows: const [], guess: const GcColumnMap(code: 0), onConfirm: (m) => got = m));
      await tester.tap(find.byKey(const ValueKey('gc.map.confirm')));
      await tester.pump();
      expect(got, isNull);
    });
  });

  group('setup form', () {
    testWidgets('needs a subject, then returns a valid setup', (tester) async {
      GcSetup? got;
      await _pump(tester, GcSetupForm(mode: GcMode.entry, onContinue: (s) => got = s));
      await tester.tap(find.byKey(const ValueKey('gc.setup.continue')));
      await tester.pump();
      expect(got, isNull, reason: 'no subject yet');
      await tester.enterText(find.byType(TextField).first, 'Statistics');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('gc.setup.plus')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('gc.setup.continue')));
      await tester.pump();
      expect(got, isNotNull);
      expect(got!.subject, 'Statistics');
      expect(got!.questions, 6);
      expect(got!.problem, isNull);
    });

    testWidgets('the stepper stops at 1 and 10', (tester) async {
      await _pump(tester, GcSetupForm(mode: GcMode.entry, initial: const GcSetup(questions: 10, questionMax: [5], courseworkMax: 10, subject: 'x'), onContinue: (_) {}));
      await tester.tap(find.byKey(const ValueKey('gc.setup.plus')));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const ValueKey('gc.setup.count'))).data, '10');
    });

    testWidgets('"different per question" shows one field per question', (tester) async {
      await _pump(tester, GcSetupForm(mode: GcMode.entry, initial: const GcSetup(questions: 3, questionMax: [5], courseworkMax: 10, subject: 'x'), onContinue: (_) {}));
      expect(find.byKey(const ValueKey('gc.setup.q0')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('gc.setup.different')));
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        expect(find.byKey(ValueKey('gc.setup.q$i')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('gc.setup.q3')), findsNothing);
    });

    testWidgets('review mode asks for the sheet first', (tester) async {
      var uploads = 0;
      await _pump(tester, GcSetupForm(mode: GcMode.review, onUploadSheet: () => uploads++, onContinue: (_) {}));
      expect(find.byKey(const ValueKey('gc.setup.continue')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('gc.setup.upload')));
      expect(uploads, 1);
    });
  });

  group('problem sheets return the choice', () {
    testWidgets('arithmetic: both buttons', (tester) async {
      final seen = <String>[];
      final w = GcArithErrorBody(issues: const [GcArithIssue(GcCheck.sumQuestions, computed: 41, written: 40)], onMisread: () => seen.add('misread'), onCoverError: () => seen.add('error'));
      await _pump(tester, SingleChildScrollView(child: w));
      expect(find.textContaining('41'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('gc.arith.misread')));
      await tester.tap(find.byKey(const ValueKey('gc.arith.cover')));
      expect(seen, ['misread', 'error']);
    });

    testWidgets('mismatch: sheet, cover, misread', (tester) async {
      final seen = <GcMismatchChoice>[];
      await _pump(tester, SingleChildScrollView(child: GcMismatchBody(diff: const GcMarkDiff(GcMark.written, cover: 40, sheet: 41), onChoose: seen.add)));
      await tester.tap(find.byKey(const ValueKey('gc.mismatch.sheet')));
      await tester.tap(find.byKey(const ValueKey('gc.mismatch.cover')));
      await tester.ensureVisible(find.byKey(const ValueKey('gc.mismatch.misread')));
      await tester.tap(find.byKey(const ValueKey('gc.mismatch.misread')));
      expect(seen, [GcMismatchChoice.useSheet, GcMismatchChoice.useCover, GcMismatchChoice.misread]);
    });

    testWidgets('code not in the sheet: a suggestion, Add, Ignore', (tester) async {
      final seen = <GcCodeChoice>[];
      await _pump(tester, SingleChildScrollView(child: GcCodeNotFoundBody(code: '2024510', suggestions: const ['2024511'], onChoose: seen.add)));
      await tester.tap(find.byKey(const ValueKey('gc.suggest.2024511')));
      await tester.tap(find.byKey(const ValueKey('gc.code.add')));
      await tester.tap(find.byKey(const ValueKey('gc.code.ignore')));
      expect([for (final s in seen) (s.action, s.code)], [(GcCodeAction.use, '2024511'), (GcCodeAction.add, '2024510'), (GcCodeAction.ignore, null)]);
    });

    testWidgets('duplicate: open earlier, ignore, replace', (tester) async {
      final seen = <GcDuplicateChoice>[];
      await _pump(tester, SingleChildScrollView(child: GcDuplicateBody(seat: '2024511', earlierSeq: 7, onChoose: seen.add)));
      expect(find.textContaining('7'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('gc.dup.open')));
      await tester.tap(find.byKey(const ValueKey('gc.dup.ignore')));
      await tester.tap(find.byKey(const ValueKey('gc.dup.replace')));
      expect(seen, GcDuplicateChoice.values);
    });

    testWidgets('showGcDuplicate pops with the choice', (tester) async {
      GcDuplicateChoice? got;
      await _pump(tester, Builder(builder: (context) => TextButton(onPressed: () async => got = await showGcDuplicate(context, seat: '1', earlierSeq: 2), child: const Text('open'))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('gc.dup.replace')));
      await tester.pumpAndSettle();
      expect(got, GcDuplicateChoice.replace);
    });

    testWidgets('needs a look: a candidate, a typed value, one after the other', (tester) async {
      Map<GcCell, num?>? got;
      final items = [
        const GcLookItem(cell: GcCell(GcField.question, 0), cands: [GcCand(4, .5), GcCand(9, .5)], maxValue: 6),
        const GcLookItem(cell: GcCell(GcField.written), cands: [GcCand(41, 1)], maxValue: 50),
      ];
      await _pump(tester, SingleChildScrollView(child: GcNeedsLookBody(items: items, halfMarks: false, onDone: (m) => got = m)));
      await tester.tap(find.byKey(const ValueKey('gc.cand.9')));
      await tester.pump();
      expect(find.byKey(const ValueKey('gc.problem')), findsOneWidget, reason: '9 is above the question maximum 6');
      await tester.tap(find.byKey(const ValueKey('gc.cand.4')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('gc.confirm')));
      await tester.pump();
      expect(got, isNull, reason: 'one more cell to go');
      await tester.tap(find.byKey(const ValueKey('gc.confirm')));
      await tester.pump();
      expect(got, {const GcCell(GcField.question, 0): 4, const GcCell(GcField.written): 41});
    });

    testWidgets('the keypad types a number; no dot without half marks', (tester) async {
      num? got;
      await _pump(tester, SingleChildScrollView(child: GcCellEditor(label: 'x', maxValue: 50, onSubmit: (v) => got = v)));
      await tester.tap(find.text('3'));
      await tester.pump();
      await tester.tap(find.text('7'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('gc.confirm')));
      expect(got, 37);
      expect(find.text('Half'), findsNothing);
    });

    testWidgets('the ½ key makes a half mark, only with half marks on', (tester) async {
      num? got;
      await _pump(tester, SingleChildScrollView(child: GcCellEditor(label: 'x', maxValue: 50, halfMarks: true, onSubmit: (v) => got = v)));
      await tester.tap(find.text('7'));
      await tester.pump();
      await tester.tap(find.text('Half'));
      await tester.pump();
      await tester.tap(find.text('Half'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('gc.confirm')));
      expect(got, 7.5);
    });
  });

  group('entries', () {
    test('who may see them', () {
      expect(gradeCamAllowedFor('student'), isFalse);
      expect(gradeCamAllowedFor(null), isFalse);
      for (final r in ['teacher', 'admin', 'super-admin', 'org-admin', 'org-staff', 'parent', 'developer']) {
        expect(gradeCamAllowedFor(r), isTrue, reason: r);
      }
    });

    testWidgets('hidden for a student, shown for a teacher, hidden by the kill switch', (tester) async {
      final seen = <GcEntryMode>[];
      Widget row(String? role) => GradeCamEntryRow(role: role, onOpen: (_, m) => seen.add(m));
      await _pump(tester, row('student'));
      expect(find.byKey(const ValueKey('exam.hub.gradecam.entry')), findsNothing);
      await _pump(tester, row('teacher'));
      expect(find.byKey(const ValueKey('exam.hub.gradecam.entry')), findsOneWidget);
      expect(find.byKey(const ValueKey('exam.hub.gradecam.review')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exam.hub.gradecam.review')));
      expect(seen, [GcEntryMode.review]);
      await _pump(tester, row('admin'));
      expect(find.byKey(const ValueKey('exam.hub.gradecam.entry')), findsOneWidget);

      final saved = [...AppConfig.disableList];
      addTearDown(() => AppConfig.disableList = saved);
      AppConfig.disableList = [...saved, kGradeCamFeatureKey];
      await _pump(tester, row('teacher'));
      expect(find.byKey(const ValueKey('exam.hub.gradecam.entry')), findsNothing);
    });
  });
}
