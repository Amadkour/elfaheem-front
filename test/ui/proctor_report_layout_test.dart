// The proctoring report in every state (B9): no overflow at 320 and 1400 wide, Arabic and English, text at 130 %.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report_parts.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

final _items = parseProctorAttempts({
  'items': [
    {'attempt_id': 2, 'student_id': 102, 'state': 'locked', 'risk_score': 12, 'lock_reason': 'leave_timeout', 'needs_review': true, 'photos': 3, 'counts': {'leave': 3, 'no_face': 2},
      'companion': {'used': true, 'sources': ['camera'], 'drops': 2, 'phone_label': 'Safari · iPhone'}, 'handoffs': 1},
    {'attempt_id': 3, 'student_id': 103, 'attempt_no': 2, 'state': 'in_progress', 'risk_score': 0, 'photos': 0, 'counts': {}},
  ]
});
final _names = {102: 'عبد الرحمن محمد الشريف الحسيني المتأخر جدًا في الاسم', 103: 'Sara'};

ProctorReport _report({String state = 'locked'}) => ProctorReport.fromJson({
      'attempt_id': 2,
      'state': state,
      'risk_score': 12,
      'needs_review': true,
      'lock_reason': 'policy:leave,no_face',
      'student': {'id': 102},
      'proctoring': ProctorOptions.preset('strict').toJson(),
      'companion': {'used': true, 'sources': ['camera', 'mic'], 'drops': 2, 'phone_label': 'Chrome · Android'},
      'handoffs': 1,
      'timeline': [
        {'id': 1, 'kind': 'leave', 'at': '2026-12-14T10:00:00', 'consequence': 'warn'},
        {'id': 2, 'kind': 'no_face', 'at': '2026-12-14T10:05:00', 'has_evidence': true, 'evidence_name': 'a.jpg', 'consequence': 'lock'},
        {'id': 3, 'kind': 'companion_lost', 'at': '2026-12-14T10:06:00', 'counted': true, 'meta': {'seconds': 25, 'grace_seconds': 20}, 'consequence': 'flag'},
        {'id': 4, 'kind': 'note', 'at': '2026-12-14T10:07:00', 'meta': {'companion_back': true, 'seconds': 40}},
        {'id': 5, 'kind': 'companion_lost', 'at': '2026-12-14T10:08:00', 'meta': {'ended': true, 'reason': 'closed'}},
        {'id': 6, 'kind': 'note', 'at': '2026-12-14T10:08:30', 'meta': {'companion_unknown': true}},
        {'id': 7, 'kind': 'note', 'at': '2026-12-14T10:09:00', 'meta': {'unlocked': true, 'reason': 'انقطع الاتصال عن الطالب أثناء الاختبار'}},
      ],
    });

final Uint8List _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

void main() {
  for (final f in ProctorFilter.values) {
    testWidgets('list ${f.name}', (tester) async {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ProctorAttemptsBody(items: _items, names: _names, filter: f, onFilter: (_) {}, onOpen: (_) {})));
    });
  }
  testWidgets('list empty', (tester) async {
    await expectNoLayoutErrors(tester, () => ProctorAttemptsBody(items: const [], names: const {}, filter: ProctorFilter.all, onFilter: (_) {}, onOpen: (_) {}));
  });
  testWidgets('report locked', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ProctorReportBody(report: _report(), studentName: _names[102]!, onUnlock: () {}, onRetry: () {})));
  });
  testWidgets('report open and busy', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ProctorReportBody(report: _report(state: 'in_progress'), studentName: 'Sara', busy: true)));
  });
  testWidgets('report with a photo loading', (tester) async {
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(
        child: ProctorReportBody(report: _report(), studentName: 'Sara', photo: (_) => const ProctorPhotoThumb(bytes: null, loading: true))));
  });
  testWidgets('photo failed', (tester) async {
    await expectNoLayoutErrors(tester, () => const ProctorPhotoThumb(bytes: null));
  });
  testWidgets('photo loaded', (tester) async {
    await expectNoLayoutErrors(tester, () => ProctorPhotoThumb(bytes: _png));
  });
  testWidgets('photo purged', (tester) async {
    await expectNoLayoutErrors(tester, () => const ProctorPhotoPurged());
  });
  testWidgets('report with a purged photo and a loaded one', (tester) async {
    final r = ProctorReport.fromJson({
      'attempt_id': 1,
      'state': 'locked',
      'timeline': [
        {'id': 1, 'kind': 'no_face', 'at': '2026-12-14T10:05:00', 'meta': {'evidence_purged': true}},
        {'id': 2, 'kind': 'no_face', 'at': '2026-12-14T10:06:00', 'has_evidence': true, 'evidence_name': 'a.jpg'},
      ],
    });
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: ProctorReportBody(report: r, studentName: 'Sara', photo: (_) => ProctorPhotoThumb(bytes: _png))));
  });
  testWidgets('reason sheet', (tester) async {
    await expectNoLayoutErrors(tester, () => const ProctorReasonSheet(title: 'فتح الاختبار', hint: 'مثال', confirmLabel: 'فتح'));
  });
}
