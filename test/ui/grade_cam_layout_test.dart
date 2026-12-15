// No overflow from 320 px to desktop, Arabic and English, textScaler 1.3: every plain-value body of Grade Cam
// (D-2341) with realistic data: ten questions, a long subject name, 500 covers, Arabic-Indic digits.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/admin/feature_user_access_api.dart';
import 'package:flutter_education_app/features/admin/feature_user_access_sheet.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_rules.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_session.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_sheet.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_camera_chrome.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_covers_list.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_finish.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_home.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_mapping.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_problem_dialogs.dart';
import 'package:flutter_education_app/features/exams/grade_cam/ui/gc_setup.dart';
import 'package:flutter_test/flutter_test.dart';

import '../exams/gc_strings.dart';
import 'layout_harness.dart';

const _subject = 'مبادئ الإحصاء والاحتمالات التطبيقية للعلوم الاجتماعية والإنسانية - الفرقة الثالثة - الفصل الدراسي الثاني';
const _setup = GcSetup(subject: _subject, questions: 10, questionMax: [5, 5, 5, 5, 5, 6, 6, 6, 6, 6], courseworkMax: 20, practical: true, practicalMax: 10, halfMarks: true);

final _sessions = [
  for (var i = 0; i < 4; i++)
    GcSessionSummary(id: 's$i', title: '$_subject $i', mode: i.isEven ? GcMode.entry : GcMode.review, covers: 480 + i, clean: 460, review: 20 + i, updatedAt: DateTime.utc(2026, 12, 1 + i, 9, 30)),
];

final _covers = [
  for (var i = 0; i < 500; i++)
    GcCoverItem(id: 'c$i', seq: i + 1, seat: '${2024000 + i}', written: 40 + i % 20, coursework: 17.5, total: 57.5 + i % 20, status: GcCoverStatus.values[i % GcCoverStatus.values.length]),
];

Uint8List _png() => Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]);

Widget _scroll(Widget child) => SingleChildScrollView(child: child);

void main() {
  gcLoadStrings();
  testWidgets('home: each mode, with and without sessions', (tester) async {
    for (final mode in GcMode.values) {
      await expectNoLayoutErrors(tester, () => GcHomeBody(mode: mode, unfinished: _sessions.first, past: _sessions, onStart: () {}, onResume: (_) {}, onOpenPast: (_) {}));
      await expectNoLayoutErrors(tester, () => GcHomeBody(mode: mode, onStart: () {}, onResume: (_) {}, onOpenPast: (_) {}));
    }
  });

  testWidgets('setup: entry, review before and after the upload, different maxima', (tester) async {
    await expectNoLayoutErrors(tester, () => GcSetupForm(mode: GcMode.entry, initial: _setup, onContinue: (_) {}));
    await expectNoLayoutErrors(tester, () => GcSetupForm(mode: GcMode.review, onUploadSheet: () {}, onContinue: (_) {}));
    await expectNoLayoutErrors(tester, () => GcSetupForm(mode: GcMode.review, sheetName: 'نتائج_الفرقة_الثالثة_الفصل_الثاني_٢٠٢٦.xlsx', initial: _setup, onUploadSheet: () {}, onContinue: (_) {}));
  });

  testWidgets('mapping: long headers, duplicates', (tester) async {
    final headers = ['رقم الجلوس', 'اسم الطالب رباعياً كما في السجل', 'التحريري', 'أعمال السنة', 'المجموع', 'ملاحظات طويلة جداً'];
    await expectNoLayoutErrors(
        tester,
        () => GcColumnMappingBody(
              headers: headers,
              previewRows: [
                for (var i = 0; i < 4; i++) ['${2024000 + i}', 'محمد أحمد عبد الرحمن إبراهيم', '${40 + i}', '17.5', '${57 + i}', ''],
              ],
              guess: const GcColumnMap(code: 0, written: 2, coursework: 3, total: 4, name: 1),
              duplicateCodes: const ['2024001', '2024002', '2024003', '2024004', '2024005', '2024006'],
              onConfirm: (_) {},
            ));
  });

  testWidgets('camera chrome: running, hints, paused, torch', (tester) async {
    for (final h in GcHint.values) {
      await expectNoLayoutErrors(
          tester,
          () => GcCameraChrome(
                preview: const ColoredBox(color: Colors.black),
                subject: _subject,
                covers: 512,
                clean: 498,
                review: 14,
                hint: h,
                last: const GcLastResult(seq: 512, seat: '2024511', written: 47.5, coursework: 17.5, total: 65, status: GcCoverStatus.clean),
                acceptedTick: 1,
                torchAvailable: true,
                torchOn: true,
                canUndo: true,
                onPause: () {},
                onTorch: () {},
                onCovers: () {},
                onCapture: () {},
                onUndo: () {},
                onOpenLast: () {},
              ),
          scaffold: false);
    }
    await expectNoLayoutErrors(tester, () => GcCameraChrome(preview: const ColoredBox(color: Colors.black), subject: 'x', covers: 0, clean: 0, review: 0, paused: true, onResume: () {}), scaffold: false);
  });

  testWidgets('problem dialogs', (tester) async {
    final items = [
      GcLookItem(cell: const GcCell(GcField.question, 2), crop: _png(), cands: const [GcCand(4, .5), GcCand(9, .3), GcCand(4.5, .2)], maxValue: 6),
      GcLookItem(cell: const GcCell(GcField.written), cands: const [GcCand(41, .6), GcCand(47, .4)], maxValue: 53),
    ];
    await expectNoLayoutErrors(tester, () => _scroll(GcNeedsLookBody(items: items, halfMarks: true, onDone: (_) {})));
    await expectNoLayoutErrors(
        tester,
        () => _scroll(GcArithErrorBody(
              issues: const [GcArithIssue(GcCheck.sumQuestions, computed: 41, written: 40), GcArithIssue(GcCheck.total, computed: 57.5, written: -1)],
              crops: [_png()],
              onMisread: () {},
              onCoverError: () {},
            )));
    for (final m in GcMark.values) {
      await expectNoLayoutErrors(tester, () => _scroll(GcMismatchBody(diff: GcMarkDiff(m, cover: 47.5, sheet: null), crop: _png(), onChoose: (_) {})));
    }
    await expectNoLayoutErrors(tester, () => _scroll(GcCodeNotFoundBody(code: '٢٠٢٤٥١١٠', crop: _png(), suggestions: const ['2024511', '2024512', '20245110'], onChoose: (_) {})));
    await expectNoLayoutErrors(tester, () => _scroll(GcDuplicateBody(seat: '2024511', earlierSeq: 7, onChoose: (_) {})));
  });

  testWidgets('covers list: 500 covers, filtered, empty', (tester) async {
    await expectNoLayoutErrors(tester, () => GcCoversListBody(covers: _covers, onOpen: (_) {}));
    await expectNoLayoutErrors(tester, () => GcCoversListBody(covers: _covers, initialFilter: GcCoverStatus.coverError, onOpen: (_) {}));
    await expectNoLayoutErrors(tester, () => GcCoversListBody(covers: const [], onOpen: (_) {}));
  });

  testWidgets('cover detail', (tester) async {
    final v = GcValues(questions: const [4, 5, 4.5, 3, 5, 6, 6, 5.5, 4, 4], written: 47, coursework: 17.5, practical: 9, totalTable: 73.5, totalBox: 73.5);
    await expectNoLayoutErrors(
        tester,
        () => GcCoverDetailBody(
              cover: _covers[3],
              setup: _setup,
              values: v,
              photo: _png(),
              audit: [for (var i = 0; i < 6; i++) GcAuditEntry(at: DateTime.utc(2026, 12, 2, 10, i), by: const GcUser('1', 'أ. عبد الرحمن إبراهيم محمد'), action: 'edit_cell', field: 'q3', oldValue: '9', newValue: '4')],
              onEditCell: (_, _) {},
              onSetStatus: (_) {},
            ));
  });

  testWidgets('finish: entry and review', (tester) async {
    await expectNoLayoutErrors(tester, () => GcFinishBody(mode: GcMode.entry, covers: 512, clean: 498, review: 14, onExportSheet: () {}, onExportReport: () {}, onFinish: () {}));
    await expectNoLayoutErrors(
        tester,
        () => GcFinishBody(
              mode: GcMode.review,
              covers: 512,
              clean: 498,
              review: 14,
              changes: [for (var i = 0; i < 12; i++) GcReportChange(code: '${2024000 + i}', field: 'written', oldValue: 40, newValue: 41)],
              coverErrors: [for (var i = 0; i < 3; i++) GcReportCoverError(code: '${2024100 + i}', problem: 'مجموع الأسئلة لا يطابق التحريري')],
              neverScanned: [for (var i = 0; i < 20; i++) '${2025000 + i}'],
              onExportSheet: () {},
              onExportReport: () {},
              onFinish: () {},
            ));
  });

  testWidgets('who can use it', (tester) async {
    final users = [for (var i = 0; i < 4; i++) FeatureUser(id: i, name: 'أحمد عبد الرحمن إبراهيم محمد $i', username: 'ahmed_long_username_$i', email: 'a$i@example.com')];
    final ctl = TextEditingController();
    addTearDown(ctl.dispose);
    for (final m in FeatureAccessMode.values) {
      await expectNoLayoutErrors(
          tester,
          () => _scroll(FeatureUserAccessBody(
                title: 'exam.grade_cam',
                mode: m,
                chosen: users.take(3).toList(),
                results: users,
                searchController: ctl,
                onMode: (_) {},
                onSearch: (_) {},
                onAdd: (_) {},
                onRemove: (_) {},
                onSave: () {},
                error: 'خطأ طويل من الخادم يجب أن يلتف على الهاتف',
              )));
    }
  });
}
