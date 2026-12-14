// PROCTOR_PLAN A5: the three pickers of the exam wizard under the layout harness (320x640 and 1400x900, ar / en, 1.3x).
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_scope.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_scope_step.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _sessions = [
  ScopeSession(id: 1, name: 'مقدمة طويلة جدًا في الاسم لاختبار القص عند عرض الهاتف الضيق جدًا — Introduction to a very long lesson name', order: 1),
  ScopeSession(id: 2, name: 'Live Q&A', order: 2, live: true),
  ScopeSession(id: 3, name: 'Lesson 3', order: 3),
];
const _videos = [ScopeVideo(id: 10, name: 'Video one with a rather long title that must not overflow the phone width')];
const _certs = [ScopeCertificate(id: 5, title: 'Certificate of completion with a long title for the layout harness to clip')];

Widget _picker(ExamScopeRef s, {bool locked = false}) => SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: ExamScopePicker(scope: s, sessions: _sessions, videos: _videos, onChanged: (_) {}, locked: locked),
    );

void main() {
  for (final s in [
    const ExamScopeRef.course(),
    const ExamScopeRef.session(1),
    const ExamScopeRef(ExamScopeKind.live, sessionId: 2),
    const ExamScopeRef(ExamScopeKind.material, sessionId: 1, materialId: 10),
  ]) {
    testWidgets('scope picker ${s.kind.name}', (tester) async {
      await expectNoLayoutErrors(tester, () => _picker(s));
    });
  }

  testWidgets('scope picker locked (entry exam)', (tester) async {
    await expectNoLayoutErrors(tester, () => _picker(const ExamScopeRef.course(), locked: true));
  });

  testWidgets('scope picker with nothing to choose', (tester) async {
    await expectNoLayoutErrors(
        tester,
        () => ExamScopePicker(scope: const ExamScopeRef(ExamScopeKind.material, sessionId: 1), sessions: const [], videos: const [], onChanged: (_) {}));
  });

  for (final on in [true, false]) {
    testWidgets('entry switch on=$on', (tester) async {
      await expectNoLayoutErrors(tester, () => EntryExamSwitch(value: on, onChanged: (_) {}));
    });
  }

  testWidgets('entry switch disabled with a reason', (tester) async {
    await expectNoLayoutErrors(tester, () => EntryExamSwitch(value: true, enabled: false, reason: examScopeCodeText('entry_online_only'), onChanged: (_) {}));
  });

  for (final sel in [null, 5]) {
    testWidgets('certificate picker selected=$sel', (tester) async {
      await expectNoLayoutErrors(tester, () => ExamCertificatePicker(certificates: _certs, selected: sel, onChanged: (_) {}));
    });
  }

  testWidgets('certificate picker hides when the course has none', (tester) async {
    await expectNoLayoutErrors(tester, () => ExamCertificatePicker(certificates: const [], selected: null, onChanged: (_) {}));
  });
}
