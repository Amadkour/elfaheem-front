// Information fields (back D-2730): the teacher's editor, the student's form on the start page (alone and under the
// strict hall's rules) and the review card's line lay out on every size, both languages.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_info_fields_widgets.dart';
import 'package:flutter_education_app/features/exams/proctor/exam_rules.dart';
import 'package:flutter_education_app/features/exams/proctor/exam_rules_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _fields = [
  ExamInfoField(key: 'email', label: 'البريد الأكاديمي الخاص بالجامعة كما هو مسجّل في نظام الكلية', kind: InfoKind.email, required: true),
  ExamInfoField(key: 'f2', label: 'الرقم الجامعي', kind: InfoKind.number),
  ExamInfoField(key: 'f3', label: 'الشعبة'),
];

void main() {
  testWidgets('teacher editor: empty, three fields, five (full)', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ExamInfoFieldsEditor(fields: const [], onChanged: (_) {})));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ExamInfoFieldsEditor(fields: _fields, onChanged: (_) {})));
    await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
            child: ExamInfoFieldsEditor(fields: [..._fields, const ExamInfoField(label: 'a'), const ExamInfoField(label: '')], onChanged: (_) {})));
  });

  testWidgets('student form with errors shown', (tester) async {
    await expectNoLayoutErrors(
        tester, () => SingleChildScrollView(child: ExamInfoFieldsForm(fields: _fields, values: const {'f2': 'abc'}, showErrors: true, onChanged: (_) {})));
  });

  testWidgets('start page: the fields alone, and under the rules', (tester) async {
    final form = ExamInfoFieldsForm(fields: _fields, values: const {}, onChanged: (_) {});
    await expectNoLayoutErrors(tester, () => ExamRulesBody(rules: const [], ticked: const {}, examTitle: 'Exam', infoForm: form, infoReady: false, onStart: () {}, onBack: () {}));
    final rules = examRulesFor([
      {'id': 'fullscreen'},
      {'id': 'no_leave'},
    ], web: true);
    await expectNoLayoutErrors(
        tester, () => ExamRulesBody(rules: rules, ticked: {for (final r in rules) r.id}, examTitle: 'Exam', infoForm: form, infoReady: true, onStart: () {}, onBack: () {}));
  });
}
